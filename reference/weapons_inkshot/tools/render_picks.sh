#!/bin/zsh
# Stills for the ★ picks gallery (PLAN §11 on the page): frames of the demos at the moments that show each pick, plus
# still scenes with an alternative switched on (window.__lo.opt). Cropped into preview/figs/picks/ by make_picks.py.
#   tools/render_picks.sh <outdir>
set -e
cd "$(dirname "$0")/.."
O="${1:?outdir}"; mkdir -p "$O"
fr() { NOCAP=1 node tools/record.mjs frames "$1" "$2" "$O/frames" | tail -1; sleep 1; }
ev() { node tools/record.mjs eval "$1" "$2" "$3; __lo.run($2 + 0.8); document.querySelector('.cursor').style.display = 'none'" "$O/$4.jpg" | tail -1; sleep 1; }
fr walkthrough 1.95,64.0,95.15
fr browse 10.6
fr buttons 4.12,26.9,40.3
fr preview 1.95,4.0
fr passives 8.3,20.6
fr skins 2.4,3.6,5.3,8.6,14.4
fr edge 8.5
fr buy 10.6
fr gamepad 10.2
fr open 3.25
fr scaling 20.2
ev picksOwned 1.0 "0" owned_rest
ev picksOwned 1.0 "__lo.opt({ labels: 'small' })" owned_labels_small
ev picksOwned 1.0 "__lo.opt({ preview: 'purple' })" owned_preview_purple
ev picksOwned 1.0 "document.getElementById('stage').classList.add('phone')" owned_phone_text
ev picksOwned 1.0 "__lo.pointer(556, 400)" owned_lean
ev picksLocked 1.0 "0" locked_rest
ev picksLocked 1.0 "__lo.opt({ gems: 'price' })" locked_gems_price
ev picksLocked 1.0 "__lo.opt({ gems: 'hide' })" locked_gems_hide
ev picksLocked 1.0 "__lo.opt({ preview: 'purple' })" locked_preview_purple
ls "$O" "$O/frames" | wc -l
echo PICKS_DONE
