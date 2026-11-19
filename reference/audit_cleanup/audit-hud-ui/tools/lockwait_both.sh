#!/bin/zsh
# Take BOTH .studio_lock and the playtest lock (ROUND4/6 rule for a short check playtest), only when neither is held and
# Studio runs; on a race for the playtest lock, give the studio lock back at once. $1 = owner text, $2 = tries (15 s).
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
what=${1:-"check playtest"}
PT=../admin_dashboard/build/.playtest_lock
for i in $(seq 1 ${2:-240}); do
  if [ ! -d .studio_lock ] && [ ! -d $PT ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      if mkdir $PT 2>/dev/null; then
        taken=$(date -u +%Y-%m-%dT%H:%M:%SZ); until=$(date -u -v+15M +%H:%M:%SZ)
        printf "audit-hud-ui (Audit fixes: HUD, menus + UI kit)\nwhat: %s\nfrom: %s\nuntil: %s (at most 15 min)\n" "$what" "$taken" "$until" > .studio_lock/owner
        cp .studio_lock/owner $PT/owner
        echo "LOCKED BOTH at $(date -u +%H:%M:%SZ), until $until"
        exit 0
      fi
      rm -r .studio_lock
    fi
  fi
  sleep 15
done
echo "gave up $(date -u +%H:%M:%SZ)"; exit 1
