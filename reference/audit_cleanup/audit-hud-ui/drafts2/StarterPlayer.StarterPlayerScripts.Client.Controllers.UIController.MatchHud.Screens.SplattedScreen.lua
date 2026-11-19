--!strict
--[[
	MatchHud.Screens.SplattedScreen — picks the death screen's binder for the screen it is handed (2026-10-17,
	reference/deathscreen_inkshot/build/CHANGES.md):
	  * the InkShot design (gui attribute Layout = "InkShot", a SplatCard holding a SpawnButton) -> SplattedScreenV2, LIVE
	  * any other template -> SplattedScreenV1, the binder that was live until 2026-10-17, its source unchanged: today's
	    card (parked as StarterGui.UI.Drafts.SplattedScreen_Deathscreen) and Group 310 (Drafts.SplattedScreen_Group310)
	Rollback = put the previous template back as StarterGui.UI.SplattedScreen (build/rollback.lua); no code change.
	MatchHud calls new(host, source) once the screen is bound; every pure function (floodScale, gooScale, cardMotion,
	splatHit, splatFrame, dripCycle, readyTime, respawnNowState, headlineFor …) is V1's, reached through this module.
]]

local V1 = require(script.Parent.SplattedScreenV1)
local V2 = require(script.Parent.SplattedScreenV2)

export type Host = V2.Host
export type DeathInfo = V2.DeathInfo
export type KillerHealth = V2.KillerHealth
export type FrameInfo = V1.FrameInfo
export type DeathScreen = V1.DeathScreen
export type RespawnNowState = V1.RespawnNowState
export type RespawnNowRules = V1.RespawnNowRules
export type Motion = V1.Motion
export type Inspection = V1.Inspection
export type EntrancePart = V1.EntrancePart

local Dispatcher = setmetatable({}, { __index = V1 }) :: any

Dispatcher.V1 = V1
Dispatcher.V2 = V2

-- "V2" for the InkShot design, "V1" for anything else.
function Dispatcher.designOf(gui: ScreenGui?): string
	return if V2.supports(gui) then "V2" else "V1"
end

-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once: a template edit that drops the InkShot design's
-- marks otherwise gives a half-empty death screen without a word
local warnedFallback = false
function Dispatcher.new(host: Host, source: () -> ScreenGui?): DeathScreen
	if V2.supports(source()) then
		return (V2.new(host, source) :: any) :: DeathScreen
	end
	if not warnedFallback then
		warnedFallback = true
		warn("[SplattedScreen] " .. (if source() == nil then "no screen bound yet" else "the screen is not the InkShot design (SplattedScreenV2.supports)") .. ": the V1 binder draws it")
	end
	return V1.new(host :: any, source)
end

return Dispatcher
