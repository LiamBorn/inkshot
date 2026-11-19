# gs-binder → lead: hunks in scripts I don't own (2026-11-13 ~21:45Z)

## The open question (CONTRACT §6): how M7 plays before UiScreens hides the gui

**No UiScreens change.** UiScreens:Hide fires `Hidden` at once and plays the policy's Pop out (0.16 s), then disables
the gui; the controller then stops stepping the binder (`shown = false`) and calls `Reset`. The Final screens solve
this with a **HandleBack** hook: Final Inventory (`InventoryCall("HandleBack")`), Shop (`shopFinal.HandleBack`) and
Missions (`PassCall("HandleBack")`) in LobbyController's `runAction("Back")`: the screen plays its close first and
goes Back itself; Update List does the same from its own CAS. The selector does it the same way:

- **B / Backspace:** LobbyController asks `GamemodesController:HandleBack()` first (hunk 1); the binder plays M7 (E7
  while a search runs or a match was found) and calls `actions.Back()` at the plan's lobby moment (`Close.LobbyBackAt`
  0.18 s; `Close.FlyLobbyBackAt` 0.12 s with the fly-in).
- **The ✕ and a mouse click on the empty backdrop:** binder-only (M8 + M7, then `actions.Back()` the same way).
- **Match found (G5):** the controller's FoundHold asks `HandleBack()` first (hunk 2).
- After `actions.Back()` the screen is hidden while its close still has 0.14 s (0.30 s with the fly-in) to go: the
  binder steps its own tail (a RenderStepped connection only while a close runs after Hidden; `Reset` during a close
  waits for its end). UiScreens' Pop out (0.16 s) runs over parts that are already done or finishing; the binder
  rewrites every animated value each frame while `Transitions.IsRunning(gui)`, so its values are the ones drawn.
  The fly-in card lives in its own runtime ScreenGui above the Matching Bar (bar DisplayOrder + 1), so the hide never
  cuts it. Any other hide (an exclusive swap, "+" → Party, a teleport) gets no M7: UiScreens' Pop takes it away
  (Update List's rule); a hide right at Found + 1.2 s without hunk 2 still plays the fly-in in the tail (fallback).
- **E7's "the bar lands at +0.04"** (optional, hunk 3): today the bar lands 0.17 s after the selector's Hide and docks
  over any shown menu. The binder sets gui attribute `Leaving = true` at `Close.BarLandAt` (0.04 s); with hunk 3 the
  bar then lands at once, undocked, over the closing selector. Without hunk 3 it lands 0.17 s after the hide (the
  card still flies to where the bar's card rests: target from `MatchingBar.layout`).
- **UiFx.BindAll's default hover / press:** no opt-out attribute exists; `UiFx.Button(button, { HoverScale = 1,
  PressScale = 1, SelectionRing = false, Drips = false })` merges into the existing handle (ShopPage `_wire`), plus
  `SelectionImageObject` = a blank frame. The binder does this for the cards, the squares (and PartyRow's `PartyHit`
  buttons as they appear) and the ✕; UiFx keeps its sounds.

All three hunks are optional for the binder (it works without them: B / Backspace and Found then hide at once with
UiScreens' Pop, no M7), but the plan's close needs 1 + 2, and E7's bar timing needs 3.

---------------------------------------------------------------------------------------------------------------------

## Hunk 1 — `Controllers.LobbyController` (audit-owned; live 145,540 / 2152711346 at 21:15Z)

**1a, in `runAction`, the Back branch** (old must match once):

old:
```lua
		if shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then
			return true
		end
		dispatch({ Kind = "Back" })
```
new:
```lua
		if shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then
			return true
		end
		-- (2026-11-13, Gamemode Selector) B / Backspace on the selector: its close (M7, the fly-in E7 while a search runs or
		-- a match was found) plays, then it goes Back itself (true = handled); the Minimal / InkShot binders have none
		if shownScreen == Keys.UiScreens.GamemodesScreen and LobbyController.GamemodesCall("HandleBack") == true then
			return true
		end
		dispatch({ Kind = "Back" })
```

**1b, right after `function LobbyController.PassCall ... end`** (a module field like PassCall: LobbyController is at
194 / 200 top-level locals):

old:
```lua
	local okCall, result = pcall((pass :: any)[method], pass, ...)
	return if okCall then result else nil
end
```
new:
```lua
	local okCall, result = pcall((pass :: any)[method], pass, ...)
	return if okCall then result else nil
end

--[[
	(2026-11-13, Gamemode Selector build; reference/gamemode_selector/build/CONTRACT.md §6) GamemodesController's calls:
	"HandleBack" (B / Backspace on the selector: its close plays, then it goes Back itself; true = handled). nil when
	GamemodesController or the method is missing (the Minimal / InkShot binders answer false: go Back now).
]]
function LobbyController.GamemodesCall(method: string, ...: any): any
	local module = script.Parent:FindFirstChild("GamemodesController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, gm = pcall(require, module)
	if not ok or type(gm) ~= "table" or type((gm :: any)[method]) ~= "function" then
		return nil
	end
	local okCall, result = pcall((gm :: any)[method], gm, ...)
	return if okCall then result else nil
end
```
(If `okCall, result = pcall((pass ...` is not unique, anchor on the PassCall function's last lines instead.)

## Hunk 2 — `Controllers.GamemodesController` (audit-owned; live 46,469 / 2344598069 after audit-lobby-ui's perf push)

**2a, in `GamemodesController:Step`:**

old:
```lua
	if foundAt ~= nil and t >= foundAt then
		foundBackAt = nil
		note("found:back")
		GamemodesController:Back()
	end
```
new:
```lua
	if foundAt ~= nil and t >= foundAt then
		foundBackAt = nil
		note("found:back")
		-- (2026-11-13, Gamemode Selector) a binder with HandleBack plays its close first (M7 + the fly-in E7, G5) and goes
		-- Back itself; the others: Back now
		if not GamemodesController:HandleBack() then
			GamemodesController:Back()
		end
	end
```

**2b, a public method right after `function GamemodesController:Back(): boolean ... end`:**

old:
```lua
		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide()
end
```
new:
```lua
		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide()
end

-- (2026-11-13, Gamemode Selector; reference/gamemode_selector/build/CONTRACT.md §6) B / Backspace (LobbyController's
-- Back asks first, GamemodesCall) and G5's found close: a binder with HandleBack plays its close (M7, E7) and calls
-- actions.Back itself at its lobby moment (true = handled); without one (Minimal, InkShot): false = Back now.
function GamemodesController:HandleBack(): boolean
	if binder == nil or not shown or type(binder.HandleBack) ~= "function" then
		return false
	end
	return call("HandleBack") == true
end
```
(Optionally add `:HandleBack() -> boolean` to the header's "Public:" line.)

## Hunk 3 (optional, E7's bar timing) — `Controllers.MatchmakingController` (audit-owned; live 46,499 / 4242150175)

**3a, DEFAULT env `Menus`:**

old:
```lua
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) then
				return true
			end
```
new:
```lua
			-- (2026-11-13, Gamemode Selector E7) a screen playing its close under the landing bar (gui attribute Leaving =
			-- true, set by its binder) no longer counts as a menu up: the bar lands at rest, not docked
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("Leaving") ~= true then
				return true
			end
```

**3b, DEFAULT env `Under`:**

old:
```lua
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("ShowsSearch") == true then
```
new:
```lua
			-- (2026-11-13, Gamemode Selector E7) not while that screen plays its close (gui Leaving = true): the bar lands now
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("ShowsSearch") == true
				and gui:GetAttribute("Leaving") ~= true then
```
The binder clears `Leaving` when the close ends, on Reset / Prepare and on Destroy.
