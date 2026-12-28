#!/bin/zsh
# Compila e reinstalla Turni sull'iPhone. Usa il simulatore solo se è già acceso o se l'iPhone non è raggiungibile.
# Uso: scripts/deploy.sh [--if-changed]
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID=app.turni
SIM_NAME="iPhone 15 Pro"
# Con il solo nome xcodebuild cerca nell'ultima versione di iOS: si usa l'ID del simulatore.
SIM_ID=$(xcrun simctl list devices available | grep -F "$SIM_NAME (" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | head -1 || true)
STAMP=build/.last-deploy
LOG=build/deploy.log
mkdir -p build

if [[ "${1:-}" == "--if-changed" && -f $STAMP ]]; then
  if [[ -z "$(find Turni TurniTests project.yml -newer $STAMP -type f 2>/dev/null | head -1)" ]]; then
    exit 0
  fi
fi

: > $LOG
xcodegen generate --quiet >> $LOG 2>&1
results=()

# iPhone fisico: via cavo ("connected") o abbinato e raggiungibile via rete ("available").
DEVICE_ID=$(xcrun devicectl list devices 2>/dev/null \
  | grep -i iphone | grep -i physical | grep -E 'connected|available' | grep -vE 'unavailable|disconnected' \
  | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}|[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | head -1 || true)
iphone_ok=false
if [[ -n "$DEVICE_ID" ]]; then
  # Sull'iPhone installa la build Release: ottimizzata e molto più fluida della Debug.
  # Destinazione generica: la compilazione non dipende dalla connessione al telefono.
  if xcodebuild -project Turni.xcodeproj -scheme Turni -configuration Release \
       -destination "generic/platform=iOS" -derivedDataPath build -allowProvisioningUpdates build >> $LOG 2>&1; then
    # Via rete il primo tentativo può cadere: si riprova.
    for attempt in 1 2 3; do
      if xcrun devicectl device install app --device "$DEVICE_ID" build/Build/Products/Release-iphoneos/Turni.app >> $LOG 2>&1; then
        iphone_ok=true
        break
      fi
      sleep 5
    done
    if $iphone_ok; then
      xcrun devicectl device process launch --terminate-existing --device "$DEVICE_ID" $BUNDLE_ID >> $LOG 2>&1 \
        && results+=("iPhone ✓") || results+=("iPhone ✓ (installata; sblocca il telefono per aprirla)")
    else
      results+=("iPhone non raggiungibile")
    fi
  else
    results+=("iPhone ✗")
  fi
else
  results+=("iPhone non collegato")
fi

# Simulatore: solo se è già acceso, o se l'app non è arrivata sull'iPhone.
sim_booted=false
if xcrun simctl list devices booted | grep -qF "$SIM_NAME ("; then sim_booted=true; fi
if $sim_booted || ! $iphone_ok; then
  if xcodebuild -project Turni.xcodeproj -scheme Turni -configuration Debug \
       -destination "platform=iOS Simulator,id=$SIM_ID" -derivedDataPath build build >> $LOG 2>&1; then
    xcrun simctl boot "$SIM_ID" >/dev/null 2>&1 || true
    xcrun simctl install "$SIM_ID" build/Build/Products/Debug-iphonesimulator/Turni.app >> $LOG 2>&1
    xcrun simctl launch --terminate-running-process "$SIM_ID" $BUNDLE_ID >> $LOG 2>&1 || true
    results+=("Simulatore ✓")
  else
    results+=("Simulatore ✗")
  fi
else
  results+=("Simulatore spento, saltato")
fi

touch $STAMP
echo "Turni reinstallata: ${(j: · :)results}"
if [[ "${results[*]}" == *"✗"* ]]; then
  echo "Errori (da $LOG):"
  grep -E "error:|Error|failed" $LOG | grep -v "^$" | head -15
  exit 2
fi
