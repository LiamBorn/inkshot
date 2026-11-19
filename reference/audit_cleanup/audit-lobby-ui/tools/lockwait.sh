#!/bin/zsh
# Wait for audit-server's Edit window to end, then take reference/audit_cleanup/.studio_lock for audit-lobby-ui.
# Order (CONTRACT, 14:42Z): lead verify -> audit-server -> audit-lobby-ui. Takes the lock only after an "audit-server"
# owner was seen and the lock dir is gone, Studio is running and no playtest lock exists.
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
seen=0
for i in $(seq 1 ${1:-720}); do
  if [ -f .studio_lock/owner ] && grep -q -E "^(owner: )?${2:-audit-server}" .studio_lock/owner 2>/dev/null; then seen=1; fi
  if [ $seen = 1 ] && [ ! -d .studio_lock ] && [ ! -d ../admin_dashboard/build/.playtest_lock ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      echo "audit-lobby-ui (Audit fixes: lobby, party, shop UI): ${3:-Edit window}; taken $(date -u +%Y-%m-%dT%H:%M:%SZ); about 15 min" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ)"
      exit 0
    fi
  fi
  sleep 5
done
echo "gave up $(date -u +%H:%M:%SZ) seen=$seen"
exit 1
