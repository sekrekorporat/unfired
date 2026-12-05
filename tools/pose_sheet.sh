#!/bin/bash
# UNFIRED: the speaker portraits side by side on a dark ground, names under them (spec 3 A2.4).
# usage: tools/pose_sheet.sh <out.jpg> [portrait_dir=art/portraits] [speakers...]
# default speakers: the 7 who talk (ananke boreas hephaestus demeter nyx charon hades). Each portrait is scaled to
# 360 px high on a #141010 tile; a missing file becomes a labelled gap, so the sheet always has the same layout.
# Context sheets (talk / boon offer / upgrade): pass the file stems, e.g. ananke ananke_offer ananke_upgrade ...
set -euo pipefail
OUT="${1:?usage: pose_sheet.sh <out.jpg> [portrait_dir] [speakers...]}"
DIR="${2:-$(cd "$(dirname "$0")/.." && pwd)/art/portraits}"
shift; [ $# -gt 0 ] && shift
SPK=("$@"); [ ${#SPK[@]} -gt 0 ] || SPK=(ananke boreas hephaestus demeter nyx charon hades)
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
i=0
for s in "${SPK[@]}"; do
  f="$DIR/$s.png"; t="$TMP/$(printf %02d $i).png"
  if [ -f "$f" ]; then
    convert "$f" -resize x360 -background '#141010' -gravity center -extent 240x360 \
      -gravity south -background '#141010' -splice 0x34 -fill '#e8dcc8' -pointsize 22 -annotate +0+4 "$s" "$t"
  else
    convert -size 240x394 xc:'#141010' -fill '#a05a4a' -gravity center -pointsize 20 -annotate +0+0 "$s
(missing)" "$t"
  fi
  i=$((i+1))
done
mkdir -p "$(dirname "$OUT")"
convert "$TMP"/*.png +append -bordercolor '#141010' -border 12 -quality 90 "$OUT"
echo "pose sheet: ${#SPK[@]} portraits -> $OUT"
