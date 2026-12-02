#!/usr/bin/env bash
# Baut das Spiel und lädt es über die Roblox Open Cloud API in dein Spiel hoch.
#
# Benutzung:  ./publish.sh <UNIVERSE_ID> <PLACE_ID>
# Der API-Schlüssel kommt aus der Umgebungsvariable ROBLOX_API_KEY.
# (In der Claude-Cloud-Sitzung setzt der Netzwerk-Proxy den Schlüssel automatisch ein.)
set -euo pipefail

UNIVERSE_ID="${1:?Universe-ID fehlt}"
PLACE_ID="${2:?Place-ID fehlt}"
API_KEY="${ROBLOX_API_KEY:-wird-vom-proxy-ersetzt}"

cd "$(dirname "$0")"
python3 build.py

curl --fail-with-body -sS -X POST \
  "https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=Published" \
  -H "x-api-key: ${API_KEY}" \
  -H "Content-Type: application/xml" \
  --data-binary @build/Battleground.rbxlx
echo
echo "Hochgeladen! Öffne das Spiel in der Roblox-App, um es zu testen."
