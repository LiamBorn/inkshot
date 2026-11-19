# Ability bar level with the health bar (WIP place, 2026-10-08)

User request: "Move the ability bars down more make it aligned with the health bar, and grenade/leaderboard".

- **`GameplayHUDScreen.Screen.Abilities`:** moved 32 px down on PC (Position Y 0.8769 → 0.9065).
  - The plates' bottom edge is now at y 1042, level with the health bar (1046) and the Grenade/Leaderboard bar (1038).
  - The "F" key cap sits just below, at 1065, still on screen.
- **`SpecialPrompt`** (the "FLAG RETURNED!" / special pill above the slots): also moved 32 px down, so it keeps its
  place just above the plates.
- **Touch:** both keep their `TouchPosition` (unchanged).
- **Old positions:** in each part's `PrevPosition` attribute. One undo step.
- **Tests:** Hud filter 189 passed, 0 failed.
- **Capture:** `playtest_row.jpg`.
