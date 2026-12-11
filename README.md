# Pocket Mechamaru

Ein gruseliges Rätselspiel in Tusche und Pinsel. 24 kurze Level – jeder gelöste Code lässt eine große Blüte am Mondbaum wachsen.

**Spielen:** `index.html` im Browser öffnen (oder über GitHub Pages).

**Als iPad-App:** Den Ordner `PocketMechamaru.swiftpm` in Swift Playgrounds öffnen und auf ▶︎ tippen.

Sprachen: Deutsch, English, Türkçe.

## Assistent

`assistent.html` ist **Pocket Mechamaru, der Assistent**: ein persönlicher KI-Assistent im Jarvis-Stil, der Claude als Gehirn nutzt. Er läuft als Artifact auf claude.ai: https://claude.ai/artifact/XyiP4TY8smdoN1twveH8zP

## Mechamaru-App (iPad, mit Sprache)

`MechamaruAssistent.swiftpm` ist eine echte iPad-App ohne Eingabefeld: nur ein leuchtender Kreis. Du sprichst, der Kreis wächst mit deiner Stimme, Mechamaru denkt mit Claude und antwortet laut, und der Kreis bewegt sich mit seiner Stimme. Lange auf den Kreis drücken öffnet die Einstellungen. In Swift Playgrounds öffnen und auf ▶︎ tippen. Beim ersten Start einen eigenen API-Schlüssel von console.anthropic.com eingeben.

## Inkhead

`inkhead.html` ist **Inkhead**, ein Boss-Kampf-Spiel im Zeichentrick-Stil der 1930er: Ein lebendes Tintenfass mit Feder kämpft auf drei Inseln gegen sechs eigene Bosse (Radier-Rudi, Madame Krake, Barista Bohne, die Zucker-Zwillinge, Bleistift-Baron und König Klecks). Mit Weltkarte, Laden, Parieren, Spezialkarten und Noten. Läuft auf dem Handy (Steuerkreuz und Tasten) und mit Tastatur.

## Inkhead 3D (SwiftUI-App)

`Inkhead3D.swiftpm` ist Inkhead als echte App in 3D (SwiftUI + SceneKit): Das Tintenfass und alle sechs Bosse sind 3D-Figuren mit Cartoon-Schattierung und schwarzen Tusche-Umrissen. Gekämpft wird in der Seitenansicht in 3D-Arenen; die Weltkarte mit den drei Inseln ist begehbar und die Kamera folgt von schräg oben. Steuerung mit Touch (Kreis + Tasten), Tastatur oder Gamecontroller. In Swift Playgrounds (iPad oder Mac) öffnen und auf ▶︎ tippen.

## Inkhead (iPad-App, Vollbild)

`Inkhead.swiftpm` ist das aktuelle Spiel aus `inkhead3d.html` als echte App: Es läuft im Vollbild ohne Browser-Leiste, hat das Cover (`inkhead-cover.png`) als App-Symbol und braucht kein Internet (three.js und die Schriften liegen in `Inkhead.swiftpm/Web`). In Swift Playgrounds auf dem iPad öffnen und auf ▶︎ tippen. Nach Änderungen am Spiel `python3 inkhead-ipad.py` ausführen, damit die App die neue Version bekommt. „Zu zweit“ gibt es nur auf der Claude-Seite.

## Inkhead (Web-App für den Home-Bildschirm)

`docs/` ist das Spiel als Web-App für GitHub Pages: Zum Home-Bildschirm hinzugefügt startet es im Vollbild ohne Browser-Leiste, mit dem Cover als Symbol, und läuft nach dem ersten Öffnen auch offline. Einrichten: Repository öffentlich stellen, dann Settings → Pages → Branch `claude/tender-bell-x09clz`, Ordner `/docs`. Link: https://muazdemirci16-lab.github.io/Pocket-Mechamaru/ – wird zusammen mit der iPad-App von `python3 inkhead-ipad.py` gebaut.

## Inkhead 3D (Browser, realistisch)

`inkhead3d.html` ist Inkhead in 3D (three.js) und läuft direkt im Browser, auch auf dem iPhone.

- **Start:** Ein Theater mit roten Vorhängen, davor die beiden Tintenköpfe und darüber „Inkhead“. Ein Tipp irgendwo öffnet den Vorhang, und das Tutorial beginnt direkt auf der Bühne (mit der Frage: weitermachen oder überspringen).
- **Insel:** Die erste Insel, die Papierwiesen, ist überschaubar. Die Kamera schaut wie eine Drohne gerade von oben. Auf der Insel gibt es nur den Joystick (ganz nach außen schieben = rennen); in einen leuchtenden Ring laufen startet den Kampf oder öffnet den Laden. Einige Dorfbewohner (mit Münze über dem Kopf) schenken dir Münzen für den Laden. Der Tintensee ist gesperrt, bis Radier-Rudi besiegt ist, und der Gipfel mit der Schatzkiste, bis Madame Krake besiegt ist.
- **Tutorial:** Beim ersten Start kämpfst du gegen Boxi, einen lebenden Boxsack als leichten Übungsboss mit fünf kurzen Lektionen, in denen immer nur eine Sache passiert (laufen, einmal springen, schießen, parieren, kurzer Kampf). Bei jeder neuen Lektion steht das Spiel kurz still und wird grau, damit man die Aufgabe lesen kann. Vorher fragt das Spiel „Tutorial spielen“ oder „Tutorial überspringen“; während des Tutorials kann man es in der Pause auch überspringen.
- **Kämpfe:** Seitenansicht wie im Zeichentrickfilm, mit schwarzen Umrissen und Filmkorn. Die Bosse sind schneller und zäher, dazu Bildschirm-Blitze, Wackeln und mehr Effekte.
- **Run & Gun:** Drei Lauf-Level (Wiesenlauf, Kaffeeklatsch-Rennen, Federkiel-Sprint) mit Plattformen, Tintenpfützen, Kanonen, fliegenden Papiervögeln, hüpfenden Zuckerwürfeln und je drei versteckten Münzen.
- **Story:** Beim ersten Start erzählen vier kurze bebilderte Seiten (nicht überspringbar, danach folgt direkt das Pflicht-Tutorial), wie Ink Evil die Farben und Inkheads Schwester Tinta raubt.
- **Animationen:** Lauf-Zyklus mit Vorlage, Hüpfen, Kopf- und Federwippen und Staubwölkchen; Parieren ist ein Rückwärtssalto.
- **Die Geisterglocke:** Parier-Level auf der ersten Insel. Schwarzen Geistern ausweichen, pinke parieren, bevor sie die Glocke berühren (12 Paraden zum Sieg).
- **Schwierigkeit:** Vor jedem Level erscheint eine schwarze Titelkarte mit Leicht, Normal oder Experte.
- **Kampfmusik:** Hot-Jazz-Stück in A-B-A-Form mit Trompete, Klarinette, Klavier, Walking-Bass und Besen-Schlagzeug.
- **Kampf-Schriftzüge:** „Ready?“, „Le'de Rip!“ und „Inked Out!“ erscheinen riesig in weißer Schreibschrift. Hintergrund mit ziehenden Wolken, Vögeln und schwebendem Staub; kräftigere Sounds für Springen, Dash, Parieren und Treffer.
- **Joystick:** Bleibt an seinem Platz; tippt man woanders auf die linke Seite, springt er dorthin. Der Knopf folgt dem Finger in jede Richtung.
- **Kampfknöpfe:** Weiße Inkhead-Silhouetten mit weißem Schatten zeigen die Pose (Springen, Dash, EX, Feuer).
- **Kampf-Anzeige & Stoppuhr:** Leben und Karten stehen unten rechts, Joystick und Knöpfe sitzen höher, der Springen-Knopf ist ein großer Kreis. Unten in der Mitte läuft eine Stoppuhr (mm:ss,hh) mit dem Rekord pro Level und Schwierigkeit – wer schneller ist, bekommt „Neuer Rekord!“.
- **Ansager-Stimme:** Eine tiefe englische Männerstimme (Sprachausgabe des Geräts) ruft „Ready?“, „Let her rip!“ und beim Sieg über einen Boss „Inked out!“ – sie wird jetzt bei jedem Antippen freigeschaltet, damit sie auch auf dem iPad sicher spricht. Die Stoppuhr läuft jetzt auch im Tutorial.
- **Verletzter Boss:** Nach „Inked Out!“ bleibt der besiegte Boss etwa 10 Sekunden lang zerzaust stehen – mit Kopfverband, Pflastern, Beule und Schwindel-Sternen, schwankend – erst danach kommen die Ergebnisse.
- **Reisen:** Pause auf der Insel → „Reisen“ → Ort antippen: Inkhead taucht direkt neben dem Boss, dem Run-&-Gun-Level, der Geisterglocke oder dem Laden auf. Gesperrte Orte (noch zu Brücke/Insel) sind ausgegraut.
- **Ticktack-Toni:** Neuer Boss auf den Papierwiesen: ein goldener Wecker mit bösem Grinsen. Er hüpft wie Radier-Rudi, wirft Zahnräder (rollend, im Bogen, als Regen, später ein riesiges Rollrad) und klingelt bei jeder neuen Phase. Seine Uhrwerk-Arena hat eine große Wanduhr und Zahnräder, die im Sekundentakt ticken – mit Tick-Tack-Geräusch.
- **Steigende Schwierigkeit:** Die ersten Bosse (Radier-Rudi, Madame Krake) sind langsamer und haben weniger Leben, jeder weitere Boss wird etwas schneller und stärker, Ink Evil ist am schwersten. Gilt zusätzlich zu Leicht/Normal/Experte.
- **Automatisch speichern:** Nach jedem Sieg, Kauf und Skin-Wechsel, alle 15 Sekunden auf der Insel und sobald die App geschlossen oder in den Hintergrund gelegt wird.
- **Ladebildschirm:** Ganz schwarz, unten rechts tanzt ein Baby-Toaster. Sobald alles geladen ist, springt das Brot hoch und das Spiel erscheint.
- **Cover:** Gelber Hintergrund, Inkhead und Tinta auf einem tintenbekleckerten Papierstapel, darunter „Inkhead“.
- **Zu zweit spielen:** Pause → „Zu zweit“ → Raum erstellen (4-stelliger Code) oder mit Code beitreten. Ihr seht euch auf der Insel; wer einen Kampf startet, nimmt den anderen mit. Beide kämpfen gegen denselben Boss mit geteilter (größerer) Lebensleiste. Wer ausläuft, wartet, bis der Partner gewinnt oder auch ausläuft. Läuft über die Raum-Funktion der Claude-Seite: Beide müssen eingeloggt sein und Zugriff auf die Seite haben.
- **Bewohner:** Leute mit Gegenstand-Köpfen (Suppenschüssel, Teekanne, Glühbirne, Milchflasche, Salzstreuer, Tintenfass), mit Armen, Handschuhen, Fliege und Gesicht; sie winken, wenn man vorbeikommt.
- **Tinta:** Inkheads Schwester (rote Tinte, blaue Hose, pinke Schleife) läuft immer neben ihm her und schießt im Kampf mit.
- **Skins:** Im Tintenladen gibt es Skins für Inkhead (Waldtinte, Sonnengelb, Pflaumenmus, Mitternacht, Goldtinte), jeweils mit Vorschaubild.
- **Spielstände:** Drei Speicherplätze mit Bild, Fortschritt und „Zuletzt gespielt“. Gespeichert wird über das Pausenmenü oder beim Verlassen (Frage: Speichern oder nicht).
- **Tod:** Wer ausläuft, schwebt als kleine Seele mit Heiligenschein nach oben. Die Bosse sind fair eingestellt, Inkhead läuft im Kampf schneller.
