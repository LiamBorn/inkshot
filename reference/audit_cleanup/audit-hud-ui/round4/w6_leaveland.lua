-- audit-hud-ui round 4: #36 (QuitModel owns the RequestLeaveMatch bucket, LobbyLeave uses it) + shared#47 client side
-- (FinalLayout's AVATAR TYPE row reads the server's CanPickR15). Every check before any write; rollback copies.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Keys = require(game.ReplicatedStorage.Shared.Types.Keys)
if type(Keys.PlayerAttributes) ~= "table" or Keys.PlayerAttributes.CanPickR15 == nil then
	return "REFUSED (nothing landed): Keys.PlayerAttributes.CanPickR15 is missing"
end
local PLAN = {}
table.insert(PLAN, { Inst = C.Menus.Model.QuitModel, Base = 435344653, After = 1614245368, Swaps = {
	{ [==[
-- Whether the player is in a match they can leave: a running match (its id and a quittable phase, as `request`) that
]==], [==[
-- (2026-11-13, audit client_ui_hud#36) The bucket's rules, ONE copy for the two buttons that send this request (this
-- module's LOBBY button and the match HUD's / death screen's LOBBY row, MatchHud/Models/LobbyLeave): a holder is any
-- table with Tokens / TokensAt (each button's state keeps its own, as before).
export type Budget = { Tokens: number, TokensAt: number? }

-- The rate budget at `now` (refilled since TokensAt, never above Burst).
function QuitModel.budgetAt(budget: Budget, now: number): number
	local at = budget.TokensAt
	if at == nil then
		return QuitModel.Burst
	end
	return math.min(QuitModel.Burst, budget.Tokens + math.max(0, now - at) * QuitModel.PerSecond)
end

-- Spends one request at `now` when the server would take it (RateMargin s of refill kept in hand for the trip); false:
-- it would be dropped unanswered (the caller refuses it "RateLimited" instead).
function QuitModel.trySpend(budget: Budget, now: number): boolean
	local tokens = QuitModel.budgetAt(budget, now)
	if tokens + 1e-9 < 1 + QuitModel.RateMargin * QuitModel.PerSecond then
		return false
	end
	budget.Tokens = tokens - 1
	budget.TokensAt = now
	return true
end

-- A request that never left this client gives its place in the budget back.
function QuitModel.refund(budget: Budget)
	budget.Tokens = math.min(QuitModel.Burst, budget.Tokens + 1)
end

-- Whether the player is in a match they can leave: a running match (its id and a quittable phase, as `request`) that
]==] },
	{ [==[
-- The rate budget at `now` (refilled since TokensAt, never above Burst).
local function tokensAt(leave: Leave, now: number): number
	local at = leave.TokensAt
	if at == nil then
		return QuitModel.Burst
	end
	return math.min(QuitModel.Burst, leave.Tokens + math.max(0, now - at) * QuitModel.PerSecond)
end

-- The request was refused (the server's reason, "Timeout", "RateLimited") or, `unsent`, never left this client (no
]==], [==[
-- The request was refused (the server's reason, "Timeout", "RateLimited") or, `unsent`, never left this client (no
]==] },
	{ [==[	if unsent and leave.Stage == "Sending" then
		leave.Tokens = math.min(QuitModel.Burst, leave.Tokens + 1)
		leave.Sent -= 1
]==], [==[	if unsent and leave.Stage == "Sending" then
		QuitModel.refund(leave) -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules
		leave.Sent -= 1
]==] },
	{ [==[	end
	local tokens = tokensAt(leave, now)
	if tokens + 1e-9 < 1 + QuitModel.RateMargin * QuitModel.PerSecond then
		QuitModel.refuseLeave(leave, "RateLimited", now)
]==], [==[	end
	if not QuitModel.trySpend(leave, now) then -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules
		QuitModel.refuseLeave(leave, "RateLimited", now)
]==] },
	{ [==[	end
	leave.Tokens = tokens - 1
	leave.TokensAt = now
	leave.Stage = "Sending"
]==], [==[	end
	leave.Stage = "Sending"
]==] },
} })
table.insert(PLAN, { Inst = C.MatchHud.Models.LobbyLeave, Base = 2138916268, After = 3625644646, Swaps = {
	{ [==[]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)

]==], [==[]]

]==] },
	{ [==[
-- (2026-10-11) A copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per player: Burst requests,
-- refilling PerSecond): the row spends from it so it never sends a request the server would drop unanswered.
-- Margin: seconds of refill kept in hand for the trip to the server (a later request may arrive sooner).
local definition = (Remotes :: any).RequestLeaveMatch
local limit = if definition ~= nil then definition.RateLimit else nil
LobbyLeave.Burst = if limit ~= nil then limit.Burst :: number else 2
LobbyLeave.PerSecond = if limit ~= nil then limit.PerSecond :: number else 0.2
LobbyLeave.Margin = 0.25

]==], [==[
-- (2026-10-11) The row spends from a copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per
-- player: Burst requests, refilling PerSecond), so it never sends a request the server would drop unanswered; Margin:
-- seconds of refill kept in hand for the trip. (2026-11-13, audit client_ui_hud#36) ONE copy of that budget's numbers
-- and rules: QuitModel's (read from the Remotes declaration; budgetAt / trySpend / refund), as the Settings LOBBY
-- button uses them. These are its numbers.
LobbyLeave.Burst = QuitModel.Burst
LobbyLeave.PerSecond = QuitModel.PerSecond
LobbyLeave.Margin = QuitModel.RateMargin

]==] },
	{ [==[	self.Until = now + LobbyLeave.RefusedHold
end

-- The rate budget at `now` (refilled since TokensAt, never above Burst).
local function tokensAt(self: Model, now: number): number
	local at = self.TokensAt
	if at == nil then
		return LobbyLeave.Burst
	end
	return math.min(LobbyLeave.Burst, self.Tokens + math.max(0, now - at) * LobbyLeave.PerSecond)
end
]==], [==[	self.Until = now + LobbyLeave.RefusedHold
end
]==] },
	{ [==[	end
	local tokens = tokensAt(self, now)
	if tokens + 1e-9 < 1 + LobbyLeave.Margin * LobbyLeave.PerSecond then
		refuse(self, "RateLimited", now) -- the server would drop it unanswered
]==], [==[	end
	if not QuitModel.trySpend(self, now) then -- (2026-11-13, audit client_ui_hud#36) QuitModel's bucket rules
		refuse(self, "RateLimited", now) -- the server would drop it unanswered
]==] },
	{ [==[	end
	self.Tokens = tokens - 1
	self.TokensAt = now
	self.Stage = "Sending"
]==], [==[	end
	self.Stage = "Sending"
]==] },
} })
table.insert(PLAN, { Inst = C.Menus.Model.FinalLayout, Base = 2633557442, After = 1595043086, Swaps = {
	{ [==[local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (2026-11-06) ForceInMatch
local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice) -- (2026-11-08) AVATAR TYPE row

]==], [==[local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (2026-11-06) ForceInMatch
local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-11-13, audit shared#47) the AVATAR TYPE row's yes / no

]==] },
	{ [==[
-- (2026-11-08) The AVATAR TYPE row is only for players who may pick R15 (AvatarConfig.Rig.R15Access).
local function rigRowAllowed(): boolean
]==], [==[
-- (2026-11-08) The AVATAR TYPE row is only for players who may pick R15. (2026-11-13, audit shared#47) The server
-- decides (AvatarService: RigChoice with its server-only list, again on every IsAdmin change) and replicates a yes / no.
local function rigRowAllowed(): boolean
]==] },
	{ [==[	local player = Players.LocalPlayer
	local isAdmin = player ~= nil and player:GetAttribute("IsAdmin") == true
	return RigChoice.canPickR15(if player ~= nil then player.UserId else 0, isAdmin)
end
]==], [==[	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.CanPickR15) == true
end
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
DevTools:SetAttribute("HudR4F", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/LeaveBudget > ", "Menus/QuitMatch > ", "Menus/SettingsLobby > ", "MatchEnd/MatchServerLobbyKey > ", "Hud/LobbyLeave > ", "Menus/SettingsFinal > " } do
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
	DevTools:SetAttribute("HudR4F", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())