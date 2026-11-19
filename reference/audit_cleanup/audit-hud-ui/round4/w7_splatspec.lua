-- audit-hud-ui round 4 #13 (server values), step A: new spec Audit/Hud/SplatPayout (own spec), run on the OLD MatchHud
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SRC = [==[--!strict
-- Audit/Hud/SplatPayout (2026-11-13, audit client_ui_hud#13): on a live HUD the server's SplatPayout (to each earner:
-- Role, Lines, Total, KillerStreak?, FirstSplat?) is what the points feed / coin feed get and what decides the killer's
-- "First Splat" and "Splat Streak xN" banners. It reaches the client BEFORE the elimination (audit-server): the two
-- halves meet by VictimId @ ServerTime in either order, the banners once, in the usual order; a field the payout leaves
-- out keeps the client's line; no payout within MatchHud.PayoutGrace (a splat the server does not pay) shows the
-- client's lines and no coins. MatchHud.ServerPayout = false (rollback) and previews keep the client's estimate.
-- Read through MatchHud's history (Inspect).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local MatchHud = require(MatchHudFolder)

local ATTR = Keys.CombatantAttributes

local function record(parent: Instance, id: number, attributes: { [string]: any })
	local folder = Instance.new("Folder")
	folder.Name = tostring(id)
	for name, value in attributes do
		folder:SetAttribute(name, value)
	end
	folder.Parent = parent
end

-- the viewer (1) and a bot (2) in a live round, on a preview source the HUD treats as live (`live`)
local function rig(live: boolean): (any, BindableEvent, Folder)
	local root = Instance.new("Folder")
	local folder = Bindings.ensurePreviewFolder(root)
	local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	record(combatants, 1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true })
	record(combatants, 2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true })
	local player = folder:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
	local match = folder:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
	if live then
		(hud :: any)._sourceKind = "Live"
	end
	task.wait() -- attribute signals may be deferred
	hud:Step(1 / 60)
	return hud, folder:FindFirstChild("Events") :: BindableEvent, root
end

local function fire(hud: any, events: BindableEvent, name: string, payload: any)
	events:Fire(name, payload)
	task.wait()
	hud:Step(1 / 60)
end

local function count(hud: any, entry: string): number
	local n = 0
	for _, seen in hud:Inspect().History do
		if seen == entry then
			n += 1
		end
	end
	return n
end

local function pastGrace(hud: any)
	for _ = 1, 3 do
		hud:Step(0.25) -- (dt is capped at 0.25) past MatchHud.PayoutGrace
	end
end

local ELIMINATED = { VictimId = 2, KillerId = 1, VictimName = "Bot", KillerName = "Me", AssistIds = {}, SourceKind = "Weapon", Headshot = false, Position = Vector3.zero, ServerTime = 50 }
local LINES = { { Kind = "Splat", Label = "Eliminated", Amount = 5 }, { Kind = "Dominating", Label = "Dominating!", Amount = 5 } }
local function killer(first: boolean?, streak: number?): any
	return { VictimId = 2, ServerTime = 50, Role = "Killer", Lines = LINES, Total = 10, KillerStreak = streak, FirstSplat = first, MatchId = "m1" }
end

return function(t: TestKit.Context)
	t.describe("the server's SplatPayout drives the coins and the killer's banners (audit client_ui_hud#13)", function()
		t.it("payoutReward: the KillRewards shapes from the sent lines", function()
			local reward = MatchHud.payoutReward(killer(true, 5))
			t.expect(reward.Splat).toBe(5)
			t.expect(reward.Dominating).toBe(5)
			t.expect(reward.Headshot).toBe(0)
			t.expect(reward.Total).toBe(10)
			t.expect(#reward.Lines).toBe(2)
			local assist = MatchHud.payoutReward({ VictimId = 2, Role = "Assist", Lines = { { Kind = "Assist", Label = "Assisting", Amount = 3 } }, Total = 3 })
			t.expect(assist.Assist).toBe(3)
			t.expect(assist.Total).toBe(3)
		end)

		t.it("live, the wire's order (payout, then elimination): coins at once, the banners once at the elimination", function()
			local hud, events, root = rig(true)
			fire(hud, events, "SplatPayout", killer(true, 5))
			t.expect(count(hud, "coins:+10")).toBe(1)
			t.expect(count(hud, "feat:First Splat")).toBe(0) -- waits for the elimination's half
			fire(hud, events, "CombatantEliminated", ELIMINATED)
			t.expect(count(hud, "feat:Splat Streak x5")).toBe(1)
			t.expect(count(hud, "feat:First Splat")).toBe(1)
			pastGrace(hud)
			t.expect(count(hud, "feat:First Splat")).toBe(1) -- never twice
			fire(hud, events, "SplatPayout", { VictimId = 2, ServerTime = 51, Role = "Assist", Lines = { { Kind = "Assist", Label = "Assisting", Amount = 3 } }, Total = 3, MatchId = "m1" })
			t.expect(count(hud, "coins:+3 assist")).toBe(1)
			hud:Destroy()
			root:Destroy()
		end)

		t.it("live, either order: the elimination first works the same", function()
			local hud, events, root = rig(true)
			fire(hud, events, "CombatantEliminated", ELIMINATED)
			t.expect(count(hud, "feat:First Splat")).toBe(0) -- the client's own line waits for the payout
			fire(hud, events, "SplatPayout", killer(true, 5))
			t.expect(count(hud, "coins:+10")).toBe(1)
			t.expect(count(hud, "feat:First Splat")).toBe(1)
			pastGrace(hud)
			t.expect(count(hud, "feat:First Splat")).toBe(1)
			hud:Destroy()
			root:Destroy()
		end)

		t.it("live: the server's no wins over the client's First Splat (a late joiner's first seen splat)", function()
			local hud, events, root = rig(true)
			fire(hud, events, "SplatPayout", killer(false, 1))
			fire(hud, events, "CombatantEliminated", ELIMINATED)
			pastGrace(hud)
			t.expect(count(hud, "feat:First Splat")).toBe(0)
			t.expect(count(hud, "coins:+10")).toBe(1)
			hud:Destroy()
			root:Destroy()
		end)

		t.it("live: a splat the server does not pay shows the client's First Splat after the grace, and no coins", function()
			local hud, events, root = rig(true)
			fire(hud, events, "CombatantEliminated", ELIMINATED)
			t.expect(count(hud, "feat:First Splat")).toBe(0)
			pastGrace(hud)
			t.expect(count(hud, "feat:First Splat")).toBe(1)
			t.expect(count(hud, "coins:+10")).toBe(0)
			hud:Destroy()
			root:Destroy()
		end)

		t.it("rollback (ServerPayout = false) and previews: the client's estimate, the payout ignored", function()
			for _, mode in { "switch", "preview" } do
				local saved = MatchHud.ServerPayout
				if mode == "switch" then
					MatchHud.ServerPayout = false
				end
				local ok, problem = pcall(function()
					local hud, events, root = rig(mode == "switch")
					fire(hud, events, "SplatPayout", killer(true, 5))
					fire(hud, events, "CombatantEliminated", ELIMINATED)
					t.expect(mode .. " " .. count(hud, "feat:First Splat")).toBe(mode .. " 1") -- KillFeats' first splat, at once
					t.expect(mode .. " " .. count(hud, "coins:+10")).toBe(mode .. " 0") -- the payout ignored
					hud:Destroy()
					root:Destroy()
				end)
				MatchHud.ServerPayout = saved
				if not ok then
					error(problem, 0)
				end
			end
		end)
	end)
end
]==]
assert(sum(SRC) == 1917438059, "spec sum " .. sum(SRC))
assert(loadstring(SRC) ~= nil, "spec does not compile")
local hud = game.ServerStorage.Tests.Audit.Hud
assert(hud:FindFirstChild("SplatPayout.spec") == nil, "SplatPayout.spec already exists")
local spec = Instance.new("ModuleScript")
spec.Name = "SplatPayout.spec"
spec.Archivable = true
spec.Source = SRC
spec.Parent = hud
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4G", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/SplatPayout > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, string.match(tostring(run.Report), "^[^\n]*") or "?")
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR4G", table.concat(lines, "\n"))
end)
return string.format("SPEC %s %d B %d; run in 0.2 s", spec:GetFullName(), #spec.Source, sum(spec.Source))