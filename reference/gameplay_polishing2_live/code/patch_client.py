"""Gameplay Polishing (538:2173) live: exact-text edits to the client (UIController.MatchHud, MatchHud.Store).
CombatTextScreen and AbilityBar are whole files (CombatTextScreen.lua / AbilityBar.lua).

Usage: python3 patch_client.py <dir with <Name>.before.lua> <out dir>
"""
import os
import sys

EDITS = {}

EDITS["Store"] = [
("""	SpecialCharge: number,
	SpecialReady: boolean,
	SpecialId: string,
	WeaponId: string,""", """	SpecialCharge: number,
	SpecialReady: boolean,
	SpecialLockedUntil: number, -- (2026-10-07) ServerTime the special stays locked until (0: never locked)
	SpecialId: string,
	WeaponId: string,"""),
("""		SpecialCharge = 0,
		SpecialReady = false,
		SpecialId = "",""", """		SpecialCharge = 0,
		SpecialReady = false,
		SpecialLockedUntil = 0,
		SpecialId = "","""),
("""	elseif name == ATTR.SpecialReady then
		return set("SpecialReady", value == true)""", """	elseif name == ATTR.SpecialReady then
		return set("SpecialReady", value == true)
	elseif name == ATTR.SpecialLockedUntil then
		return set("SpecialLockedUntil", num(value) or 0)"""),
]

EDITS["MatchHud"] = [
("""local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
""", """local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
"""),
("""local AmmoModel = require(script.Models.AmmoModel)
""", """local AbilityBar = require(script.Screens.AbilityBar)
local AmmoModel = require(script.Models.AmmoModel)
"""),
("""	EnemyBars: EnemyBars.EnemyBars?, -- (2026-10-06)
""", """	EnemyBars: EnemyBars.EnemyBars?, -- (2026-10-06)
	Abilities: AbilityBar.AbilityBar?, -- (2026-10-07, Gameplay Polishing 538:2173) the ability slots 1-3
"""),
("""		screens.Callouts = HudCallouts.new(root)
""", """		screens.Callouts = HudCallouts.new(root)
		-- (2026-10-07, Gameplay Polishing 538:2173) the ability slots: the special's lock countdown and charge
		screens.Abilities = AbilityBar.new(gui)
"""),
("""	try(SCREENS.CombatTextScreen, function(gui: ScreenGui)
		screens.CombatText = CombatTextScreen.new(gui)
	end)""", """	try(SCREENS.CombatTextScreen, function(gui: ScreenGui)
		local combatText = CombatTextScreen.new(gui)
		-- (2026-10-07) damage numbers follow the enemy they belong to (live sources)
		combatText:SetLocate(function(combatantId: number): Vector3?
			local locate = self._options.Locate
			if locate == nil or self._sourceKind ~= "Live" then
				return nil
			end
			return locate(combatantId)
		end)
		screens.CombatText = combatText
	end)"""),
("""		if screens.CombatText ~= nil then
			screens.CombatText:OnHit(damage, feedback.Zone, world, feedback.Blocked == true, now)
			if feedback.Killed == true then
				screens.CombatText:OnKill(feedback.VictimId, store:Name(feedback.VictimId), now)
			end
		end""", """		if screens.CombatText ~= nil then
			-- (2026-10-07, Gameplay Polishing) one number per enemy: white body hits, gold head hits, red on the splat
			screens.CombatText:OnHit(feedback.VictimId, damage, feedback.Zone, world, feedback.Blocked == true, feedback.Killed == true, now)
		end"""),
("""		if localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and screens.CombatText ~= nil then
			local victimName = if type(event.VictimName) == "string" and event.VictimName ~= "" then event.VictimName else store:Name(event.VictimId)
			screens.CombatText:OnKill(event.VictimId, victimName, now)
		end
""", ""),
("""		for _, line in lines do
			if callouts ~= nil then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end""", """		for _, line in lines do
			if callouts ~= nil then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end
		-- (2026-10-07, Gameplay Polishing) the points feed: the coins the viewer's splat earns (KillRewards, what the
		-- match payout adds): the splat, a head-hit finish, the splat that makes the streak Dominating
		if localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and screens.CombatText ~= nil then
			local victimName = if type(event.VictimName) == "string" and event.VictimName ~= "" then event.VictimName else store:Name(event.VictimId)
			local reward = KillRewards.forSplat(event.Headshot == true, self._feats:Streak(localId), store.Match.ModeId)
			screens.CombatText:OnKill(event.VictimId, victimName, reward, now)
			remember(self, string.format("coins:+%d", reward.Total))
		end"""),
("""			if screens.CombatText ~= nil then
				screens.CombatText:OnPoints(gain, now)
			end
""", ""),
("""	local bars = screens.EnemyBars
	if bars ~= nil then
		stepScreen(self, "EnemyBars", function()""", """	-- (2026-10-07, Gameplay Polishing 538:2173) the ability slots: the special's lock countdown, charge and key
	local abilities = screens.Abilities
	if abilities ~= nil then
		stepScreen(self, "Abilities", function()
			local entry = store:Local()
			abilities:Step({
				Now = self._now,
				ServerNow = serverNow,
				Device = device,
				Visible = hudOn and not mapOpen,
				SpecialKey = KeyHints.text("Special", device),
				SpecialId = if entry ~= nil then entry.SpecialId else nil,
				SpecialReady = entry ~= nil and entry.SpecialReady,
				SpecialCharge = if entry ~= nil then entry.SpecialCharge else 0,
				SpecialLockedUntil = if entry ~= nil then entry.SpecialLockedUntil else 0,
			})
		end)
	end
	local bars = screens.EnemyBars
	if bars ~= nil then
		stepScreen(self, "EnemyBars", function()"""),
("""	if screens.CombatText ~= nil then
		screens.CombatText:Reset()
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Hide()
	end""", """	if screens.CombatText ~= nil then
		screens.CombatText:Reset()
	end
	if screens.Abilities ~= nil then
		screens.Abilities:Reset()
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Hide()
	end"""),
("""	local callouts = self._screens.Callouts
	if callouts ~= nil then
		callouts:Reset()
	end
	remember(self, "match:" .. tostring(matchId))""", """	local callouts = self._screens.Callouts
	if callouts ~= nil then
		callouts:Reset()
	end
	local abilities = self._screens.Abilities
	if abilities ~= nil then
		abilities:Reset()
	end
	remember(self, "match:" .. tostring(matchId))"""),
("""		Polish = if screens.Callouts ~= nil then screens.Callouts:Inspect() else nil, -- (2026-10-06)
""", """		Polish = if screens.Callouts ~= nil then screens.Callouts:Inspect() else nil, -- (2026-10-06)
		Abilities = if screens.Abilities ~= nil then screens.Abilities:Inspect() else nil, -- (2026-10-07)
"""),
]


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:80]!r}")
        text = text.replace(old, new)
    return text


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    for name in EDITS:
        text = open(os.path.join(src, name + ".before.lua")).read()
        open(os.path.join(out, name + ".lua"), "w").write(apply(name, text))
        print("wrote", name)
