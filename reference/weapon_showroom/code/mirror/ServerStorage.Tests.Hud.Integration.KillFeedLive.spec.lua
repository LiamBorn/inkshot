--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge) — the kill feed is complete for every kind of
	splat (Chat 42; the user's live-session rows: an empty killer side with no icon, killer rows with no icon):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Hud/Integration/KillFeedLive" })
	Every case of Tests/Hud/Support/KillFeedCases (guns incl. a head-zone splat, the Ink RPG blast, the Ink
	Grenade, Tidal Slam, Ink Tempest, the sea alone and credited through the REAL world check, a killer whose
	record is gone in the same frame) on the live DamageService with spec bots on a platform above the map:
	  * the CombatantEliminated payload names both sides (KillerName / VictimName = the display names, also for
	    the killer that no longer exists), with the right source kind and credit;
	  * the HUD's FeedModel turns it into a COMPLETE line even for a client that knows nobody: a killer name
	    (or the cause "The sea"), an icon (a model that exists in ReplicatedStorage.WeaponModels, or a known
	    UI/Icons pictogram) and the victim; no headshot field.
	Owner: Chat 42.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)
local KillFeedCases = require(script.Parent.Parent.Support.KillFeedCases)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local FeedModel = require(UIController.MatchHud.Models.FeedModel)
local Icons = require(UIController.UI.Icons)

-- A client that never saw any record (the worst case: names and icons must come from the event alone).
local EMPTY = {
	Name = function(_id: number): string
		return ""
	end,
	Team = function(_id: number): number
		return 0
	end,
}

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("kill feed integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local models = ReplicatedStorage:FindFirstChild("WeaponModels")

	t.it("names both sides and gives every kind of splat an icon (guns, utility, specials, the sea, a gone killer)", function()
		local cases = KillFeedCases.new(S, { Prefix = "KFL" })
		local failures: { string } = {}
		local ran = 0
		local ok, err = pcall(function()
			cases.Begin()
			for _, batch in KillFeedCases.Batches do
				for _, name in batch do
					ran += 1
					local expected = KillFeedCases.Expected[name]
					local event, info = cases.Run(name)
					local function check(condition: boolean, what: string)
						if not condition then
							table.insert(failures, string.format("%s: %s", name, what))
						end
					end
					check(event ~= nil, "no elimination")
					if event == nil then
						continue
					end
					check(event.SourceKind == expected.Kind, "SourceKind " .. tostring(event.SourceKind))
					check(event.VictimName == info.Victim.DisplayName, "VictimName " .. tostring(event.VictimName))
					if expected.Killer then
						check(event.KillerId == info.Killer.Id, "KillerId " .. tostring(event.KillerId))
						check(event.KillerName == info.Killer.DisplayName, "KillerName " .. tostring(event.KillerName))
					else
						check(event.KillerId == nil, "a killer was credited: " .. tostring(event.KillerId))
						check(event.KillerName == nil, "KillerName without a killer")
					end
					if name == "KillerGone" then
						check(S.CharacterService:GetCombatant(info.Killer.Id) == nil, "the gone killer still exists")
					end
					-- the line a client that knows nobody draws
					local line = FeedModel.describe(event, EMPTY, nil)
					check(line ~= nil, "no feed line")
					if line == nil then
						continue
					end
					check(line.KillerName ~= "", "empty killer side")
					check(line.VictimName == info.Victim.DisplayName, "victim " .. line.VictimName)
					if expected.Cause ~= nil then
						check(line.KillerName == expected.Cause, "cause " .. line.KillerName)
					elseif expected.Killer then
						check(line.KillerName == info.Killer.DisplayName, "killer " .. line.KillerName)
					end
					check(Icons.exists(line.Pictogram), "unknown pictogram " .. line.Pictogram)
					local icon = if line.ModelId ~= nil and models ~= nil and models:FindFirstChild(line.ModelId) ~= nil
						then line.ModelId :: string
						else "[" .. line.Pictogram .. "]"
					check(icon == expected.Icon, "icon " .. icon)
					check((line :: any).Headshot == nil, "a headshot field")
				end
			end
		end)
		local eliminations = 0
		for _, event in cases.Events do
			if table.find(cases.Created, event.VictimId) ~= nil then
				eliminations += 1
			end
		end
		cases.Cleanup()
		if not ok then
			t.fail("kill feed cases: " .. tostring(err))
			return
		end
		t.expect(ran).toBe(12)
		t.expect(eliminations).toBe(12) -- one splat per case, nothing else
		t.expect(failures).toEqual({})
	end)
end
