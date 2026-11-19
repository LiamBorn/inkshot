--!strict
-- Shared/Modes (ModeCatalog, MatchPhases) and Shared/Config (MatchConfig, TeamConfig).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function collectBadNumbers(value: any, path: string, out: { string })
	if type(value) == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			table.insert(out, path)
		end
	elseif type(value) == "table" then
		for key, child in value do
			collectBadNumbers(child, path .. "." .. tostring(key), out)
		end
	end
end

return function(t: TestKit.Context)
	t.describe("ModeCatalog", function()
		t.it("has one well-formed entry per launch mode plus the hidden Dummy", function()
			local ids = {}
			local seen: { [string]: boolean } = {}
			for _, entry in ModeCatalog.GetAll(true) do
				t.expect(seen[entry.Id]).toBeNil()
				seen[entry.Id] = true
				table.insert(ids, entry.Id)
				t.expect(#entry.DisplayName > 0).toBe(true)
				t.expect(#entry.ShortName > 0).toBe(true)
				t.expect(#entry.Description > 0).toBe(true)
				t.expect(#entry.PlayersLabel > 0).toBe(true)
				t.expect(typeof(entry.AccentColor)).toBe("Color3")
				if entry.TeamType == "Teams" then
					t.expect(entry.TeamCount).toBe(2)
				else
					t.expect(entry.TeamType).toBe("FreeForAll")
					t.expect(entry.TeamCount).toBe(0)
				end
			end
			t.expect(ids).toEqual({ "TurfWar", "TeamDeathmatch", "CaptureTheFlag", "FreeForAll", "GunGame", "Duel", "Dummy" })
		end)

		t.it("hides development modes from menus and falls back to the id for unknown modes", function()
			for _, entry in ModeCatalog.GetAll() do
				t.expect(entry.Hidden).toBe(false)
			end
			t.expect(#ModeCatalog.GetAll()).toBe(6)
			t.expect(ModeCatalog.Get("Nope")).toBeNil()
			t.expect(ModeCatalog.GetDisplayName("TurfWar")).toBe("Turf War")
			t.expect(ModeCatalog.GetDisplayName("Nope")).toBe("Nope")
			local turf = ModeCatalog.Get("TurfWar")
			t.expect(turf and turf.UsesTurf).toBe(true)
		end)

		t.it("is read-only", function()
			t.expect(function()
				(ModeCatalog :: any).Get = nil
			end).toThrow()
			local entry = ModeCatalog.Get("Dummy") :: any
			t.expect(function()
				entry.Hidden = false
			end).toThrow()
		end)
	end)

	t.describe("MatchPhases", function()
		t.it("lists the nine phases in order", function()
			t.expect(MatchPhases.Order).toEqual({
				"Waiting",
				"Lobby",
				"Loading",
				"Intro",
				"Playing",
				"FinalPhase",
				"Ended",
				"Results",
				"Resetting",
			})
			t.expect(MatchPhases.IndexOf("Playing")).toBe(5)
			t.expect(MatchPhases.IsValid("Intro")).toBe(true)
			t.expect(MatchPhases.IsValid("Overtime")).toBe(false)
		end)

		t.it("classifies live, in-match and control-locked phases", function()
			local live, inMatch, locked = {}, {}, {}
			for _, phase in MatchPhases.Order do
				if MatchPhases.IsLive(phase) then
					table.insert(live, phase)
				end
				if MatchPhases.IsInMatch(phase) then
					table.insert(inMatch, phase)
				end
				if MatchPhases.ControlsLocked(phase) then
					table.insert(locked, phase)
				end
			end
			t.expect(live).toEqual({ "Playing", "FinalPhase" })
			t.expect(inMatch).toEqual({ "Loading", "Intro", "Playing", "FinalPhase", "Ended", "Results" })
			t.expect(locked).toEqual({ "Loading", "Intro", "Ended", "Results", "Resetting" })
			t.expect(MatchPhases.ControlsLocked(nil)).toBe(false)
		end)
	end)

	t.describe("MatchConfig", function()
		t.it("keeps the auto loop off by default and contains only finite numbers", function()
			t.expect(MatchConfig.AutoStartMatches).toBe(false)
			local bad = {}
			collectBadNumbers(MatchConfig, "MatchConfig", bad)
			collectBadNumbers(TeamConfig, "TeamConfig", bad)
			t.expect(bad).toEqual({})
			t.expect(table.isfrozen(MatchConfig.PhaseDurations)).toBe(true)
		end)

		t.it("uses the INKWAVE match timings", function()
			t.expect(MatchConfig.PhaseDurations.Intro).toBe(4.2)
			t.expect(MatchConfig.Callouts.ReadyAt).toBe(1.7)
			t.expect(MatchConfig.DefaultMatchDuration).toBe(180)
			t.expect(MatchConfig.DefaultFinalPhaseDuration).toBe(10)
			t.expect(MatchConfig.Callouts.FinalCountdownFrom).toBe(10)
			t.expect(MatchConfig.Callouts.OneMinuteAt).toBe(60)
			t.expect(MatchConfig.PhaseDurations.Ended).toBe(2.6)
			t.expect(MatchConfig.JudgeDuration).toBe(5.1)
			t.expect(MatchConfig.ResultsScreenDuration).toBe(12)
			-- (match end 2026-10-09) the Results phase is the round-end show (MatchEndConfig.Timeline, 20.35 s); the old
			-- round end keeps JudgeDuration + ResultsScreenDuration (17.1 s) inside it
			t.expect(MatchConfig.PhaseDurations.Results).toBeCloseTo(20.35)
		end)
	end)

	t.describe("TeamConfig", function()
		t.it("ships the INKWAVE palettes, unique ids and a valid default", function()
			t.expect(#TeamConfig.Palettes).toBe(5)
			local first = TeamConfig.Palettes[1]
			t.expect(first.Id).toBe("TangerineCobalt")
			t.expect(first.Colors[1]:ToHex()).toBe("ff8a14")
			t.expect(first.Colors[2]:ToHex()).toBe("2f5bff")
			t.expect(first.Names).toEqual({ "Tangerine", "Cobalt" })
			local ids: { [string]: boolean } = {}
			local defaultFound = false
			for _, palette in TeamConfig.Palettes do
				t.expect(ids[palette.Id]).toBeNil()
				ids[palette.Id] = true
				t.expect(#palette.Colors).toBe(2)
				t.expect(#palette.Names).toBe(2)
				defaultFound = defaultFound or palette.Id == TeamConfig.DefaultPaletteId
			end
			t.expect(defaultFound).toBe(true)
			t.expect(TeamConfig.ColorblindPalette.Colors[1]:ToHex()).toBe("ffd21a")
			t.expect(#TeamConfig.FreeForAllColors >= 10).toBe(true)
		end)
	end)
end
