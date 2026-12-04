#!/usr/bin/env bash
# IT#Pro Print – App Store "Header and Search Results" images from your app screenshots.
#   bash tools/store-creative/make.sh [screenshots-dir] [output-dir]
# defaults: docs/app-store/screenshots/iphone  →  docs/app-store/creative
set -Eeuo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHOTS="${1:-$HERE/../../docs/app-store/screenshots/iphone}"
OUT="${2:-$HERE/../../docs/app-store/creative}"
L="$HERE/layers"
command -v ffmpeg >/dev/null || { echo "ffmpeg is needed: brew install ffmpeg" >&2; exit 1; }
for f in 01-devices.png 02-printer.png 04-scan.png; do
  [[ -f "$SHOTS/$f" ]] || { echo "Missing $SHOTS/$f – run the screenshot installer first." >&2; exit 1; }
done
mkdir -p "$OUT"
echo "Creating images in $OUT"
echo "  header-3840x1646.png"
ffmpeg -y -loglevel error -i "$L/header-3840x1646/bg.png" -i "$SHOTS/01-devices.png" -i "$L/header-3840x1646/mask-0.png" -i "$SHOTS/04-scan.png" -i "$L/header-3840x1646/mask-1.png" -i "$SHOTS/02-printer.png" -i "$L/header-3840x1646/mask-2.png" -i "$L/header-3840x1646/fg.png" -filter_complex "[1:v]scale=496:1080:flags=lanczos,format=rgba[s0];[2:v]format=gray[m0];[s0][m0]alphamerge[p0];[0:v][p0]overlay=1979:283[c0];[3:v]scale=496:1080:flags=lanczos,format=rgba[s1];[4:v]format=gray[m1];[s1][m1]alphamerge[p1];[c0][p1]overlay=3054:283[c1];[5:v]scale=577:1256:flags=lanczos,format=rgba[s2];[6:v]format=gray[m2];[s2][m2]alphamerge[p2];[c1][p2]overlay=2476:195[c2];[c2][7:v]overlay=0:0,format=rgb24[out]" -map "[out]" -frames:v 1 "$OUT/header-3840x1646.png"
echo "  search-3840x2560.png"
ffmpeg -y -loglevel error -i "$L/search-3840x2560/bg.png" -i "$SHOTS/04-scan.png" -i "$L/search-3840x2560/mask-0.png" -i "$SHOTS/02-printer.png" -i "$L/search-3840x2560/mask-1.png" -i "$L/search-3840x2560/fg.png" -filter_complex "[1:v]scale=744:1618:flags=lanczos,format=rgba[s0];[2:v]format=gray[m0];[s0][m0]alphamerge[p0];[0:v][p0]overlay=2918:471[c0];[3:v]scale=809:1760:flags=lanczos,format=rgba[s1];[4:v]format=gray[m1];[s1][m1]alphamerge[p1];[c0][p1]overlay=1986:400[c1];[c1][5:v]overlay=0:0,format=rgb24[out]" -map "[out]" -frames:v 1 "$OUT/search-3840x2560.png"
echo "  universal-5244x2950.png"
ffmpeg -y -loglevel error -i "$L/universal-5244x2950/bg.png" -i "$SHOTS/01-devices.png" -i "$L/universal-5244x2950/mask-0.png" -i "$SHOTS/04-scan.png" -i "$L/universal-5244x2950/mask-1.png" -i "$SHOTS/02-printer.png" -i "$L/universal-5244x2950/mask-2.png" -i "$L/universal-5244x2950/fg.png" -filter_complex "[1:v]scale=712:1549:flags=lanczos,format=rgba[s0];[2:v]format=gray[m0];[s0][m0]alphamerge[p0];[0:v][p0]overlay=2469:699[c0];[3:v]scale=712:1549:flags=lanczos,format=rgba[s1];[4:v]format=gray[m1];[s1][m1]alphamerge[p1];[c0][p1]overlay=4009:699[c1];[5:v]scale=828:1802:flags=lanczos,format=rgba[s2];[6:v]format=gray[m2];[s2][m2]alphamerge[p2];[c1][p2]overlay=3181:573[c2];[c2][7:v]overlay=0:0,format=rgb24[out]" -map "[out]" -frames:v 1 "$OUT/universal-5244x2950.png"
cat <<MSG

Upload in App Store Connect → version 1.0 → Header and Search Results:
  Header          → header-3840x1646.png
  Search Results  → search-3840x2560.png
  (or one image for both: universal-5244x2950.png)
MSG
open "$OUT" 2>/dev/null || true
