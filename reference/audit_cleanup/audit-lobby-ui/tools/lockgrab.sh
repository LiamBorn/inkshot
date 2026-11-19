#!/bin/zsh
# Overnight lock protocol (CONTRACT 03:46Z): try mkdir .studio_lock every 15 s; on success write the owner file and exit.
# usage: lockgrab.sh "<what>" [max tries]
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
for i in $(seq 1 ${2:-720}); do
  if [ ! -d ../admin_dashboard/build/.playtest_lock ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      echo "audit-lobby-ui (Audit fixes: lobby, party, shop UI): $1; taken $(date -u +%Y-%m-%dT%H:%M:%SZ); until $(date -u -v+15M +%H:%M:%SZ) at most" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ)"
      exit 0
    fi
  fi
  sleep 15
done
echo "gave up $(date -u +%H:%M:%SZ)"
exit 1
