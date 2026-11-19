#!/bin/zsh
# (21:13Z queue) audit-server (holding) -> audit-lobby-ui -> audit-hud-ui -> audit-gameplay.
# Takes reference/audit_cleanup/.studio_lock for audit-hud-ui only after it has seen a NEW audit-lobby-ui hold (an owner
# file naming audit-lobby-ui whose "taken" time is after this waiter started, or with no "taken" field: one that appeared
# while this waiter ran) and that lock dir is gone, with RobloxStudio running and no playtest lock.
# The owner line starts with "audit-hud-ui" (audit-gameplay's waiter keys on that).
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
START=$(date -u +%Y-%m-%dT%H:%M:%SZ)
initial=$(cat .studio_lock/owner 2>/dev/null)
seen=0
echo "start $START; holder now: $(head -1 .studio_lock/owner 2>/dev/null)"
for i in $(seq 1 ${1:-4320}); do
  if [ $seen = 0 ] && [ -f .studio_lock/owner ]; then
    now=$(cat .studio_lock/owner 2>/dev/null)
    if print -r -- "$now" | grep -q "audit-lobby-ui" && [ "$now" != "$initial" ]; then
      taken=$(print -r -- "$now" | grep -o -E "taken [0-9-]+T[0-9:]+Z" | head -1 | cut -d' ' -f2)
      if [ -z "$taken" ] || [[ "$taken" > "$START" ]]; then
        seen=1
        echo "saw audit-lobby-ui's new hold $(date -u +%H:%M:%SZ) (taken ${taken:-?})"
      fi
    fi
  fi
  if [ $seen = 1 ] && [ ! -d .studio_lock ] && [ ! -d ../admin_dashboard/build/.playtest_lock ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      echo "audit-hud-ui (Audit fixes: HUD, menus + UI kit): re-verify 15 landed checksums, second batch (18 scripts: Menus, Kit, SettingsBinding, SettingsFinal, Settings, Backdrop, RoundEnd, MatchEndShow, DeathCam, UIController, HudCallouts, SplattedScreenV2, CombatTextScreen, GameplayScreen, MatchHud, 3 dispatchers) + MenusFixes spec + 2 pinned spec edits + filtered spec runs; taken $(date -u +%Y-%m-%dT%H:%M:%SZ); about 15 min" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ)"
      exit 0
    fi
  fi
  sleep 5
done
echo "gave up $(date -u +%H:%M:%SZ) seen=$seen"
exit 1
