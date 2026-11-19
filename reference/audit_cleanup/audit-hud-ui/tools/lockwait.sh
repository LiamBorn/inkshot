#!/bin/zsh
# Wait for audit-lobby-ui's Edit window to end, then take reference/audit_cleanup/.studio_lock for audit-hud-ui.
# Order (CONTRACT, 14:42Z): lead verify -> audit-server -> audit-lobby-ui -> audit-hud-ui -> audit-gameplay.
# Takes the lock only after an "audit-lobby-ui" owner was seen and the lock dir is gone, Studio is running and no
# playtest lock exists. The owner line starts with "audit-hud-ui" (audit-gameplay's waiter keys on that).
cd "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup" || exit 2
seen=0
for i in $(seq 1 ${1:-4320}); do
  if [ -f .studio_lock/owner ] && grep -q "^audit-lobby-ui" .studio_lock/owner 2>/dev/null; then
    if [ $seen = 0 ]; then echo "saw audit-lobby-ui $(date -u +%H:%M:%SZ)"; fi
    seen=1
  fi
  if [ $seen = 1 ] && [ ! -d .studio_lock ] && [ ! -d ../admin_dashboard/build/.playtest_lock ] && pgrep -x RobloxStudio >/dev/null; then
    if mkdir .studio_lock 2>/dev/null; then
      echo "audit-hud-ui (Audit fixes: HUD, menus + UI kit): re-verify 15 landed checksums, second batch (16 scripts: Menus, Kit, SettingsBinding, SettingsFinal, Settings, Backdrop, RoundEnd, MatchEndShow, DeathCam, UIController, HudCallouts, SplattedScreenV2, CombatTextScreen, GameplayScreen, MatchHud, 3 dispatchers) + MenusFixes spec + 2 pinned spec edits + filtered Audit/Hud Hud/ MatchEnd/ Menus/ UIKit/ runs; taken $(date -u +%Y-%m-%dT%H:%M:%SZ); about 35 min" > .studio_lock/owner
      echo "LOCKED at $(date -u +%H:%M:%SZ)"
      exit 0
    fi
  fi
  sleep 5
done
echo "gave up $(date -u +%H:%M:%SZ) seen=$seen"
exit 1
