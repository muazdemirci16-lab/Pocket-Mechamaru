import SwiftUI
import Speech
import AVFoundation
import Security

// MARK: - App

@main
struct MechamaruApp: App {
    @StateObject private var assistant = Assistant()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(assistant)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Model

enum Phase {
    case idle, listening, thinking, speaking

    var label: String {
        switch self {
        case .idle: return "bereit"
        case .listening: return "hört zu"
        case .thinking: return "denkt nach"
        case .speaking: return "spricht"
        }
    }
}

struct Line: Identifiable, Equatable {
    enum Role { case you, bot, note }
    let id = UUID()
    let role: Role
    let text: String
}

enum AssistantError: LocalizedError {
    case noKey
    case api(Int, String)
    case refused
    case empty

    var errorDescription: String? {
        switch self {
        case .noKey:
            return "Mir fehlt noch der API-Schlüssel. Tippe oben rechts auf das Zahnrad."
        case .refused:
            return "Darauf kann ich nicht antworten. Frag mich bitte etwas anderes."
        case .empty:
            return "Ich habe keine Antwort bekommen. Versuch es noch einmal."
        case .api(let status, let message):
            switch status {
            case 401:
                return "Der API-Schlüssel stimmt nicht. Prüfe ihn beim Zahnrad."
            case 403:
                return "Dieser API-Schlüssel darf das nicht. Prüfe ihn in der Claude Console."
            case 429:
                return "Zu viele Anfragen auf einmal. Warte kurz und versuch es nochmal."
            case 400 where message.lowercased().contains("credit"):
                return "Dein Guthaben ist leer. Lade es in der Claude Console unter Billing auf."
            case 500...599:
                return "Claude ist gerade überlastet. Versuch es gleich nochmal."
            default:
                return "Fehler \(status): \(message)"
            }
        }
    }
}

// MARK: - Assistant (voice + brain)

@MainActor
final class Assistant: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var phase: Phase = .idle
    @Published var lines: [Line] = [
        Line(role: .bot, text: "Verbindung steht. Ich bin Pocket Mechamaru. Tippe auf „Sprechen“ und rede einfach mit mir.")
    ]
    @Published var liveText = ""
    @Published var conversation = false
    @Published var hasKey = Keychain.read() != nil

    private let synth = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Task<Void, Never>?
    private var thinkingTask: Task<Void, Never>?
    private var generation = 0

    override init() {
        super.init()
        synth.delegate = self
    }

    // MARK: Conversation control

    /// The big button: starts a hands-free conversation, or ends it.
    func toggleConversation() {
        if conversation || phase != .idle {
            endConversation()
        } else {
            conversation = true
            startListening()
        }
    }

    func endConversation() {
        conversation = false
        silenceTimer?.cancel()
        thinkingTask?.cancel()
        stopAudio()
        synth.stopSpeaking(at: .immediate)
        liveText = ""
        phase = .idle
    }

    /// Tapping the eye while he talks interrupts him and listens again.
    func interrupt() {
        guard phase == .speaking else { return }
        synth.stopSpeaking(at: .immediate)
        conversation = true
        startListening()
    }

    func sendTyped(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, phase != .thinking else { return }
        silenceTimer?.cancel()
        if phase == .listening { stopAudio() }
        liveText = ""
        synth.stopSpeaking(at: .immediate)
        send(clean)
    }

    func clear() {
        endConversation()
        lines = [Line(role: .bot, text: "Neues Gespräch. Ich höre.")]
    }

    func saveKey(_ key: String) {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty {
            Keychain.delete()
        } else {
            Keychain.save(clean)
        }
        hasKey = Keychain.read() != nil
    }

    // MARK: Listening

    private func startListening() {
        guard phase != .listening else { return }
        Task {
            guard await askPermissions() else {
                note("Ich darf nicht zuhören. Erlaube Mikrofon und Spracherkennung in den Einstellungen unter Mechamaru.")
                conversation = false
                phase = .idle
                return
            }
            guard let recognizer, recognizer.isAvailable else {
                note("Die Spracherkennung ist gerade nicht verfügbar. Prüfe die Internetverbindung.")
                conversation = false
                phase = .idle
                return
            }
            do {
                try beginRecognition(with: recognizer)
            } catch {
                note("Das Mikrofon ließ sich nicht starten: \(error.localizedDescription)")
                conversation = false
                stopAudio()
                phase = .idle
            }
        }
    }

    private func askPermissions() async -> Bool {
        let speechOK: Bool = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
        guard speechOK else { return false }
        return await withCheckedContinuation { cont in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                cont.resume(returning: granted)
            }
        }
    }

    private func beginRecognition(with recognizer: SFSpeechRecognizer) throws {
        stopAudio()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        try engine.start()

        liveText = ""
        phase = .listening
        generation += 1
        let gen = generation
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                self?.handleRecognition(gen: gen, text: text, isFinal: isFinal, failed: failed)
            }
        }
    }

    private func handleRecognition(gen: Int, text: String?, isFinal: Bool, failed: Bool) {
        guard phase == .listening, gen == generation else { return }
        if let text, !text.isEmpty {
            liveText = text
            restartSilenceTimer()
        }
        if isFinal || failed {
            finishListening()
        }
    }

    /// After 1.6 s without new words, the sentence counts as finished.
    private func restartSilenceTimer() {
        silenceTimer?.cancel()
        silenceTimer = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            self?.finishListening()
        }
    }

    private func finishListening() {
        guard phase == .listening else { return }
        silenceTimer?.cancel()
        stopAudio()
        let text = liveText.trimmingCharacters(in: .whitespacesAndNewlines)
        liveText = ""
        if text.isEmpty {
            phase = .idle
            conversation = false
        } else {
            send(text)
        }
    }

    private func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
    }

    // MARK: Thinking

    private func send(_ text: String) {
        lines.append(Line(role: .you, text: text))
        phase = .thinking
        let history = lines
        thinkingTask = Task {
            do {
                let answer = try await Claude.ask(history: history)
                guard !Task.isCancelled else { return }
                lines.append(Line(role: .bot, text: answer))
                speak(answer)
            } catch is CancellationError {
                return
            } catch let error as URLError where error.code == .cancelled {
                return
            } catch {
                note(error.localizedDescription)
                conversation = false
                phase = .idle
            }
        }
    }

    // MARK: Speaking

    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        let turkish = text.range(of: "[ğşıİĞŞ]", options: .regularExpression) != nil
        utterance.voice = AVSpeechSynthesisVoice(language: turkish ? "tr-TR" : "de-DE")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        utterance.pitchMultiplier = 0.9
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
        phase = .speaking
        synth.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.doneSpeaking() }
    }

    private func doneSpeaking() {
        guard phase == .speaking else { return }
        phase = .idle
        if conversation {
            startListening()
        }
    }

    private func note(_ text: String) {
        lines.append(Line(role: .note, text: text))
    }
}

// MARK: - Claude (the brain)

enum Claude {
    static func systemPrompt() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        return """
        Du bist POCKET MECHAMARU, ein persönlicher KI-Assistent im Stil eines loyalen, leicht trockenen Butler-Roboters (ähnlich wie J.A.R.V.I.S.). Der Nutzer spricht mit dir; deine Antwort wird laut vorgelesen.
        - Antworte in der Sprache des Nutzers (meist Deutsch, manchmal Türkisch oder Englisch).
        - Antworte kurz und gesprochen-tauglich: meist 1 bis 4 Sätze. Keine Markdown-Formatierung, keine Sternchen, keine Tabellen, keine Emojis, keine Aufzählungszeichen.
        - Sprich den Nutzer gelegentlich mit „Chef“ an, aber nicht in jedem Satz.
        - Sei hilfsbereit, ehrlich und direkt. Wenn du etwas nicht kannst (Geräte steuern, im Internet nachsehen, Nachrichten senden), sag das kurz und biete eine Alternative an.
        - Die Spracherkennung macht manchmal Fehler. Wenn ein Wort keinen Sinn ergibt, rate das wahrscheinlich gemeinte Wort.
        - Aktuelles Datum und Uhrzeit beim Nutzer: \(formatter.string(from: Date())).
        """
    }

    static func ask(history: [Line]) async throws -> String {
        guard let key = Keychain.read() else { throw AssistantError.noKey }

        // Only real conversation turns, the last 30, starting with the user.
        var turns = history.filter { $0.role != .note }.suffix(30).map { $0 }
        while let first = turns.first, first.role != .you { turns.removeFirst() }
        let messages: [[String: String]] = turns.map {
            ["role": $0.role == .you ? "user" : "assistant", "content": $0.text]
        }

        let body: [String: Any] = [
            "model": "claude-opus-5-5",
            "max_tokens": 16000,
            "system": systemPrompt(),
            "output_config": ["effort": "low"],
            "fallbacks": "default",
            "messages": messages
        ]

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        guard status == 200 else {
            let message = (json["error"] as? [String: Any])?["message"] as? String ?? "Unbekannter Fehler"
            throw AssistantError.api(status, message)
        }
        if (json["stop_reason"] as? String) == "refusal" {
            throw AssistantError.refused
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AssistantError.empty }
        return text
    }
}

// MARK: - Keychain (keeps the API key safe on the device)

enum Keychain {
    private static let service = "pocket-mechamaru"
    private static let account = "anthropic-api-key"

    static func save(_ value: String) {
        delete()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else { return nil }
        return value
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - UI

extension Color {
    static let mBg = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let mPanel = Color(red: 0.12, green: 0.13, blue: 0.15)
    static let mLine = Color(red: 0.18, green: 0.20, blue: 0.23)
    static let mEye = Color(red: 1.0, green: 0.42, blue: 0.17)
    static let mFg = Color(red: 0.90, green: 0.89, blue: 0.85)
    static let mMuted = Color(red: 0.56, green: 0.58, blue: 0.61)
}

struct ContentView: View {
    @EnvironmentObject var assistant: Assistant
    @State private var typed = ""
    @State private var showSettings = false

    var body: some View {
        ZStack {
            Color.mBg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Divider().overlay(Color.mLine)
                conversationList
                Divider().overlay(Color.mLine)
                controls
            }
            .frame(maxWidth: 760)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(assistant)
        }
        .onAppear {
            if !assistant.hasKey { showSettings = true }
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            EyeView(phase: assistant.phase)
                .frame(width: 64, height: 64)
                .onTapGesture { assistant.interrupt() }
            VStack(alignment: .leading, spacing: 2) {
                Text("POCKET MECHAMARU")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.mFg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 6) {
                    Text("SYSTEM").foregroundColor(.mMuted)
                    Text(assistant.phase.label.uppercased()).foregroundColor(.mEye)
                }
                .font(.system(size: 12, weight: .medium, design: .monospaced))
            }
            Spacer()
            Button { assistant.clear() } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .accessibilityLabel("Neues Gespräch")
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Einstellungen")
        }
        .font(.title2)
        .foregroundColor(.mMuted)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var conversationList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(assistant.lines) { line in
                        LineView(line: line)
                            .id(line.id)
                    }
                    if !assistant.liveText.isEmpty {
                        LineView(line: Line(role: .you, text: assistant.liveText))
                            .opacity(0.6)
                            .id("live")
                    }
                    if assistant.phase == .thinking {
                        Text("Denke nach …")
                            .foregroundColor(.mMuted)
                            .id("thinking")
                    }
                }
                .padding(20)
            }
            .onChange(of: assistant.lines) { _ in
                if let last = assistant.lines.last?.id {
                    withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                }
            }
            .onChange(of: assistant.liveText) { _ in
                proxy.scrollTo("live", anchor: .bottom)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            Button { assistant.toggleConversation() } label: {
                HStack(spacing: 10) {
                    Image(systemName: assistant.conversation || assistant.phase != .idle ? "stop.fill" : "mic.fill")
                    Text(assistant.conversation || assistant.phase != .idle ? "Beenden" : "Sprechen")
                }
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(assistant.conversation ? .mEye : .black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(assistant.conversation ? Color.mPanel : Color.mEye)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.mEye, lineWidth: 2))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .disabled(!assistant.hasKey)

            HStack(spacing: 10) {
                TextField("Oder schreiben …", text: $typed)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(Color.mPanel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .foregroundColor(.mFg)
                    .submitLabel(.send)
                    .onSubmit(sendTyped)
                Button(action: sendTyped) {
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 34))
                }
                .foregroundColor(.mEye)
                .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty || !assistant.hasKey)
            }
        }
        .padding(20)
    }

    private func sendTyped() {
        assistant.sendTyped(typed)
        typed = ""
    }
}

struct LineView: View {
    let line: Line

    var body: some View {
        switch line.role {
        case .you:
            HStack {
                Spacer(minLength: 60)
                Text(line.text)
                    .foregroundColor(.mFg)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.mLine)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        case .bot:
            HStack(alignment: .top, spacing: 12) {
                Rectangle().fill(Color.mEye).frame(width: 2)
                Text(line.text)
                    .foregroundColor(.mFg)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
        case .note:
            Text(line.text)
                .font(.callout)
                .foregroundColor(.mMuted)
        }
    }
}

struct EyeView: View {
    let phase: Phase
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle().stroke(Color.mLine, lineWidth: 3)
            Circle()
                .trim(from: 0, to: phase == .thinking ? 0.3 : 0)
                .stroke(Color.mEye, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(pulse ? 360 : 0))
            Circle().fill(Color(red: 0.06, green: 0.06, blue: 0.07)).padding(10)
            Circle()
                .fill(Color.mEye)
                .frame(width: 20, height: 20)
                .scaleEffect(phase == .idle ? 1 : (pulse ? 1.45 : 0.85))
                .shadow(color: .mEye.opacity(0.8), radius: phase == .idle ? 6 : 14)
        }
        .onAppear { animate() }
        .onChange(of: phase) { _ in animate() }
    }

    private func animate() {
        pulse = false
        guard phase != .idle else { return }
        let duration = phase == .thinking ? 1.2 : (phase == .speaking ? 0.3 : 0.8)
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: phase != .thinking)) {
            pulse = true
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var assistant: Assistant
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("sk-ant-…", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Speichern") {
                        assistant.saveKey(key)
                        key = ""
                        if assistant.hasKey { dismiss() }
                    }
                    .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("Claude API-Schlüssel")
                } footer: {
                    Text(assistant.hasKey
                         ? "Ein Schlüssel ist gespeichert. Gib einen neuen ein, um ihn zu ersetzen."
                         : "Mechamaru braucht einen eigenen API-Schlüssel als Gehirn. Du bekommst ihn auf console.anthropic.com unter „API Keys“. Jede Antwort kostet dort ein paar Cent von deinem Guthaben. Der Schlüssel bleibt sicher auf diesem Gerät.")
                }
                if assistant.hasKey {
                    Section {
                        Button("Schlüssel löschen", role: .destructive) {
                            assistant.saveKey("")
                        }
                    }
                }
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
