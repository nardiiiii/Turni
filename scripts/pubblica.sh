#!/bin/bash
# Pubblica Turni per SideInstaller (sorgente in formato AltStore).
#   scripts/pubblica.sh prepara "Novità"   → solo sul Mac: compila, controlla, crea IPA e JSON
#   scripts/pubblica.sh pubblica           → mette online la versione preparata
# L'IPA esce senza firma: la firma SideInstaller sul telefono.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="${REPO:-nardiiiii/Turni}"
WORK="$HOME/Library/Caches/turni-release"
PENDING="$WORK/pending"
JSON="$ROOT/turni.json"
stop() { echo "STOP: $*" >&2; exit 1; }

controlla() { # cartella: nessun dato personale in nessun file
  local p rc found=0 patterns=("/Users/" "privaterelay" "PRIVATE KEY" "ShifterImport")
  # Letti dal Mac al momento, così non restano scritti nel codice.
  for p in "$(git config --global user.email || true)" "$(id -F 2>/dev/null || true)" "$(id -un)" \
           "$(sed -nE 's/^DEVELOPMENT_TEAM *= *([A-Z0-9]+).*/\1/p' "$ROOT/Config/Local.xcconfig" 2>/dev/null || true)"; do
    if [ ${#p} -ge 5 ]; then patterns+=("$p"); fi
  done
  for p in "${patterns[@]}"; do
    rc=0; LC_ALL=C grep -raliF --exclude-dir=.git -e "$p" "$1" || rc=$?
    case $rc in 0) echo "  ^ contiene un dato personale"; found=1 ;; 1) ;; *) stop "controllo privacy non eseguito" ;; esac
  done
  if find "$1" \( -name '*.store*' -o -name '*.sqlite*' -o -name '*.Shifter' -o -name '*.mobileprovision' \) | grep .; then found=1; fi
  [ $found = 0 ] || stop "controllo privacy non superato"
  echo "Controllo privacy superato: $(basename "$1")"
}

prepara() {
  local notes="${1:?scrivi le novità della versione}" version build app
  [ -z "$(git -C "$ROOT" status --porcelain)" ] || stop "ci sono modifiche senza commit"
  mkdir -p "$WORK"; rm -rf "$PENDING"
  read -r version build < <(python3 -I - "$JSON" <<'P'
import json, os, sys
v, b = "1.0.1", 2  # ultima versione uscita prima di questa sorgente
if os.path.exists(sys.argv[1]):
    last = json.load(open(sys.argv[1]))["apps"][0]["versions"][0]
    v, b = last["version"], int(last["buildVersion"])
x = v.split("."); x[-1] = str(int(x[-1]) + 1)
print(".".join(x), b + 1)
P
)
  echo "Versione $version ($build)"
  (cd "$ROOT" && xcodegen generate --quiet)
  rm -rf "$WORK/dd/Build/Products"
  xcodebuild -project "$ROOT/Turni.xcodeproj" -scheme Turni -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$WORK/dd" \
    MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= build >"$WORK/build.log" 2>&1 || {
    grep -E 'error:' "$WORK/build.log" | sort -u | head -20
    stop "build fallita: $WORK/build.log"
  }
  mkdir -p "$PENDING/ipa/Payload" "$PENDING/web"
  app="$PENDING/ipa/Payload/Turni.app"
  ditto --norsrc --noextattr "$WORK/dd/Build/Products/Release-iphoneos/Turni.app" "$app"
  strip -S -x "$app/Turni" 2>/dev/null
  [ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Info.plist")" = "$version" ] ||
    stop "la versione dentro l'app non è $version"
  controlla "$PENDING/ipa"
  (cd "$PENDING/ipa" && zip -qryX ../Turni.ipa Payload)
  sips -Z 512 "$ROOT/Turni/Assets.xcassets/AppIcon.appiconset/icon.png" --out "$PENDING/web/icon.png" >/dev/null
  python3 -I - "$JSON" "$PENDING" "$REPO" "$version" "$build" "$notes" "$app/Info.plist" <<'P'
import datetime, hashlib, json, os, plistlib, sys
old, out, repo, version, build, notes, plist = sys.argv[1:]
info = plistlib.load(open(plist, "rb"))
ipa = os.path.join(out, "Turni.ipa")
raw = f"https://raw.githubusercontent.com/{repo}/main"
entry = {
    "version": version, "buildVersion": build,
    "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "localizedDescription": notes,
    "downloadURL": f"https://github.com/{repo}/releases/download/v{version}/Turni.ipa",
    "size": os.path.getsize(ipa), "sha256": hashlib.sha256(open(ipa, "rb").read()).hexdigest(),
    "minOSVersion": info["MinimumOSVersion"],
}
versions = json.load(open(old))["apps"][0]["versions"] if os.path.exists(old) else []
app = {
    "name": "Turni", "bundleIdentifier": info["CFBundleIdentifier"], "developerName": repo.split("/")[0],
    "subtitle": "Calendario dei turni con sveglia", "category": "utilities",
    "version": version, "versionDate": entry["date"], "versionDescription": notes,
    "downloadURL": entry["downloadURL"], "size": entry["size"],
    "localizedDescription": "Segna i turni, calcola ore e straordinari e programma la sveglia in base al turno. I dati restano sul dispositivo.",
    "iconURL": f"{raw}/icon.png", "tintColor": "5E5CE6", "screenshotURLs": [],
    "appPermissions": {"entitlements": [], "privacy": {k: v for k, v in info.items() if k.endswith("UsageDescription")}},
    "versions": [entry] + versions[:9],
}
src = {
    "name": "Turni", "identifier": f"io.github.{repo.split('/')[0]}.turni", "apiVersion": "v2",
    "subtitle": "Aggiornamenti di Turni", "description": "Sorgente di Turni per SideInstaller, SideStore e AltStore.",
    "iconURL": f"{raw}/icon.png", "website": f"https://github.com/{repo}",
    "sourceURL": f"{raw}/turni.json", "apps": [app], "news": [],
}
json.dump(src, open(os.path.join(out, "web", "turni.json"), "w"), ensure_ascii=False, indent=2)
P
  controlla "$PENDING/web"
  git -C "$ROOT" rev-parse 'HEAD^{tree}' >"$PENDING/tree"
  printf '%s' "$version" >"$PENDING/version"
  echo "Pronta, non ancora pubblicata: $PENDING"
}

pubblica() {
  local version
  [ -f "$PENDING/version" ] || stop "prima esegui: scripts/pubblica.sh prepara \"novità\""
  version="$(cat "$PENDING/version")"
  # La release deve corrispondere al codice già online e a quello compilato.
  [ "$(git -C "$ROOT" branch --show-current)" = main ] || stop "non sei sul ramo main"
  [ -z "$(git -C "$ROOT" status --porcelain)" ] || stop "ci sono modifiche senza commit"
  git -C "$ROOT" fetch -q origin main
  [ "$(git -C "$ROOT" rev-parse HEAD)" = "$(git -C "$ROOT" rev-parse origin/main)" ] || stop "il ramo main non coincide con GitHub"
  [ "$(cat "$PENDING/tree")" = "$(git -C "$ROOT" rev-parse 'HEAD^{tree}')" ] || stop "il codice è cambiato dopo la preparazione: esegui di nuovo prepara"
  controlla "$PENDING/ipa"; controlla "$PENDING/web"
  # Prima l'app, poi la sorgente: così il JSON non punta mai a un file che non c'è.
  gh release create "v$version" "$PENDING/Turni.ipa" --repo "$REPO" --title "Turni $version" \
    --notes "$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["apps"][0]["versionDescription"])' "$PENDING/web/turni.json")"
  cp "$PENDING/web/"* "$ROOT/"
  git -C "$ROOT" add turni.json icon.png
  git -C "$ROOT" commit -qm "Turni $version"
  git -C "$ROOT" push -q origin main
  rm -rf "$PENDING"
  echo "Pubblicata la $version"
}

case "${1:-}" in
  prepara) prepara "${2:-}" ;;
  pubblica) pubblica ;;
  *) stop "uso: prepara \"novità\" | pubblica" ;;
esac
