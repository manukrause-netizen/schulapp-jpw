#!/bin/bash
# Lehrerpult für App Store Connect bauen und hochladen (TestFlight / Custom App).
#
# Aufruf (im Terminal, im Ordner des Repos):
#   v2/appstore/hochladen.sh            → bauen, signieren, hochladen
#   v2/appstore/hochladen.sh --nur-archiv → nur Archiv bauen (danach in Xcode → Organizer prüfen/hochladen)
#
# Voraussetzungen (einmalig, siehe v2/appstore/ANLEITUNG.md):
#   - Xcode → Einstellungen → Accounts: Apple-Account des bezahlten Entwicklerteams angemeldet
#   - Team-ID (10 Zeichen) in v2/appstore/team.local eintragen (Datei ist in .gitignore, nie committen)
#     oder beim Aufruf mitgeben: TEAM_ID=ABCDE12345 v2/appstore/hochladen.sh
set -euo pipefail

HIER="$(cd "$(dirname "$0")" && pwd)"
PROJEKT="$HIER/../SchulAppV2.xcodeproj"
ZIEL="${ZIEL:-$HOME/Developer/lehrerpult-appstore}"

if [ -z "${TEAM_ID:-}" ] && [ -f "$HIER/team.local" ]; then
  TEAM_ID="$(tr -d '[:space:]' < "$HIER/team.local")"
fi
if [ -z "${TEAM_ID:-}" ]; then
  echo "Keine Team-ID. Bitte in $HIER/team.local eintragen (nur die 10 Zeichen)." >&2
  exit 1
fi

# Build-Nummer muss bei jedem Upload größer sein: Datum + Uhrzeit, z. B. 202612201015
BUILD="${BUILD:-$(date +%Y%m%d%H%M)}"
ARCHIV="$ZIEL/Lehrerpult-$BUILD.xcarchive"
mkdir -p "$ZIEL"

echo "▶ Archiv bauen (Build $BUILD) …"
xcodebuild archive \
  -project "$PROJEKT" \
  -scheme SchulAppV2 \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIV" \
  -derivedDataPath "$ZIEL/DerivedData" \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CURRENT_PROJECT_VERSION="$BUILD" \
  | grep -E "error:|warning: .*(sign|provision)|ARCHIVE (SUCCEEDED|FAILED)" || true

if [ ! -d "$ARCHIV" ]; then
  echo "✗ Archiv fehlgeschlagen. Ohne Filter erneut starten: xcodebuild … (siehe ANLEITUNG.md)" >&2
  exit 1
fi
echo "✓ Archiv: $ARCHIV"

if [ "${1:-}" = "--nur-archiv" ]; then
  open "$ARCHIV"   # öffnet den Organizer
  exit 0
fi

OPTIONEN="$ZIEL/ExportOptions-$BUILD.plist"
cp "$HIER/ExportOptions.plist" "$OPTIONEN"
plutil -replace teamID -string "$TEAM_ID" "$OPTIONEN"

echo "▶ Hochladen zu App Store Connect …"
xcodebuild -exportArchive \
  -archivePath "$ARCHIV" \
  -exportOptionsPlist "$OPTIONEN" \
  -exportPath "$ZIEL/export-$BUILD" \
  -allowProvisioningUpdates

echo "✓ Hochgeladen: Lehrerpult $(/usr/libexec/PlistBuddy -c 'Print :ApplicationProperties:CFBundleShortVersionString' "$ARCHIV/Info.plist") (Build $BUILD)."
echo "  Nach 10–30 Minuten erscheint der Build in App Store Connect unter TestFlight."
