# Battleground (Roblox)

Ein Kampfspiel im Battleground-Stil mit einem eigenen Schwertkämpfer, dem **Klingenkrieger**.
Das Spiel wird komplett per Code gebaut und über die Roblox Open Cloud API hochgeladen. Roblox Studio wird dafür nicht gebraucht.

## Attacken

| Attacke | Handy | PC | Was sie macht |
|---|---|---|---|
| Schlag | großer Knopf (halten) | Linksklick | 4er-Combo, der 4. Treffer schleudert weg |
| Energiestoß | Knopf | 1 | Leuchtkugel, explodiert beim Treffer |
| Sturmschnitt | Knopf | 2 | Blitzschneller Sprint, trifft alles auf dem Weg |
| Himmelsschlag | Knopf | 3 | Wirft Gegner in die Luft, bricht den Block |
| Sternenklinge (Ultimate) | goldener Knopf | G | Sprung und riesiger Aufprall; die Leiste füllt sich durch Treffer |
| Block | Knopf (halten) | F (halten) | Fängt 80 % des Schadens von vorne ab |

Dazu gibt es eine Arena mit Säulen und Felsen, drei **Trainingspuppen** zum Üben und eine **Kills**-Rangliste.

## Ändern

Fast alles steht in `src/ReplicatedStorage/FighterConfig.luau`: Name, Farben, Schaden, Cooldowns und Reichweiten.

## Dateien

- `src/ServerScriptService/ArenaBuilder.server.luau` – baut die Karte
- `src/ServerScriptService/CombatServer.server.luau` – Kampfsystem (Treffer, Schaden, Puppen, Kills)
- `src/StarterPlayer/StarterPlayerScripts/FighterClient.client.luau` – Knöpfe, Tasten, Zielhilfe
- `build.py` – baut daraus `build/Battleground.rbxlx`
- `publish.sh <UNIVERSE_ID> <PLACE_ID>` – baut und lädt das Spiel hoch (braucht einen Open-Cloud-API-Schlüssel)

Der Ordner ist auch mit Rojo kompatibel (`default.project.json`), falls du später doch Roblox Studio benutzt.
