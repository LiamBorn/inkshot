# audit-hud-ui round 4, item 2 (client_ui_hud#13, the server values): MatchHud reads the server's SplatPayout (agreed by
# audit-gameplay + audit-server 13:0xZ: { VictimId, ServerTime, Role, Lines, Total, KillerStreak?, FirstSplat?, MatchId? },
# only to the earner, right after the elimination) for the points feed, the coin feed and the killer's First Splat /
# streak banners on a live HUD. The payout comes BEFORE the elimination on the wire (audit-server 13:2xZ): the two halves
# meet by VictimId @ ServerTime in either order; a missing field keeps the client's line; a half left alone for
# MatchHud.PayoutGrace shows what it has (no payout = a splat the server does not pay: the client's lines, no coins). Previews keep the
# estimate; MatchHud.ServerPayout = false is the rollback switch. Bindings listens to SplatPayout.
# Exact unique swaps on the live bases (MatchHud = after/ 2382187764; Bindings = the 14:39Z autosave 3139822592).
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

MH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud"
BI = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Bindings"

EDITS = {}
EDITS[MH] = (2382187764, [
("""local function remember(self: MatchHud, entry: string)
	local history = self._history
	table.insert(history, entry)
	if #history > HISTORY_SIZE then
		table.remove(history, 1)
	end
end
""",
"""local function remember(self: MatchHud, entry: string)
	local history = self._history
	table.insert(history, entry)
	if #history > HISTORY_SIZE then
		table.remove(history, 1)
	end
end

-- (2026-11-13, audit client_ui_hud#13) On a live HUD the coins of a splat and the killer's "First Splat" / streak banner
-- come from the server's SplatPayout (sent to each earner right after the elimination; nothing for a splat that pays
-- nothing), not from the client's estimate (KillRewards with the client's own streak, KillFeats' first splat seen).
-- Previews (no server) keep the estimate; false = the estimate everywhere (rollback).
MatchHud.ServerPayout = true
-- s the killer's First Splat / streak lines wait for their SplatPayout; with none by then (a splat the server does not
-- pay) the client's lines show, as before
MatchHud.PayoutGrace = 0.5

local function serverPays(self: MatchHud): boolean
	return MatchHud.ServerPayout == true and self._sourceKind == "Live"
end

-- A SplatPayout's lines in the KillRewards shapes the feeds take: Splat / Headshot / Dominating = their lines' coins,
-- Assist = an assister's total, Lines as sent (the splat line first).
function MatchHud.payoutReward(payout: any): any
	local lines = if type(payout) == "table" and type(payout.Lines) == "table" then payout.Lines else {}
	local byKind: { [string]: number } = {}
	local sum = 0
	for _, line in lines do
		local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
		local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else ""
		byKind[kind] = (byKind[kind] or 0) + amount
		sum += amount
	end
	local total = if type(payout) == "table" and type(payout.Total) == "number" then payout.Total else sum
	return {
		Splat = byKind.Splat or 0,
		Headshot = byKind.Headshot or 0,
		Dominating = byKind.Dominating or 0,
		Assist = if type(payout) == "table" and payout.Role == "Assist" then total else 0,
		Total = total,
		Lines = lines,
	}
end

-- a feat line on the kill banner (no "Splat Streak xN" on the Final HUD: its announcement plate shows the streak)
local function featBanner(self: MatchHud, text: string, kind: string, now: number)
	local callouts = self._screens.Callouts
	local gui = self._redesign.Gui
	local finalHud = gui ~= nil and (gui :: Instance):GetAttribute("Design") == "Final"
	if callouts ~= nil and not (finalHud and kind == "Streak") then
		callouts:Banner(text, kind, now)
	end
	remember(self, "feat:" .. text)
end

-- One splat's two halves meet here in either order (SplatPayout reaches the client BEFORE CombatantEliminated: the
-- server sends it inside DamageService's Eliminated signal): key = VictimId @ ServerTime (the elimination's own).
local function splatKey(victimId: any, serverTime: any): string
	return tostring(victimId) .. "@" .. tostring(serverTime)
end

-- the killer's banners in the client's usual order (streak, then first): the server's KillerStreak / FirstSplat decide;
-- a field it leaves out (or no payout at all) keeps the client's own line (`held`)
local function splatBanners(self: MatchHud, payout: any?, held: { any }, now: number)
	local streak = if payout ~= nil then payout.KillerStreak else nil
	if type(streak) == "number" then
		if streak > 0 and streak % KillFeats.StreakStep == 0 then
			featBanner(self, "Splat Streak x" .. streak, "Streak", now)
		end
	else
		for _, line in held do
			if line.Kind == "Streak" then
				featBanner(self, line.Text, line.Kind, now)
			end
		end
	end
	local first = if payout ~= nil then payout.FirstSplat else nil
	if type(first) == "boolean" then
		if first then
			featBanner(self, "First Splat", "First", now)
		end
	else
		for _, line in held do
			if line.Kind == "First" then
				featBanner(self, line.Text, line.Kind, now)
			end
		end
	end
end

-- one half of the viewer's splat arrived: `payout` (SplatPayout) or `held` (the elimination's client First / streak
-- lines); the second half shows the banners
local function meetSplat(self: MatchHud, key: string, payout: any?, held: { any }?, now: number)
	local fields = self :: any
	local splats = fields._splats
	if splats == nil then
		splats = {}
		fields._splats = splats
	end
	local entry = splats[key]
	if entry == nil then
		splats[key] = { At = now, Payout = payout, Held = held }
		return
	end
	splats[key] = nil
	splatBanners(self, payout or entry.Payout, held or entry.Held or {}, now)
end

-- a half whose other half did not come within PayoutGrace: the payout's banners, or (no payout: a splat the server does
-- not pay) the client's own lines, as before
local function flushSplats(self: MatchHud, now: number)
	local splats = (self :: any)._splats
	if splats == nil or next(splats) == nil then
		return
	end
	for key, entry in splats do
		if now - entry.At >= MatchHud.PayoutGrace then
			splats[key] = nil
			splatBanners(self, entry.Payout, entry.Held or {}, now)
		end
	end
end
"""),
("""	self._now += dt
	local store = self._store
	noteMatch(self, store.Match.MatchId)
""",
"""	self._now += dt
	local store = self._store
	noteMatch(self, store.Match.MatchId)
	flushSplats(self, self._now) -- (2026-11-13, audit client_ui_hud#13) a splat half left alone
"""),
("""		local finalHud = self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final"
		for _, line in lines do
			if callouts ~= nil and not (finalHud and line.Kind == "Streak") then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end
""",
"""		local finalHud = self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final"
		-- (2026-11-13, audit client_ui_hud#13) on a live HUD the server's SplatPayout decides the first splat and the streak:
		-- the client's lines meet it (meetSplat)
		local paid = serverPays(self)
		local held: { any } = {}
		for _, line in lines do
			if paid and (line.Kind == "First" or line.Kind == "Streak") then
				table.insert(held, line)
				continue
			end
			if callouts ~= nil and not (finalHud and line.Kind == "Streak") then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end
		if paid and localId ~= nil and event.KillerId == localId and event.VictimId ~= localId then
			meetSplat(self, splatKey(event.VictimId, event.ServerTime), nil, held, now)
		end
"""),
("""		if localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and (screens.CombatText ~= nil or hasCoinFeed) then""",
"""		if paid then
			-- (2026-11-13, audit client_ui_hud#13) the coins come with the server's SplatPayout (below)
		elseif localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and (screens.CombatText ~= nil or hasCoinFeed) then"""),
("""	elseif name == "MatchScoreUpdated" then
""",
"""	elseif name == "SplatPayout" then
		-- (2026-11-13, audit client_ui_hud#13) the server's payout of one splat to this player (Role "Killer", or "Assist"
		-- for each assister): the points feed, the coin feed and the killer's First Splat / streak banners, on a live HUD
		local payout = payload :: any
		if serverPays(self) and localId ~= nil and (payout.Role == "Killer" or payout.Role == "Assist") then
			local victimId = payout.VictimId :: number
			local reward = MatchHud.payoutReward(payout)
			local coinFeed = screens.GameplayNew :: any
			local hasCoinFeed = coinFeed ~= nil and type(coinFeed.OnReward) == "function"
			local ink = store:InkColor(victimId)
			if payout.Role == "Killer" then
				-- the banners when the elimination's half meets this one (either order)
				meetSplat(self, splatKey(victimId, payout.ServerTime), payout, nil, now)
				if screens.CombatText ~= nil then
					screens.CombatText:OnKill(victimId, store:Name(victimId), reward, now, ink)
				end
				if hasCoinFeed then
					coinFeed:OnReward(reward.Lines, now)
				end
				remember(self, string.format("coins:+%d", reward.Total))
			else
				if screens.CombatText ~= nil then
					screens.CombatText:OnAssist(victimId, reward, now, ink)
				end
				if hasCoinFeed then
					coinFeed:OnReward(reward.Lines, now)
				end
				remember(self, string.format("coins:+%d assist", reward.Total))
			end
		end
	elseif name == "MatchScoreUpdated" then
"""),
])
EDITS[BI] = (3139822592, [
("""	"CombatantEliminated",
	"DamageTaken",
""",
"""	"CombatantEliminated",
	"SplatPayout", -- (2026-11-13, audit client_ui_hud#13) the server's coins of a splat, to each earner
	"DamageTaken",
"""),
("""	RewardGranted = function(p)
		return num(p.Xp) ~= nil
	end,
""",
"""	RewardGranted = function(p)
		return num(p.Xp) ~= nil
	end,
	SplatPayout = function(p)
		return num(p.VictimId) ~= nil and type(p.Lines) == "table" and (p.Role == "Killer" or p.Role == "Assist")
	end,
"""),
])

SPEC = """--!strict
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
"""

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-85s %10d -> %10d  %6d -> %6d B" % (path, base_sum, h(out), len(src), len(out)))
spec = SPEC.encode("utf8")
open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud.SplatPayout.spec.lua"), "wb").write(spec)
print("SplatPayout.spec %d B %d" % (len(spec), h(spec)))
json.dump({"plan": plan, "spec": {"Name": "SplatPayout.spec", "Sum": h(spec), "Bytes": len(spec)}}, open(os.path.join(HERE, "plan_r4c.json"), "w"), indent=1)
