#!/usr/bin/env bash
# IT#Pro Print – App Store screenshots and app preview videos from the iOS Simulator.
#
#   bash tools/capture-store-media.sh [--no-video] [--only iphone|ipad] [output-dir]
#   (default output: ~/Desktop/ITProPrint-AppStore)
#
# Builds the Debug app, creates fresh simulators (newest iPhone Pro Max = 6.9", newest iPad Pro 13"),
# sets a clean status bar (9:41, full battery), starts the app in demo mode (sample printers, scanner and
# documents – see PrinterApp/Support/DemoMode.swift) and saves:
#   iPhone-6.9/01-devices.png … 05-documents.png      1320 × 2868 (or another size App Store Connect accepts)
#   iPad-13/01-devices.png …                          2064 × 2752
#   preview-iPhone-6.9.mp4  886 × 1920, 30 fps, ~22 s, silent stereo track (App Store app preview)
#   preview-iPad-13.mp4     1200 × 1600
# The simulators are deleted at the end. The videos need ffmpeg (installed with Homebrew if missing).
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$HOME/Desktop/ITProPrint-AppStore"; VIDEO=1; ONLY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-video) VIDEO=0 ;;
    --only) ONLY="${2:-}"; shift ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) OUT="$1" ;;
  esac
  shift
done
BUNDLE="com.itsharppro.printer"
SCENES=(devices printer print scan documents)
DERIVED="$ROOT/build/StoreMedia"
APP="$DERIVED/Build/Products/Debug-iphonesimulator/ITProPrint.app"
LOG="$ROOT/build/store-media.log"
CREATED=()
SIM_UDID=""
SIM_JSON=""
SIM_PICK=""

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m%s\033[0m\n' "$*" >&2; }
fail() { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }
cleanup() {
  rm -f "${SIM_JSON:-}" "${SIM_PICK:-}"
  for udid in "${CREATED[@]:-}"; do
    [[ -n "$udid" ]] || continue
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    xcrun simctl delete "$udid" >/dev/null 2>&1 || true
  done
}
trap cleanup EXIT

[[ "$(uname)" == "Darwin" ]] || fail "Run this on a Mac with Xcode."

step "Xcode"
if ! xcodebuild -version >/dev/null 2>&1; then
  for app in /Applications/Xcode*.app; do
    [[ -d "$app" ]] || continue
    if DEVELOPER_DIR="$app/Contents/Developer" xcodebuild -version >/dev/null 2>&1; then
      export DEVELOPER_DIR="$app/Contents/Developer"; break
    fi
  done
fi
xcodebuild -version >/dev/null 2>&1 || fail "No working Xcode. Run: sudo xcode-select -s /Applications/Xcode-<version>.app"
xcodebuild -version | head -1

# Simulator models are chosen from what the installed iOS runtimes support (simctl JSON), so the
# model always matches a runtime – no "Incompatible device". Xcode 27 can install runtimes that only
# support some models (e.g. iOS-27-2-iPhone19-4), so all runtimes are searched, newest first.
SIM_JSON="$(mktemp -t simctl)"
SIM_PICK="$(mktemp -t simpick)"
xcrun simctl list -j runtimes available > "$SIM_JSON"
cat > "$SIM_PICK" <<'PY'
import json, re, sys
data = json.load(open(sys.argv[1]))
mode = sys.argv[2]
ios = [r for r in data.get("runtimes", []) if r.get("platform", r.get("name", "")).startswith("iOS")
       and r.get("isAvailable", True) and r.get("supportedDeviceTypes")]
def version(r):
    return tuple(int(x) for x in re.findall(r"[0-9]+", r.get("version", "0")))
ios.sort(key=version, reverse=True)
if mode == "list":
    for r in ios:
        print("  %s (%s)" % (r.get("name", ""), r["identifier"]))
        for t in r["supportedDeviceTypes"]:
            print("      %s" % t.get("name", t["identifier"]))
    sys.exit()
# mode "pick": first regex (in priority order) that matches a model; newest runtime, highest model number.
# Prints: runtime-id <TAB> devicetype-id <TAB> model name <TAB> runtime name
def model_key(t):
    return [int(n) for n in re.findall(r"[0-9]+", t.get("name", ""))]
for regex in sys.argv[3:]:
    pattern = re.compile(regex)
    for r in ios:
        found = sorted((t for t in r["supportedDeviceTypes"] if pattern.search(t.get("name", ""))), key=model_key)
        if found:
            t = found[-1]
            print("\t".join([r["identifier"], t["identifier"], t.get("name", ""), r.get("name", "")]))
            sys.exit()
PY
if [[ -z "$(/usr/bin/python3 "$SIM_PICK" "$SIM_JSON" list)" ]]; then
  fail "No iOS Simulator runtime. Run: xcodebuild -downloadPlatform iOS   (or Xcode → Settings → Components)"
fi

if [[ "$VIDEO" == 1 ]] && ! command -v ffmpeg >/dev/null; then
  if command -v brew >/dev/null; then
    step "ffmpeg (for the preview videos)"
    brew install ffmpeg || { warn "ffmpeg could not be installed – only the raw .mov recordings will be saved."; }
  else
    warn "ffmpeg is missing and Homebrew is not installed – only the raw .mov recordings will be saved."
  fi
fi

step "Build the app for the Simulator (Debug, log: $LOG)"
mkdir -p "$ROOT/build"
cd "$ROOT"
if command -v xcodegen >/dev/null && [[ -f project.yml ]]; then xcodegen generate --spec project.yml --quiet; fi
if ! xcodebuild -project PrinterApp.xcodeproj -scheme PrinterApp -configuration Debug \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DERIVED" \
     CODE_SIGNING_ALLOWED=NO build > "$LOG" 2>&1; then
  grep -E "error:" "$LOG" | sort -u | head -30 >&2 || true
  fail "Build failed – send $LOG (or the error lines above)."
fi
[[ -d "$APP" ]] || fail "Built app not found at $APP"
echo "BUILD SUCCEEDED"

size_of() {
  sips -g pixelWidth -g pixelHeight "$1" 2>/dev/null | awk '/pixelWidth/{w=$2} /pixelHeight/{h=$2} END{print w "x" h}'
}

# Makes sure the screenshot has a size App Store Connect accepts for the class; rescales if only slightly off.
check_size() {
  local file="$1" accepted="$2" target="$3" size w h tw th
  size="$(size_of "$file")"
  if [[ " $accepted " == *" $size "* ]]; then return; fi
  w="${size%x*}"; h="${size#*x}"; tw="${target%x*}"; th="${target#*x}"
  if awk -v w="$w" -v h="$h" -v tw="$tw" -v th="$th" 'BEGIN{d=(w/h)-(tw/th); if(d<0)d=-d; exit !(d<0.01)}'; then
    sips -z "$th" "$tw" "$file" >/dev/null
    echo "    resized $size → $target"
  else
    warn "    $file is $size – App Store Connect may not accept it (expected one of: $accepted)."
  fi
}

# Creates and boots a simulator; its UDID is left in SIM_UDID (no subshell, so cleanup knows it).
prepare_simulator() {
  local name="$1" type="$2" runtime="$3" udid
  udid="$(xcrun simctl create "$name" "$type" "$runtime")"
  CREATED+=("$udid")
  SIM_UDID="$udid"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance light >/dev/null 2>&1 || true
  xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 >/dev/null 2>&1 || true
  xcrun simctl install "$udid" "$APP"
  sleep 4   # let SpringBoard settle after the first boot
}

capture_device() {
  local label="$1" pick="$2" folder="$3" accepted="$4" target="$5" video_size="$6"
  local udid dir raw runtime type model runtime_name
  IFS=$'\t' read -r runtime type model runtime_name <<< "$pick"
  step "$label – $model ($runtime_name)"
  prepare_simulator "ITPro Store $label" "$type" "$runtime"
  udid="$SIM_UDID"
  dir="$OUT/$folder"
  mkdir -p "$dir"

  local i=1 scene file
  for scene in "${SCENES[@]}"; do
    xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" -DemoScene "$scene" >/dev/null
    sleep 5
    file="$dir/0${i}-${scene}.png"
    xcrun simctl io "$udid" screenshot --type=png "$file" >/dev/null 2>&1
    echo "  $(basename "$file")  $(size_of "$file")"
    check_size "$file" "$accepted" "$target"
    i=$((i + 1))
  done

  if [[ "$VIDEO" == 1 ]]; then
    raw="$OUT/raw-$folder.mov"
    xcrun simctl terminate "$udid" "$BUNDLE" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE" -DemoScene tour >/dev/null
    sleep 1
    # Job control on: otherwise a background job ignores SIGINT and the recording never finishes.
    set -m
    xcrun simctl io "$udid" recordVideo --codec=h264 --force "$raw" >/dev/null 2>&1 &
    local recorder=$!
    set +m
    sleep 22.5
    kill -INT "$recorder" 2>/dev/null || true
    wait "$recorder" 2>/dev/null || true
    if [[ ! -s "$raw" ]]; then
      warn "  recording failed – no video for $label"
    elif command -v ffmpeg >/dev/null; then
      local W="${video_size%x*}" H="${video_size#*x}" mp4="$OUT/preview-$folder.mp4"
      ffmpeg -y -loglevel error -i "$raw" -f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=44100" \
        -vf "scale=${W}:${H}:force_original_aspect_ratio=decrease:flags=lanczos,pad=${W}:${H}:(ow-iw)/2:(oh-ih)/2:color=white,fps=30,format=yuv420p" \
        -map 0:v:0 -map 1:a:0 -c:v libx264 -profile:v high -level 4.0 -preset slow -crf 17 -maxrate 12M -bufsize 24M \
        -c:a aac -b:a 256k -ac 2 -shortest -t 29.5 -movflags +faststart "$mp4"
      rm -f "$raw"
      local seconds
      seconds="$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$mp4" 2>/dev/null | cut -d. -f1)"
      echo "  $(basename "$mp4")  ${W}×${H}, ${seconds:-?} s"
      [[ -z "$seconds" || "$seconds" -ge 15 ]] || warn "  the video is shorter than 15 s – App Store Connect needs 15–30 s."
    else
      echo "  $(basename "$raw")  (raw recording – convert to ${video_size} with ffmpeg before uploading)"
    fi
  fi

  xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
}

rm -rf "$OUT"
mkdir -p "$OUT"

MISSING=0
if [[ -z "$ONLY" || "$ONLY" == "iphone" ]]; then
  # 6.9" Pro Max first; otherwise the newest large iPhone – its screenshots are scaled to 1320 × 2868
  # when the screen shape matches (all current Pro / Pro Max / Air models do).
  PICK="$(/usr/bin/python3 "$SIM_PICK" "$SIM_JSON" pick '^iPhone [0-9]+ Pro Max$' 'iPhone.*(Pro Max|Plus|Air)' '^iPhone [0-9]+ Pro$' '^iPhone [0-9]+' '^iPhone')"
  if [[ -n "$PICK" ]]; then
    capture_device "iPhone" "$PICK" "iPhone-6.9" "1320x2868 1290x2796 1260x2736" "1320x2868" "886x1920"
  else
    warn "No iPhone simulator model in the installed runtimes."; MISSING=1
  fi
fi

if [[ -z "$ONLY" || "$ONLY" == "ipad" ]]; then
  PICK="$(/usr/bin/python3 "$SIM_PICK" "$SIM_JSON" pick '^iPad Pro 13-inch' '^iPad Pro [(]12[.]9-inch[)]' '^iPad Air 13-inch')"
  if [[ -n "$PICK" ]]; then
    capture_device "iPad" "$PICK" "iPad-13" "2064x2752 2048x2732" "2064x2752" "1200x1600"
  else
    warn "No iPad Pro 13-inch simulator model in the installed runtimes – iPad screenshots skipped."; MISSING=1
  fi
fi

if [[ "$MISSING" == 1 ]]; then
  echo "Installed iOS runtimes and their simulator models:"
  /usr/bin/python3 "$SIM_PICK" "$SIM_JSON" list
  cat <<'MSG'
To get all iPhone and iPad simulators, install the full iOS platform once (a few GB):
    xcodebuild -downloadPlatform iOS
or Xcode → Settings → Components → iOS 27.2 → Get. Then run this script again.
MSG
fi

step "Done – $OUT"
find "$OUT" -type f \( -name '*.png' -o -name '*.mp4' -o -name '*.mov' \) | sort | sed "s|$OUT/|  |"
cat <<MSG

Upload in App Store Connect → your app → iOS App → version 1.0 → App Previews and Screenshots:
  iPhone 6.9" display  → the PNGs from iPhone-6.9 (drag them in, order 01…05) and preview-iPhone-6.9.mp4
  iPad 13" display     → the PNGs from iPad-13 and preview-iPad-13.mp4
After uploading a video, choose its poster frame (e.g. the printer with ink levels).
MSG
open "$OUT" 2>/dev/null || true
