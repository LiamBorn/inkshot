--!strict
--[[
	MatchHud.Screens.Top5PlayersScreen — picks the part-3 binder for the screen it is handed (Top 3 build, t3-screen,
	2026-10-21; reference/top3_show/build/screen/CHANGES.md, roblox-ui-go-live's dispatcher):
	  * the Figma "Top3" design (its ScreenGui's Version attribute is "Top3", Drafts.Top5PlayersScreen_Top3 until the
	    lead swaps it in as StarterGui.UI.Top5PlayersScreen) -> Top3Screen
	  * the previous design (the 10-09 top-5 line-up, parked as StarterGui.UI.Drafts.Top5PlayersScreen_Top5 at the
	    swap) -> Top5PlayersScreenV1, the rollback
	Rollback = put the previous template back as StarterGui.UI.Top5PlayersScreen (rollback.lua); no code changes. Both
	binders share the API MatchHud / RoundEnd use: .new(gui, onLobby?) -> binder with Prepare, GetCardPoints, Render,
	GetButtons, Reset, Inspect (Design "Top3" for the new one) and Destroy. V1's pure helpers (popAt, landAt, levelAt,
	rollTitles, …) stay reachable through this module, as before.
]]

local Dispatcher = {}

Dispatcher.Mark = "Version"
Dispatcher.MarkValue = "Top3"
Dispatcher.Binders = table.freeze({ V1 = "Top5PlayersScreenV1", V2 = "Top3Screen" })

-- "V2" for the Top3 design, "V1" for anything else (V1 names what it misses).
function Dispatcher.designOf(gui: Instance?): string
	return if gui ~= nil and gui:GetAttribute(Dispatcher.Mark) == Dispatcher.MarkValue then "V2" else "V1"
end

function Dispatcher.moduleFor(gui: Instance?): ModuleScript
	local name = Dispatcher.Binders[Dispatcher.designOf(gui)]
	local module = script.Parent:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "Top5PlayersScreen: the binder " .. name .. " is missing")
	return module
end

-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once (a template edit that drops the Top3 mark)
local warnedFallback = false
function Dispatcher.new(gui: ScreenGui, ...: any): any
	if not warnedFallback and Dispatcher.designOf(gui) == "V1" then
		warnedFallback = true
		warn("[Top5PlayersScreen] the screen is not the Top3 design (Version = \"Top3\"): the V1 binder draws it")
	end
	local Binder = require(Dispatcher.moduleFor(gui)) :: any
	return Binder.new(gui, ...)
end

-- V1's statics (Beats, popAt, landAt, levelAt, rollLength, countAt, xpText, rollTitles, awardAt) as before.
local v1Module = script.Parent:FindFirstChild(Dispatcher.Binders.V1)
local ok, v1 = pcall(function(): any
	return if v1Module ~= nil and v1Module:IsA("ModuleScript") then require(v1Module) else nil
end)

return table.freeze(setmetatable(Dispatcher, { __index = if ok and type(v1) == "table" then v1 else nil }))
