--!strict
-- Hud/VoterIcons (Chat 38, user request 2026-10-04): the voters' avatar icons on the map-vote cards —
-- random spots inside the card, never over the map name or the vote count, spread out; the viewer's
-- re-roll cooldown; the Voters list (Chat 31) and the viewer's optimistic move; the MapVotingScreen on a
-- detached, script-free copy of the designer's screen. Edit mode; the place is only read.
-- (2026-10-22, Map Voting build, mv-screen) These are the Group 333 screen's icons: its binder is MapVotingScreenV1 (the
-- rollback of the InkShot vote) and its template is parked as Drafts.MapVotingScreen_Group333 once the InkShot vote is
-- live (until then the live screen, by its Figma attribute), so the rollback stays tested.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local MapVotingScreen = require(MatchHudFolder.Screens.MapVotingScreenV1) -- (2026-10-22) the Group 333 binder (rollback)
local Store = require(MatchHudFolder.Store)
local VoteModel = require(MatchHudFolder.Models.VoteModel)
local VoterIcons = require(MatchHudFolder.Models.VoterIcons)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

-- The designer card at runtime: the map name across the top-left, the count bottom-right.
local TITLE: VoterIcons.Rect = { X0 = 0.045, Y0 = 0.02, X1 = 0.765, Y1 = 0.30 }
local COUNT: VoterIcons.Rect = { X0 = 0.77, Y0 = 0.55, X1 = 0.95, Y1 = 0.89 }

local function nearest(points: { Vector2 }, size: Vector2): number
	local best = math.huge
	for i = 1, #points do
		for j = i + 1, #points do
			local dx = (points[i].X - points[j].X) / size.X
			local dy = (points[i].Y - points[j].Y) / size.Y
			best = math.min(best, math.sqrt(dx * dx + dy * dy))
		end
	end
	return best
end

return function(t: TestKit.Context)
	t.describe("VoterIcons", function()
		t.it("places every icon fully inside the card and never over the map name or the count", function()
			for _, aspect in { 2.75, 2.2, 3.4 } do -- the card's shape across screens (16:9 .. 21:9 .. phones)
				local size = VoterIcons.sizeFor(aspect)
				local bounds = VoterIcons.bounds()
				for seed = 1, 60 do
					local random = Random.new(seed)
					local others: { Vector2 } = {}
					for _ = 1, 4 do
						local centre = VoterIcons.place(random, size, bounds, { TITLE, COUNT }, others)
						local rect = VoterIcons.rectOf(centre, size)
						t.expect(VoterIcons.inside(rect, bounds)).toBe(true)
						t.expect(VoterIcons.intersects(rect, TITLE)).toBe(false)
						t.expect(VoterIcons.intersects(rect, COUNT)).toBe(false)
						table.insert(others, centre)
					end
				end
			end
		end)

		t.it("spreads the icons out (keeps the best of a few tries) and stays inside even when crowded", function()
			local size = VoterIcons.sizeFor(2.75)
			local bounds = VoterIcons.bounds()
			local spread, single = 0, 0
			for seed = 1, 40 do
				local function run(tries: number): number
					local random = Random.new(seed)
					local points: { Vector2 } = {}
					for _ = 1, 4 do
						table.insert(points, VoterIcons.place(random, size, bounds, { TITLE, COUNT }, points, tries))
					end
					return nearest(points, size)
				end
				spread += run(VoterIcons.Tries)
				single += run(1)
			end
			t.expect(spread > single * 1.3).toBe(true)
			-- twelve icons on one card: overlapping by then, but never out of the card
			local random = Random.new(9)
			local points: { Vector2 } = {}
			for _ = 1, VoterIcons.MaxPerCard do
				local centre = VoterIcons.place(random, size, bounds, { TITLE, COUNT }, points)
				t.expect(VoterIcons.inside(VoterIcons.rectOf(centre, size), bounds)).toBe(true)
				table.insert(points, centre)
			end
			-- an icon bigger than the free space is centred, never outside the bounds
			local huge = Vector2.new(2, 2)
			local centre = VoterIcons.place(Random.new(1), huge, bounds, {}, {})
			t.expect(centre).toBe(Vector2.new(0.5, 0.5))
		end)

		t.it("re-rolls the viewer's icon at most once per cooldown", function()
			t.expect(VoterIcons.canReroll(nil, 0)).toBe(true)
			t.expect(VoterIcons.canReroll(1, 1 + VoterIcons.Cooldown * 0.5)).toBe(false)
			t.expect(VoterIcons.canReroll(1, 1 + VoterIcons.Cooldown)).toBe(true)
			t.expect(VoterIcons.Cooldown >= 0.25 and VoterIcons.Cooldown <= 0.35).toBe(true)
		end)
	end)

	t.describe("VoteModel voters", function()
		t.it("reads Voters (order kept, no duplicates, junk dropped) and moves the viewer's icon at once", function()
			t.expect(VoteModel.voters(nil)).toBeNil()
			t.expect(VoteModel.voters({ 5, 7, 5, "x", 0 / 0, 2.5, 9 } :: { any })).toEqual({ 5, 7, 9 })
			local now = 100
			local view = VoteModel.build({
				Options = {
					{ MapId = "A", DisplayName = "Alpha", Votes = 2, Voters = { 42, 5 } },
					{ MapId = "B", DisplayName = "Beta", Votes = 1, Voters = { 7 } },
				},
				EndsAt = now + 5,
				MyVote = "A",
			} :: any, now, "B") :: VoteModel.View
			t.expect(view.MyVote).toBe("B") -- the viewer (42) just clicked B
			t.expect(VoteModel.shownVoters(view.Options[1], 42, view.MyVote)).toEqual({ 5 })
			t.expect(VoteModel.shownVoters(view.Options[2], 42, view.MyVote)).toEqual({ 7, 42 })
			-- an older server without Voters: only the viewer, on their card
			local old = VoteModel.build({
				Options = { { MapId = "A", DisplayName = "Alpha", Votes = 3 } },
				EndsAt = now + 5,
				MyVote = "A",
			} :: any, now, nil) :: VoteModel.View
			t.expect(old.Options[1].Voters).toBeNil()
			t.expect(VoteModel.shownVoters(old.Options[1], 42, old.MyVote)).toEqual({ 42 })
		end)
	end)

	t.describe("MapVotingScreen voter icons", function()
		t.it("puts each voter's icon on their card off the name / count, moves the viewer's, re-rolls on re-click", function()
			-- (2026-10-22) the Group 333 template: parked in Drafts once the InkShot vote is live, else the live screen
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
			local template: Instance? = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_Group333") else nil
			if template == nil and folder ~= nil then
				local live = folder:FindFirstChild("MapVotingScreen")
				if live ~= nil and live:GetAttribute("Figma") == "Group 333 (326:6290)" then
					template = live
				end
			end
			if template == nil or not template:IsA("ScreenGui") then
				t.skip("no Group 333 MapVotingScreen template in this place", function() end)
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(template, host) :: ScreenGui
			local store = Store.new()
			store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
			local now = Workspace:GetServerTimeNow()
			local vote = {
				Options = {
					{ MapId = "A", DisplayName = "Alpha Bay", Votes = 3, Voters = { 1, 156, 261 } },
					{ MapId = "B", DisplayName = "Beta Docks", Votes = 1, Voters = { 4242 } },
				},
				EndsAt = now + 8,
				MyVote = "B",
			}
			store:OnRotation({ Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote } :: any, 0)
			local sent: { string } = {}
			local screen = MapVotingScreen.new(gui, store, function(mapId: string)
				table.insert(sent, mapId)
			end, function() end);
			(screen :: any)._userId = 4242
			(screen :: any)._random = Random.new(38)
			screen:Step({ Now = 1, ServerNow = now })
			local icons = screen:Inspect().Icons
			t.expect(#icons.A).toBe(3)
			t.expect(#icons.B).toBe(1)
			-- every icon inside its card, off the name and the count
			for _, slot in (screen :: any)._slots do
				local blocked = MapVotingScreen.blockedRects(slot)
				t.expect(#blocked).toBe(2)
				for _, token in slot.Tokens do
					local size = Vector2.new(token.Frame.Size.X.Scale, token.Frame.Size.Y.Scale)
					local rect = VoterIcons.rectOf(token.Centre, size)
					t.expect(VoterIcons.inside(rect, VoterIcons.bounds())).toBe(true)
					for _, area in blocked do
						t.expect(VoterIcons.intersects(rect, area)).toBe(false)
					end
				end
			end
			-- re-click the voted card: no vote sent, the viewer's icon jumps (once per cooldown)
			local function mine(): string
				for _, entry in screen:Inspect().Icons.B do
					if string.sub(entry, 1, 5) == "4242@" then
						return entry
					end
				end
				return ""
			end
			local before = mine()
			t.expect(screen:Click("B")).toBe(true)
			local after = mine()
			t.expect(after).never.toBe(before)
			t.expect(#sent).toBe(0)
			screen:Step({ Now = 1 + VoterIcons.Cooldown * 0.5, ServerNow = now })
			screen:Click("B")
			t.expect(mine()).toBe(after) -- inside the cooldown: no jitter
			screen:Step({ Now = 1 + VoterIcons.Cooldown + 0.01, ServerNow = now })
			screen:Click("B")
			t.expect(mine()).never.toBe(after)
			-- switching to card A: sent, and the viewer's icon moves there at once
			screen:Click("A")
			t.expect(sent).toEqual({ "A" })
			screen:Step({ Now = 2, ServerNow = now })
			local moved = screen:Inspect().Icons
			t.expect(#moved.A).toBe(4)
			t.expect(#moved.B).toBe(0)
			screen:Destroy()
			host:Destroy()
		end)
	end)
end
