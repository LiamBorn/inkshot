#!/bin/zsh
# Like lockgrab.sh, for Edit-only windows while the lead holds .playtest_lock for the final playtest: the lead's
# .playtest_lock owner note (05:55Z) says Edit-mode work under .studio_lock continues meanwhile. Never starts Play.
# usage: lockgrab_edit.sh "<what>" [max tries]
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
for i in $(seq 1 ${2:-80}); do
  if pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      echo "audit-lobby-ui (Audit fixes: lobby, party, shop UI): $1; Edit only (the lead's .playtest_lock note: Edit work under .studio_lock continues); taken $(date -u +%Y-%m-%dT%H:%M:%SZ); until $(date -u -v+15M +%H:%M:%SZ) at most" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ)"
      exit 0
    fi
  fi
  sleep 15
done
echo "gave up $(date -u +%H:%M:%SZ)"
exit 1
