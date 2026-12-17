#!/bin/zsh
# Usage: cook/shoot.sh r01  -> screenshots of every shot into cook/stills/r01/
cd "$(dirname "$0")/.."
R=${1:?round}
mkdir -p cook/stills/$R
for S in S01 S02 S03 S04 S05 S06 S07; do
  timeout 20 open -W -n YourTime.app --args --shot $S --out "$PWD/cook/stills/$R/$S.png"
done
ls cook/stills/$R
