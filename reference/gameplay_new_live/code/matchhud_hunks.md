# MatchHud edits (2026-10-14, GameplayNew) — applied with multi_edit after a fresh script_read

All hunks are additive; with the old template (no Layout = "GameplayNew") nothing new binds (screens.GameplayNew = nil).

H1 (requires) after `local GameplayScreen = require(script.Screens.GameplayScreen)`:
```lua
local GameplayNew = require(script.Screens.GameplayNew) -- (2026-10-14, GameplayNew: reference/gameplay_new_live/CHANGES.md)
```

H2 (Screens type) after `Leaderboard: any?, -- (2026-10-10) Screens/LeaderboardScreen: the Tab leaderboard`:
```lua
	GameplayNew: any?, -- (2026-10-14) Screens/GameplayNew: the Figma GameplayNew parts (Layout = "GameplayNew" templates)
```

H3 (actions + cooldowns) before `function MatchHud._bindScreens(self: MatchHud)`.

H4 (bind) after `screens.Gameplay = GameplayScreen.new(gameplayOptions)`.

H5 (step) after the Gameplay step block (`gameplay:SetToast(...)` / `end)` / `end`).

H6 (reset) SetSource: after the Gameplay reset.

H7 (inspect) after `Gameplay = if screens.Gameplay ~= nil then screens.Gameplay:Inspect() else nil,`.

H8 (destroy) `{ screens.Gameplay, screens.Results,` -> `{ screens.Gameplay, screens.GameplayNew, screens.Results,`.

H9 (board toggle) in `boardHeld`, after the preview return.
