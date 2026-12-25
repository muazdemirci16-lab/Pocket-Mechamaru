# Pocket Mechamaru

Ein gruseliges Rätselspiel in Tusche und Pinsel. 24 kurze Level – jeder gelöste Code lässt eine große Blüte am Mondbaum wachsen.

**Spielen:** `index.html` im Browser öffnen (oder über GitHub Pages).

**Als iPad-App:** Den Ordner `PocketMechamaru.swiftpm` in Swift Playgrounds öffnen und auf ▶︎ tippen.

Sprachen: Deutsch, English, Türkçe.

## Assistent

`assistent.html` ist **Pocket Mechamaru, der Assistent**: ein persönlicher KI-Assistent im Jarvis-Stil, der Claude als Gehirn nutzt. Er läuft als Artifact auf claude.ai: https://claude.ai/artifact/XyiP4TY8smdoN1twveH8zP

## Mechamaru-App (iPad, mit Sprache)

`MechamaruAssistent.swiftpm` ist eine echte iPad-App ohne Eingabefeld: nur ein leuchtender Kreis. Du sprichst, der Kreis wächst mit deiner Stimme, Mechamaru denkt mit Claude und antwortet laut, und der Kreis bewegt sich mit seiner Stimme. Lange auf den Kreis drücken öffnet die Einstellungen. In Swift Playgrounds öffnen und auf ▶︎ tippen. Beim ersten Start einen eigenen API-Schlüssel von console.anthropic.com eingeben.

## Aeris (3D-Spiel)

`aeris.html` ist **Aeris**: ein realistisches 3D-Actionspiel mit Kairo als Held, filmischem Anfang, eigener Musik und Kämpfen im Tal unter der schwebenden Stadt. Die Datei enthält alles und läuft direkt im Browser, auch auf dem iPad.

Quelltext in `aeris/`: `welt.js` (Landschaft), `kairo.js` (Figur), `spiel.js` (Ablauf, Kampf, Filmszenen), `musik.js` (Musik). Neu bauen: `cd aeris && npm install && npm run build`.

Bäume, Rinde, Blätter, Boden und Felsen stammen aus [ez-tree](https://github.com/dgreenheck/ez-tree) (MIT, siehe `aeris/assets/LIZENZ-ez-tree.txt`), 3D-Technik: three.js (MIT). Himmel und Musik sind selbst erzeugt.
