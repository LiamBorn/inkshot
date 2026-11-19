#!/bin/zsh
# Round 6: take reference/audit_cleanup/.studio_lock (FCFS, 15 s between tries), Edit-only window.
# usage: lockgrab_r6.sh "<what>" [max tries]
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
for i in $(seq 1 ${2:-120}); do
  if pgrep -x RobloxStudio >/dev/null; then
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
