#!/bin/zsh
# Overnight lock protocol (CONTRACT 11-13 03:46Z): try mkdir .studio_lock every 15 s while Studio runs and no playtest
# lock exists; hold <= 15 min. $1 = what this hold does (owner text), $2 = tries (default 960 = 4 h).
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
what=${1:-"Modular hold"}
for i in $(seq 1 ${2:-960}); do
  if [ ! -d .studio_lock ] && [ ! -d ../admin_dashboard/build/.playtest_lock ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      taken=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      until=$(date -u -v+15M +%H:%M:%SZ)
      echo "audit-hud-ui (Audit fixes: HUD, menus + UI kit): $what; taken $taken; until $until at the latest (overnight protocol: <= 15 min)" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ), until $until"
      exit 0
    fi
  fi
  sleep 15
done
echo "gave up $(date -u +%H:%M:%SZ)"
exit 1
