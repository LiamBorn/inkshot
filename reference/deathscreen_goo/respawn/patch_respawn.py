"""Respawn wipe (2026-10-07, user request: "Do the respawn transition like the video too"): exact-text edits to
MatchHud/RespawnFlow and UIController/MatchHud. GooWipe.lua and GooWipe.spec.lua are whole new files.

Usage: python3 patch_respawn.py   (reads ../code/received/<Name>.lua, writes <Name>.before.lua and <Name>.lua here)
"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RECEIVED = os.path.join(HERE, "..", "code", "received")
EDITS = {}

EDITS["RespawnFlow"] = [
("""	Without a splatter (no Play, or no InkSplatterScreen: the kit completes at once) the swap happens as
	soon as the respawn is seen.
	Owner: Chat 40.
]]""", """	Without a splatter (no Play, or no InkSplatterScreen: the kit completes at once) the swap happens as
	soon as the respawn is seen.
	(2026-10-07) Options.CoverLead: the timer's cover lead for the transition Play makes (MatchHud's goo wipe covers
	at once, so it starts just before the respawn); default RespawnFlow.CoverLead (the splatter's).
	Owner: Chat 40.
]]"""),
("""	OnSwap: () -> (), -- under the cover: hide the death screen, cut the camera back, show the HUD at once
}""", """	OnSwap: () -> (), -- under the cover: hide the death screen, cut the camera back, show the HUD at once
	CoverLead: (() -> number)?, -- (2026-10-07) seconds before the timer's respawn the cover starts
}"""),
("""local function swap(self: RespawnFlow)""", """-- (2026-10-07) The timer cover's lead for the current transition.
local function coverLead(self: RespawnFlow): number
	local lead = self._options.CoverLead
	if lead ~= nil then
		local ok, value = pcall(lead)
		if ok and type(value) == "number" and value >= 0 then
			return value
		end
	end
	return RespawnFlow.CoverLead
end

local function swap(self: RespawnFlow)"""),
("""			and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, RespawnFlow.CoverLead, facts.LivePhase)
		then
			self._timerFor = facts.RespawnAt -- one timer cover per pending respawn""", """			and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, coverLead(self), facts.LivePhase)
		then
			self._timerFor = facts.RespawnAt -- one timer cover per pending respawn"""),
("""				and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, RespawnFlow.CoverLead, facts.LivePhase)
			then
				-- a refused RESPAWN NOW, but the timer's respawn is due now anyway: stay covered for it""", """				and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, coverLead(self), facts.LivePhase)
			then
				-- a refused RESPAWN NOW, but the timer's respawn is due now anyway: stay covered for it"""),
]

EDITS["MatchHud"] = [
("""	ink splatter covers (from RESPAWN NOW, or CoverLead before the timer's respawn), the swap happens under
	the cover (death screen hidden, camera cut back to the player, the HUD shown with no transition), then
	the splats clear over the HUD.""", """	ink splatter covers (from RESPAWN NOW, or CoverLead before the timer's respawn), the swap happens under
	the cover (death screen hidden, camera cut back to the player, the HUD shown with no transition), then
	the splats clear over the HUD. (2026-10-07, user request: the respawn transition of their reference video)
	When the InkSplatterScreen has Screen.GooWipe the cover is UI/GooWipe instead: the player's ink at once with a
	glow in the middle (GooWipe.CoverLead before the timer's respawn), then a glowing hole opens onto the spawn."""),
("""local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)
""", """local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)
local GooWipe = require(script.Parent.Parent.Parent.UI.GooWipe)
"""),
("""function MatchHud.new(options: Options): MatchHud
""", """-- (2026-10-07) The InkSplatterScreen clone when it carries the respawn's goo wipe (Screen.GooWipe), else nil.
local function respawnWipeScreen(ui: any): ScreenGui?
	if ui == nil or type(ui.Get) ~= "function" then
		return nil
	end
	local ok, gui = pcall(function(): any
		return ui:Get(SCREENS.InkSplatterScreen)
	end)
	if ok and typeof(gui) == "Instance" and gui:IsA("ScreenGui") and GooWipe.Supports(gui) then
		return gui
	end
	return nil
end

function MatchHud.new(options: Options): MatchHud
"""),
("""			if self._sourceKind ~= "Live" or ui == nil or type(ui.PlaySplatter) ~= "function" then
				return nil -- previews and specs: no transition
			end
			return ui:PlaySplatter(playOptions)
		end,""", """			if self._sourceKind ~= "Live" or ui == nil or type(ui.PlaySplatter) ~= "function" then
				return nil -- previews and specs: no transition
			end
			-- (2026-10-07) the goo wipe of the user's reference video (the splatter on a screen without one)
			local wipeScreen = respawnWipeScreen(ui)
			if wipeScreen ~= nil then
				return GooWipe.Play({ Color = playOptions.Color, Hold = playOptions.Hold, Screen = wipeScreen }) :: any
			end
			return ui:PlaySplatter(playOptions)
		end,
		CoverLead = function(): number
			return if respawnWipeScreen(options.UiScreens) ~= nil then GooWipe.CoverLead else RespawnFlow.CoverLead
		end,"""),
]


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:90]!r}")
        text = text.replace(old, new)
    return text


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    for name in EDITS:
        src = os.path.join(RECEIVED, name + ".lua")
        shutil.copy(src, os.path.join(HERE, name + ".before.lua"))
        text = open(src).read()
        out = apply(name, text)
        open(os.path.join(HERE, name + ".lua"), "w").write(out)
        print(f"{name}: {checksum(text.encode())} -> {checksum(out.encode())} ({len(out.encode())} bytes)")
