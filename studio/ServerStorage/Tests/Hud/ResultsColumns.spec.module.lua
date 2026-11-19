--!strict
-- Hud/ResultsColumns (Chat 41) — the results rows' stat columns: SCORE "P" | K | A | D with clear gaps (Chat 34's
-- assists column had pushed K against the "P": rows read "0 P17 3 9"), checked as a pure layout and on a detached
-- copy of the designer ResultsScreen with a drawn board (leaver rows, the viewer's YOU row, the MVP) at PC, phone
-- and portrait sizes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local ResultsColumns = require(MatchHudFolder.Models.ResultsColumns)
local ResultsScreen = require(MatchHudFolder.Screens.ResultsScreen)
local Store = require(MatchHudFolder.Store)
local HudGeometry = require(Controllers.MobileController.HudGeometry)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local SIZES = { Vector2.new(1920, 1080), Vector2.new(1131, 770), Vector2.new(844, 390), Vector2.new(640, 360), Vector2.new(375, 667) }
local STATS = { "Turf", "TurfUnit", "Splats", "Assists", "Deaths" }

local function board(): (Store.Store, any)
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	local rows: { any } = {}
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, if id == 3 then "potatoPotato442" else "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		table.insert(rows, {
			CombatantId = id,
			TeamId = if id % 2 == 1 then 1 else 2,
			Score = if id == 2 then 1520 else 30 - id,
			Kills = if id == 1 then 117 else 17,
			Deaths = 9,
			Assists = 3,
			TurfPoints = 0,
			Medals = if id == 2 then { "MVP" } else {},
			Left = id == 9 or id == 10,
		})
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store.Results = ({
		MatchId = "m1",
		ModeId = "TeamDeathmatch",
		MapId = "SpecArena",
		DurationPlayed = 600,
		Winner = { Kind = "Team", TeamId = 2, Reason = "Time" },
		Teams = { { TeamId = 1, Score = 40 }, { TeamId = 2, Score = 45 } },
		Combatants = rows,
	} :: any)
	return store, rows
end

return function(t: TestKit.Context)
	t.describe("the results stat columns (Chat 41)", function()
		t.it("keeps SCORE P | K | A | D apart, the bar under the score and clear of the badges", function()
			local layout = ResultsColumns.layout()
			t.expect(ResultsColumns.problems(layout, ResultsColumns.ColumnGap)).toHaveLength(0)
			-- K / A / D on an equal pitch, the "P" UnitGap left of K, the score right against the "P"
			t.expect(layout.Assists.Center - layout.Kills.Center).toBeCloseTo(layout.Deaths.Center - layout.Assists.Center, 1e-9)
			local _, unitRight = ResultsColumns.span(layout.Unit)
			local killsLeft = ResultsColumns.span(layout.Kills)
			t.expect(killsLeft - unitRight).toBeCloseTo(ResultsColumns.UnitGap, 1e-9)
			local _, barRight = ResultsColumns.span(layout.Bar)
			t.expect(barRight).toBeCloseTo(unitRight, 1e-9)
			-- the old placement is what the check catches: K at 0.862 ran into the "P" (0.820..0.845)
			local old = table.clone(layout)
			old.Unit = { Center = 0.8328, Width = 0.0252 }
			old.Kills = { Center = 0.862, Width = 0.0434 }
			t.expect(ResultsColumns.problems(old, ResultsColumns.ColumnGap)).toContain("Unit x Kills")
		end)

		t.it("lays every drawn row out with clear gaps at PC, phone and portrait sizes (leavers and YOU too)", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local source = if folder ~= nil then folder:FindFirstChild("ResultsScreen") else nil
			if source == nil or not source:IsA("ScreenGui") then
				return -- no designer UI in this place
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host)
			local store = board()
			local screen = ResultsScreen.new(gui, store, nil)
			screen:Step()
			local view = screen:Inspect()
			t.expect(view.Left.Rows[1]).toBe("P1 117/3/9 29 [YOU]")
			local failures: { string } = {}
			local checked = 0
			for _, side in { "LeftTeam", "RightTeam" } do
				local team = gui:FindFirstChild(side, true) :: GuiObject
				for _, row in team:GetChildren() do
					if not row:IsA("GuiObject") or not row.Visible or string.sub(row.Name, 1, 3) ~= "Row" then
						continue
					end
					local bg = row:FindFirstChild("Background_Frame") :: GuiObject
					for _, size in SIZES do
						checked += 1
						local rects: { Rect } = {}
						for _, name in STATS do
							local label = bg:FindFirstChild(name) :: GuiObject
							local pos, extent = HudGeometry.solve(label, size)
							table.insert(rects, Rect.new(pos, pos + extent))
						end
						local rowPos, rowSize = HudGeometry.solve(bg, size)
						local gap = ResultsColumns.ColumnGap * rowSize.X
						local where = string.format("%s.%s %dx%d", side, row.Name, size.X, size.Y)
						-- (Vector2 components are 32-bit floats: 0.01 px of slack)
						if rects[2].Min.X < rects[1].Max.X - 0.01 then
							table.insert(failures, where .. ": score over P")
						end
						for index = 2, #rects - 1 do
							if rects[index + 1].Min.X - rects[index].Max.X < gap - 0.01 then
								table.insert(failures, string.format("%s: %s x %s", where, STATS[index], STATS[index + 1]))
							end
						end
						if rects[#rects].Max.X > rowPos.X + rowSize.X + 0.01 then
							table.insert(failures, where .. ": D past the row")
						end
						-- the YOU / MVP / LEFT badges stay left of the bar and the score
						local bar = HudGeometry.bounds(bg:FindFirstChild("TurfBar") :: GuiObject, size) :: Rect
						for _, badgeName in { "YouBadge", "TagBadge" } do
							local badge = row:FindFirstChild(badgeName)
							if badge ~= nil and badge:IsA("GuiObject") and badge.Visible then
								local bpos, bsize = HudGeometry.solve(badge, size)
								if bpos.X + bsize.X > math.min(bar.Min.X, rects[1].Min.X) + 0.01 then
									table.insert(failures, where .. ": " .. badgeName .. " into the score")
								end
							end
						end
					end
				end
			end
			t.expect(checked > 0).toBe(true)
			screen:Destroy()
			host:Destroy()
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)
	end)
end
