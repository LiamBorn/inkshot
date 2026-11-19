-- audit-hud-ui round 6 items 1-2, step B: MapVotingScreenV2.VoteCooldown (#33) + SettingsFinal.SettleDevice (#23), both
-- default false (today). Every check before any write; rollback copies (made when missing, else AfterSum moved).
local DRY = false
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.MapVotingScreenV2, Base = 4244628179, After = 3356102630, Swaps = {
	{ [==[local VoterField = require(script.Parent.Parent.Models.VoterField)
]==], [==[local VoterField = require(script.Parent.Parent.Models.VoterField)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) -- (2026-11-14, #33) RequestMapVote's rate budget
]==] },
	{ [==[	_refusedAt: number?,
	_field: VoterField.Field?,
]==], [==[	_refusedAt: number?,
	_voteTokens: number?, -- (2026-11-14, audit client_ui_hud#33) the copy of the server's vote budget (VoteCooldown)
	_voteTokensAt: number?,
	_field: VoterField.Field?,
]==] },
	{ [==[MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"
]==], [==[MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"
-- (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6) a client copy of the server's rate budget for
-- RequestMapVote (Remotes: its RateLimit, Net's RateLimiter per player; a request over it is dropped WITHOUT an answer).
-- true: a press that would change the vote with no request left in the budget does nothing (nothing sent, no sound, the
-- cards stay as they are); false (default) = today: every change press sends, the server drops the ones over its budget
MapVotingScreenV2.VoteCooldown = false
do
	local limit = ((Remotes :: any).RequestMapVote or {}).RateLimit
	MapVotingScreenV2.VoteBurst = if type(limit) == "table" and type(limit.Burst) == "number" then limit.Burst else 5
	MapVotingScreenV2.VotePerSecond = if type(limit) == "table" and type(limit.PerSecond) == "number" then limit.PerSecond else 2
end
MapVotingScreenV2.VoteMargin = 0.25 -- seconds of refill kept in hand for the trip (QuitModel.RateMargin's rule)
]==] },
	{ [==[function MapVotingScreenV2._pick(self: MapVotingScreenV2, card: Card): boolean
]==], [==[-- (2026-11-14, audit client_ui_hud#33) Spends one request of the copy of the server's RequestMapVote budget on the
-- binder's clock (QuitModel.trySpend's rule: VoteMargin s of refill kept in hand); false: the server would drop it.
local function spendVote(self: MapVotingScreenV2): boolean
	local burst, rate = MapVotingScreenV2.VoteBurst, MapVotingScreenV2.VotePerSecond
	local at = self._voteTokensAt
	local tokens = if at == nil then burst else math.min(burst, (self._voteTokens or burst) + math.max(0, self._t - at) * rate)
	if tokens + 1e-9 < 1 + MapVotingScreenV2.VoteMargin * rate then
		return false
	end
	self._voteTokens = tokens - 1
	self._voteTokensAt = self._t
	return true
end

function MapVotingScreenV2._pick(self: MapVotingScreenV2, card: Card): boolean
]==] },
	{ [==[	self:_sound(UiFx.Sounds.Confirm)
	self._pending = option.Id
]==], [==[	-- (2026-11-14, audit client_ui_hud#33) VoteCooldown: a change over the server's rate budget does nothing at all
	if MapVotingScreenV2.VoteCooldown == true and not spendVote(self) then
		return false
	end
	self:_sound(UiFx.Sounds.Confirm)
	self._pending = option.Id
]==] },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal, Base = 558203659, After = 2682798292, Swaps = {
	{ [==[local SettingsFinal = {}
]==], [==[local SettingsFinal = {}
-- (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6) a device change (mouse <-> pad) lays the rows out again.
-- true: only once the device has stayed changed for DeviceSettle s, so a flicker that ends on the same device rebuilds
-- nothing (the layout key is the same) and a real switch rebuilds once; false (default) = today: at once, every change
SettingsFinal.SettleDevice = false
SettingsFinal.DeviceSettle = 0.5
]==] },
	{ [==[	table.insert(self._connections, app.DeviceChanged:Connect(function()
		self:_relayout(false)
	end))
]==], [==[	table.insert(self._connections, app.DeviceChanged:Connect(function()
		-- (2026-11-14, audit client_ui_hud#23) SettleDevice: the layout follows once the device has settled
		if SettingsFinal.SettleDevice == true then
			self._deviceSeq = (self._deviceSeq or 0) + 1
			local seq = self._deviceSeq
			task.delay(SettingsFinal.DeviceSettle, function()
				-- the last change only, and not after Destroy (it clears the connections)
				if self._deviceSeq == seq and #self._connections > 0 then
					self:_relayout(false)
				end
			end)
			return
		end
		self:_relayout(false)
	end))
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
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] ~= nil and copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B) copy %s", r.Inst.Name, r.P.Base, r.P.After, #r.Text, if copies[r] ~= nil then "exists" else "to make"))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
local out = {}
for _, r in ready do
	local copy = copies[r]
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", r.Inst:GetFullName())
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
DevTools:SetAttribute("HudR6C", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/VoteCooldown > ", "Audit/Hud/DeviceSettle > ", "Hud/MapVotingScreenV2 > ", "Menus/SettingsFinal > ", "Menus/SettingsInMatch > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR6C", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
