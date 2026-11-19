--!strict
--[[
	MatchHud.Screens.MapVotingScreen — picks the map-vote binder for the screen it is handed (Map Voting build, mv-screen,
	2026-10-22; reference/map_voting/build/CONTRACT.md "The screen", record build/mv-screen/CHANGES.md; the roblox-ui-go-live
	dispatcher):
	  * (2026-11-17) the Pick A Map vote (Version "PickAMap" + Screen.Board.Cards.Card1.Rest.Clip.Picture: the Figma NewInkShot
	    2246:3225 template, Drafts.MapVotingScreen_V3 until the swap) -> MapVotingScreenPickAMap ("V3", a fork of V2 with the
	    same API; reference/pick_a_map_plan/build/CHANGES.md), LIVE from 2026-11-17
	  * the InkShot vote (its ScreenGui's Version attribute is "InkShotVote" and it has the card picture,
	    Screen.Board.Cards.Card1.Clip.Picture as built, or Card1.Picture as CONTRACT.md words it: Drafts.MapVotingScreen_V2
	    until the lead swaps it in as StarterGui.UI.MapVotingScreen) -> MapVotingScreenV2 (live 10-22 .. 11-17; parked as
	    Drafts.MapVotingScreen_V2 = the Pick A Map rollback)
	  * anything else (today's Figma Group 333 screen, parked as StarterGui.UI.Drafts.MapVotingScreen_Group333 at the swap)
	    -> MapVotingScreenV1, the rollback (the 10-04 binder, source unchanged)
	Rollback = put the Group 333 template back as StarterGui.UI.MapVotingScreen (rollback.lua); no code change. Both binders
	share the API MatchHud uses: .new(gui, store, onVote, onClose) -> binder with GetDefaultSelection, Step({ Now, ServerNow }),
	Reset, Inspect, Click, Destroy; V2 adds OnVoteAnswer(data), Close() and Inspect().Design = "V2", and its onVote passes an
	option Id ("<MapId>:<ModeId>"; V1 passes a MapId). V1's statics (blockedRects, …) stay reachable through this module.
]]

local Dispatcher = {}

Dispatcher.Mark = "Version"
Dispatcher.MarkValue = "InkShotVote"
Dispatcher.DetectPaths = table.freeze({ "Screen.Board.Cards.Card1.Clip.Picture", "Screen.Board.Cards.Card1.Picture" })
Dispatcher.Binders = table.freeze({ V1 = "MapVotingScreenV1", V2 = "MapVotingScreenV2", V3 = "MapVotingScreenPickAMap" })
-- (2026-11-17) the Pick A Map template's marks
Dispatcher.PickAMapValue = "PickAMap"
Dispatcher.PickAMapPaths = table.freeze({ "Screen.Board.Cards.Card1.Rest.Clip.Picture" })

export type FrameInfo = { Now: number, ServerNow: number }
export type MapVotingScreen = any -- MapVotingScreenV1.MapVotingScreen | MapVotingScreenV2.MapVotingScreenV2

local function has(root: Instance, path: string): boolean
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return false
		end
		current = current:FindFirstChild(part)
	end
	return current ~= nil
end

-- "V3" for Pick A Map, "V2" for the InkShot vote, "V1" for anything else.
function Dispatcher.designOf(gui: Instance?): string
	if gui ~= nil and gui:GetAttribute(Dispatcher.Mark) == Dispatcher.PickAMapValue then
		for _, path in Dispatcher.PickAMapPaths do
			if has(gui, path) then
				return "V3"
			end
		end
		return "V1"
	end
	if gui == nil or gui:GetAttribute(Dispatcher.Mark) ~= Dispatcher.MarkValue then
		return "V1"
	end
	for _, path in Dispatcher.DetectPaths do
		if has(gui, path) then
			return "V2"
		end
	end
	return "V1"
end

function Dispatcher.moduleFor(gui: Instance?): ModuleScript
	local name = Dispatcher.Binders[Dispatcher.designOf(gui)]
	local module = script.Parent:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "MapVotingScreen: the binder " .. name .. " is missing")
	return module
end

-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once (a template edit that drops the vote's marks)
local warnedFallback = false
function Dispatcher.new(gui: ScreenGui, ...: any): any
	if not warnedFallback and Dispatcher.designOf(gui) == "V1" then
		warnedFallback = true
		warn("[MapVotingScreen] the screen is neither Pick A Map nor the InkShot vote (Version \"PickAMap\" / \"InkShotVote\" + a card's Picture): the V1 binder draws it")
	end
	local Binder = require(Dispatcher.moduleFor(gui)) :: any
	return Binder.new(gui, ...)
end

-- V1's statics (blockedRects, …) as before.
local v1Module = script.Parent:FindFirstChild(Dispatcher.Binders.V1)
local ok, v1 = pcall(function(): any
	return if v1Module ~= nil and v1Module:IsA("ModuleScript") then require(v1Module) else nil
end)

return table.freeze(setmetatable(Dispatcher, { __index = if ok and type(v1) == "table" then v1 else nil }))
