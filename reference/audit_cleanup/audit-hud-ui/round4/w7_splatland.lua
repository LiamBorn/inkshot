-- audit-hud-ui round 4 #13 (server values), step B: MatchHud + Bindings read SplatPayout (every check before any write;
-- rollback copies), then the new spec + the MatchHud specs that drive eliminations; result in HudR4H.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local remotes = require(game.ReplicatedStorage.Shared.Networking.Remotes)
if (remotes :: any).SplatPayout == nil then
	return "REFUSED (nothing landed): Remotes.SplatPayout is not declared yet"
end
local PLAN = {}
table.insert(PLAN, { Inst = MH, Base = 2382187764, After = 1988730972, Swaps = {
	{ [==[local function remember(self: MatchHud, entry: string)
	local history = self._history
	table.insert(history, entry)
	if #history > HISTORY_SIZE then
		table.remove(history, 1)
	end
end
]==], [==[local function remember(self: MatchHud, entry: string)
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
]==] },
	{ [==[	self._now += dt
	local store = self._store
	noteMatch(self, store.Match.MatchId)
]==], [==[	self._now += dt
	local store = self._store
	noteMatch(self, store.Match.MatchId)
	flushSplats(self, self._now) -- (2026-11-13, audit client_ui_hud#13) a splat half left alone
]==] },
	{ [==[		local finalHud = self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final"
		for _, line in lines do
			if callouts ~= nil and not (finalHud and line.Kind == "Streak") then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end
]==], [==[		local finalHud = self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final"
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
]==] },
	{ [==[		if localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and (screens.CombatText ~= nil or hasCoinFeed) then]==], [==[		if paid then
			-- (2026-11-13, audit client_ui_hud#13) the coins come with the server's SplatPayout (below)
		elseif localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and (screens.CombatText ~= nil or hasCoinFeed) then]==] },
	{ [==[	elseif name == "MatchScoreUpdated" then
]==], [==[	elseif name == "SplatPayout" then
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
]==] },
} })
table.insert(PLAN, { Inst = MH.Bindings, Base = 3139822592, After = 3996713588, Swaps = {
	{ [==[	"CombatantEliminated",
	"DamageTaken",
]==], [==[	"CombatantEliminated",
	"SplatPayout", -- (2026-11-13, audit client_ui_hud#13) the server's coins of a splat, to each earner
	"DamageTaken",
]==] },
	{ [==[	RewardGranted = function(p)
		return num(p.Xp) ~= nil
	end,
]==], [==[	RewardGranted = function(p)
		return num(p.Xp) ~= nil
	end,
	SplatPayout = function(p)
		return num(p.VictimId) ~= nil and type(p.Lines) == "table" and (p.Role == "Killer" or p.Role == "Assist")
	end,
]==] },
} })
local ready = {}
for _, p in PLAN do
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	if loadstring(text, "=" .. p.Inst.Name) == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile"
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local out = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	local copy = nil
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copy = c
		end
	end
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", full)
		copy:SetAttribute("BeforeSum", sum(r.Inst.Source))
		copy.Parent = rollback
	end
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copy:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4H", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/SplatPayout > ", "Hud/HudCues > ", "Hud/HudData > ", "Hud/DeathFlow > ", "Hud/InspectPill > " } do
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
	DevTools:SetAttribute("HudR4H", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())