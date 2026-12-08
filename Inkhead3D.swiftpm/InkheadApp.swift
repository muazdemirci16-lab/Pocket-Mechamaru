import SwiftUI
import SceneKit

@main
struct InkheadApp: App {
    @StateObject private var game = Game()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(game)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}

enum Ink {
    static let color = Color(red: 0.114, green: 0.09, blue: 0.07)
    static let cream = Color(red: 0.94, green: 0.88, blue: 0.75)
    static let red = Color(red: 0.78, green: 0.21, blue: 0.17)
    static let pink = Color(red: 1, green: 0.37, blue: 0.66)
    static let gold = Color(red: 1, green: 0.85, blue: 0.29)
    static func font(_ size: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: size, weight: w, design: .serif) }
}

struct SceneHost: UIViewRepresentable {
    let view: SCNView
    func makeUIView(context: Context) -> SCNView { view }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

struct RootView: View {
    @EnvironmentObject var game: Game

    var body: some View {
        ZStack {
            SceneHost(view: game.view).ignoresSafeArea()
            FilmLook().ignoresSafeArea().allowsHitTesting(false)
            if game.mode == .fight && game.panel == nil { HUDView() }
            if let b = game.banner { BannerView(text: b, sub: game.subBanner).allowsHitTesting(false) }
            if game.mode == .map && game.panel == nil { MapHint() }
            if game.panel == nil && game.mode != .title {
                ControlsView()
                PauseButton()
            }
            if let p = game.panel { PanelView(panel: p) }
        }
    }
}

// MARK: - Old film look: warm wash, vignette, flickering grain

struct FilmLook: View {
    var body: some View {
        ZStack {
            Color(red: 0.55, green: 0.36, blue: 0.12).opacity(0.1)
            RadialGradient(colors: [.clear, Color(red: 0.12, green: 0.07, blue: 0.03).opacity(0.62)], center: .center, startRadius: 180, endRadius: 700)
            TimelineView(.animation(minimumInterval: 1.0 / 20)) { _ in
                Canvas { ctx, size in
                    for _ in 0..<260 {
                        let r = CGRect(x: .random(in: 0...size.width), y: .random(in: 0...size.height), width: 1.6, height: 1.6)
                        ctx.fill(Path(r), with: .color(.black.opacity(0.28)))
                    }
                    if Double.random(in: 0...1) < 0.1 {
                        let x = CGFloat.random(in: 0...size.width)
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x + .random(in: -20...20), y: size.height))
                        ctx.stroke(p, with: .color(Color(red: 0.16, green: 0.1, blue: 0.04).opacity(0.35)), lineWidth: 1)
                    }
                }
            }
        }
    }
}

// MARK: - HUD

struct HUDView: View {
    @EnvironmentObject var game: Game

    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Text("HP \(max(0, game.hp))")
                    .font(Ink.font(20, .black))
                    .foregroundColor(game.hp <= 1 ? .white : Ink.color)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(game.hp <= 1 ? Ink.red : Ink.cream))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.color, lineWidth: 3))
                ForEach(0..<5, id: \.self) { i in
                    CardView(fill: min(1, max(0, game.cards - Double(i))))
                }
                Spacer()
            }
            Spacer()
        }
        .padding(.leading, 24)
        .padding(.top, 14)
    }
}

struct CardView: View {
    let fill: Double

    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(Color(white: 0.2))
            Rectangle().fill(fill >= 1 ? Ink.cream : Ink.red).frame(height: 32 * fill)
            if fill >= 1 {
                Image(systemName: "drop.fill")
                    .font(.system(size: 11))
                    .foregroundColor(Ink.color)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 21, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Ink.color, lineWidth: 2.5))
    }
}

struct BannerView: View {
    let text: String
    let sub: String?

    var body: some View {
        VStack(spacing: 6) {
            outlined(Text(text).font(Ink.font(62, .black)).foregroundColor(sub == nil ? Ink.gold : Ink.cream))
            if let s = sub {
                outlined(Text(s).font(Ink.font(24, .bold)).foregroundColor(Ink.cream))
            }
        }
        .multilineTextAlignment(.center)
        .padding()
    }

    private func outlined(_ t: Text) -> some View {
        t.shadow(color: Ink.color, radius: 0, x: 3, y: 3)
            .shadow(color: Ink.color, radius: 0, x: -2, y: -2)
            .shadow(color: Ink.color, radius: 0, x: 2, y: -2)
            .shadow(color: Ink.color, radius: 0, x: -2, y: 2)
    }
}

struct MapHint: View {
    @EnvironmentObject var game: Game

    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Image(systemName: "centsign.circle.fill").font(.system(size: 26)).foregroundColor(Ink.gold)
                Text("× \(game.save.coins)").font(Ink.font(22)).foregroundColor(Ink.cream)
                    .shadow(color: Ink.color, radius: 0, x: 2, y: 2)
                Spacer()
            }
            .padding(.leading, 24)
            .padding(.top, 14)
            Spacer()
            if let n = game.nearLabel {
                Text("\(n) · Springen = Betreten")
                    .font(Ink.font(18))
                    .foregroundColor(Ink.color)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Ink.cream))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Ink.color, lineWidth: 3))
                    .padding(.bottom, 24)
            } else {
                Text("Laufen mit dem Kreis oder auf die Karte tippen")
                    .font(Ink.font(14, .bold))
                    .foregroundColor(Ink.cream)
                    .shadow(color: Ink.color, radius: 0, x: 1, y: 1)
                    .padding(.bottom, 10)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Touch controls

struct ControlsView: View {
    @EnvironmentObject var game: Game

    var body: some View {
        VStack {
            Spacer()
            HStack(alignment: .bottom) {
                StickView()
                Spacer()
                VStack(alignment: .trailing, spacing: 10) {
                    if game.mode == .fight {
                        HStack(spacing: 10) {
                            HoldButton(label: "EX", key: "ex", width: 60, tint: Ink.pink)
                            HoldButton(label: "Dash", key: "dash", width: 60, tint: Ink.cream)
                            FireToggle()
                        }
                    }
                    HoldButton(label: "Springen", key: "jump", width: 200, tint: Ink.cream)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        }
    }
}

struct StickView: View {
    @EnvironmentObject var game: Game
    @State private var knob = CGSize.zero
    private let R: CGFloat = 70

    var body: some View {
        ZStack {
            Circle().fill(Ink.cream.opacity(0.12))
            Circle().stroke(Ink.cream.opacity(0.75), lineWidth: 3)
            Circle().fill(Ink.cream)
                .overlay(Circle().stroke(Ink.color, lineWidth: 3))
                .frame(width: 58, height: 58)
                .offset(knob)
        }
        .frame(width: R * 2, height: R * 2)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    var dx = v.location.x - R, dy = v.location.y - R
                    let m = sqrt(dx * dx + dy * dy)
                    if m > R { dx *= R / m; dy *= R / m }
                    knob = CGSize(width: dx, height: dy)
                    game.stick = CGPoint(x: dx / R, y: dy / R)
                }
                .onEnded { _ in
                    knob = .zero
                    game.stick = .zero
                }
        )
        .opacity(0.85)
    }
}

struct HoldButton: View {
    @EnvironmentObject var game: Game
    let label: String
    let key: String
    let width: CGFloat
    let tint: Color
    @State private var down = false

    var body: some View {
        Text(label)
            .font(Ink.font(15))
            .foregroundColor(down ? Ink.color : tint)
            .frame(width: width, height: 60)
            .background(Capsule().fill(down ? Ink.cream : Ink.color.opacity(0.75)))
            .overlay(Capsule().stroke(tint, lineWidth: 3))
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !down {
                            down = true
                            game.held.insert(key)
                            Synth.shared.start()
                        }
                    }
                    .onEnded { _ in
                        down = false
                        game.held.remove(key)
                    }
            )
            .opacity(0.85)
    }
}

struct FireToggle: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Button { game.autoFire.toggle() } label: {
            Text("Feuer")
                .font(Ink.font(14))
                .foregroundColor(Ink.cream)
                .frame(width: 60, height: 60)
                .background(Circle().fill(game.autoFire ? Ink.red : Ink.color.opacity(0.75)))
                .overlay(Circle().stroke(Ink.cream, lineWidth: 3))
        }
        .opacity(0.85)
    }
}

struct PauseButton: View {
    @EnvironmentObject var game: Game

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button { game.panel = .pause } label: {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Ink.cream)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Ink.color.opacity(0.65)))
                        .overlay(Circle().stroke(Ink.cream, lineWidth: 3))
                }
                .accessibilityLabel("Pause")
            }
            Spacer()
        }
        .padding(.trailing, 24)
        .padding(.top, 12)
    }
}

// MARK: - Menus, printed like old title cards

struct InkButton: ButtonStyle {
    var alt = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Ink.font(17))
            .padding(.horizontal, 22)
            .frame(minHeight: 46)
            .foregroundColor(alt ? Ink.color : .white)
            .background(Capsule().fill(alt ? Ink.cream : Ink.red))
            .overlay(Capsule().stroke(Ink.color, lineWidth: 3))
            .background(Capsule().fill(Ink.color).offset(x: 3, y: 3))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

struct PanelView: View {
    @EnvironmentObject var game: Game
    let panel: Game.Panel

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                card
                ScrollView { card }
            }
            .padding(.vertical, 12)
        }
    }

    private var card: some View {
        VStack(spacing: 10) { content }
            .multilineTextAlignment(.center)
            .foregroundColor(Ink.color)
            .padding(24)
            .frame(maxWidth: 580)
            .background(RoundedRectangle(cornerRadius: 14).fill(Ink.cream))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Ink.color, lineWidth: 4))
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.black).offset(x: 8, y: 8))
            .padding(.horizontal, 20)
    }

    @ViewBuilder private var content: some View {
        switch panel {
        case .title: TitleCard()
        case .confirmNew: ConfirmCard()
        case .boss(let id): BossCard(info: bossInfo(id))
        case .shop: ShopCard()
        case .result(let r): ResultCard(r: r)
        case .death(let d): DeathCard(d: d)
        case .pause: PauseCard()
        case .end: EndCard()
        }
    }
}

struct HelpText: View {
    var body: some View {
        Text("Kreis: laufen und zielen (nach oben schieben = nach oben schießen, nach unten = ducken). **Springen**: springen, in der Luft nochmal auf etwas **Pinkes** = Parieren. **Dash**: ausweichen. **EX**: Spezialschuss, bei 5 Karten die Tintenflut. **Feuer**: Dauerfeuer an/aus.\nTastatur: Pfeile, Z springen, X schießen, Shift Dash, V Spezial, C stehen & zielen, Esc Pause.")
            .font(Ink.font(13, .regular))
            .opacity(0.8)
    }
}

struct TitleCard: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Text("INKHEAD").font(Ink.font(64, .black)).foregroundColor(Ink.red)
            .shadow(color: Ink.color, radius: 0, x: 4, y: 4)
        Text("**König Klecks hat alle Farben der Welt aufgesaugt.** Nur ein kleines Tintenfass mit Feder auf dem Kopf traut sich, ihm die Stirn zu bieten. Lauf über drei Inseln, besiege seine fünf Handlanger und dann den König selbst.")
            .font(Ink.font(16, .regular))
        HStack(spacing: 12) {
            Button(game.save.beaten.isEmpty ? "Spielen" : "Weiterspielen") { game.toMap() }.buttonStyle(InkButton())
            if !game.save.beaten.isEmpty {
                Button("Neues Spiel") { game.panel = .confirmNew }.buttonStyle(InkButton(alt: true))
            }
        }
        HelpText()
    }
}

struct ConfirmCard: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Text("Wirklich neu anfangen?").font(Ink.font(32, .black))
        Text("Alle Siege, Noten und Münzen werden gelöscht.").font(Ink.font(16, .regular))
        HStack(spacing: 12) {
            Button("Ja, neu") { game.newGame() }.buttonStyle(InkButton())
            Button("Nein") { game.panel = .title }.buttonStyle(InkButton(alt: true))
        }
    }
}

struct BossCard: View {
    @EnvironmentObject var game: Game
    let info: BossInfo

    var body: some View {
        Text(info.name).font(Ink.font(36, .black))
        Text(info.sub).font(Ink.font(17, .regular)).italic()
        Text(ISLANDS[info.island].name + (game.save.beaten[info.id].map { " · beste Note: \($0)" } ?? ""))
            .font(Ink.font(14, .bold)).opacity(0.75)
        Text("Waffe: \(ITEMS.first { $0.id == game.save.weapon }?.name ?? "")" + (game.save.charm.isEmpty ? "" : " · Talisman: Extra-Herz"))
            .font(Ink.font(14, .regular)).opacity(0.75)
        HStack(spacing: 12) {
            Button("Kämpfen!") { game.startFight(info.id) }.buttonStyle(InkButton())
            Button("Zurück") { game.toMap() }.buttonStyle(InkButton(alt: true))
        }
    }
}

struct ShopCard: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Text("Tintenladen").font(Ink.font(36, .black))
        Text("Du hast \(game.save.coins) Münzen. Jeder neue Sieg bringt 2.").font(Ink.font(14, .regular)).opacity(0.8)
        ForEach(ITEMS, id: \.id) { item in
            ShopRow(item: item)
        }
        Button("Zurück zur Karte") { game.toMap() }.buttonStyle(InkButton(alt: true))
    }
}

struct ShopRow: View {
    @EnvironmentObject var game: Game
    let item: Item

    var body: some View {
        let owned = game.save.owned.contains(item.id)
        let equipped = item.charm ? game.save.charm == item.id : game.save.weapon == item.id
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(Ink.font(17))
                Text(item.desc).font(Ink.font(13, .regular)).opacity(0.8)
            }
            .multilineTextAlignment(.leading)
            Spacer()
            if owned {
                Button(equipped ? (item.charm ? "Ablegen" : "Ausgerüstet") : "Ausrüsten") { game.equip(item) }
                    .buttonStyle(InkButton(alt: equipped))
                    .disabled(equipped && !item.charm)
            } else {
                Button("\(item.price) Münzen") { game.buy(item) }
                    .buttonStyle(InkButton())
                    .disabled(game.save.coins < item.price)
                    .opacity(game.save.coins < item.price ? 0.5 : 1)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.97, green: 0.93, blue: 0.85)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Ink.color, lineWidth: 3))
    }
}

struct ResultCard: View {
    @EnvironmentObject var game: Game
    let r: ResultInfo

    var body: some View {
        Text("Sieg über \(r.name)!").font(Ink.font(32, .black))
        Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 4) {
            row("Zeit", r.time)
            row("Leben übrig", "\(r.hp)")
            row("Paraden", "\(r.parries)")
            row("Spezialkarten", "\(r.ex)")
            if r.coins > 0 { row("Münzen", "+\(r.coins)") }
        }
        .font(Ink.font(16, .bold))
        Text("Note").font(Ink.font(13, .regular))
        Text(r.grade).font(Ink.font(72, .black)).foregroundColor(Ink.red)
            .shadow(color: Ink.color, radius: 0, x: 4, y: 4)
        HStack(spacing: 12) {
            if r.id == "klecks" {
                Button("Weiter") { game.panel = .end }.buttonStyle(InkButton())
            } else {
                Button("Zur Karte") { game.toMap() }.buttonStyle(InkButton())
            }
            Button("Nochmal") { game.startFight(r.id) }.buttonStyle(InkButton(alt: true))
        }
    }

    private func row(_ a: String, _ b: String) -> some View {
        GridRow {
            Text(a)
            Text(b).gridColumnAlignment(.trailing)
        }
    }
}

struct DeathCard: View {
    @EnvironmentObject var game: Game
    let d: DeathInfo

    var body: some View {
        Text("Du bist ausgelaufen!").font(Ink.font(34, .black))
        Text("\(d.name) hat noch Tinte übrig.").font(Ink.font(16, .regular))
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(red: 0.85, green: 0.78, blue: 0.62))
                Capsule().fill(Ink.red).frame(width: max(18, g.size.width * d.progress))
                ForEach(d.marks.indices, id: \.self) { i in
                    Rectangle().fill(Ink.color).frame(width: 3, height: 26).offset(x: g.size.width * d.marks[i])
                }
                Image(systemName: "drop.fill")
                    .font(.system(size: 30))
                    .foregroundColor(Ink.color)
                    .offset(x: g.size.width * d.progress - 12, y: -16)
            }
            .overlay(Capsule().stroke(Ink.color, lineWidth: 3))
        }
        .frame(height: 18)
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        Text("So weit bist du gekommen: \(Int((d.progress * 100).rounded())) %").font(Ink.font(14, .regular))
        HStack(spacing: 12) {
            Button("Nochmal") { game.startFight(d.id) }.buttonStyle(InkButton())
            Button("Zur Karte") { game.toMap() }.buttonStyle(InkButton(alt: true))
        }
    }
}

struct PauseCard: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Text("Pause").font(Ink.font(38, .black))
        HStack(spacing: 10) {
            Button("Weiter") { game.resume() }.buttonStyle(InkButton())
            if game.mode == .fight {
                Button("Neu starten") { game.restart() }.buttonStyle(InkButton(alt: true))
                Button("Zur Karte") { game.toMap() }.buttonStyle(InkButton(alt: true))
            } else {
                Button("Titelbild") { game.showTitle() }.buttonStyle(InkButton(alt: true))
            }
            Button(game.muted ? "Ton an" : "Ton aus") { game.toggleMute() }.buttonStyle(InkButton(alt: true))
        }
        HelpText()
    }
}

struct EndCard: View {
    @EnvironmentObject var game: Game

    var body: some View {
        Text("Die Farbe ist zurück!").font(Ink.font(40, .black)).foregroundColor(Ink.red)
        Text("König Klecks ist ausgekleckst. Die Wiesen werden wieder grün, der Kaffee wieder braun und der Himmel wieder blau. Inkhead korkt sich zu und macht ein Nickerchen.")
            .font(Ink.font(16, .regular))
        Text("Du kannst jeden Boss nochmal spielen und deine Noten verbessern.").font(Ink.font(14, .regular)).opacity(0.8)
        Button("Zur Karte") { game.toMap() }.buttonStyle(InkButton())
    }
}
