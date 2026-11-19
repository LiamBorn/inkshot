-- audit-hud-ui round 4 #13 (payout half), step 2: Final.Coins zeroes the coins on their way when a payout is seen
-- (checksum-gated exact swap, rollback copy), then CoinPayout + Hud/FinalCoins; result in HudR4D.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Coins
local BASE, AFTER = 4111127110, 3714271942
local OLD = [==[	local reward = if type(store) == "table" then store.Reward else nil
	if reward ~= self._reward then
		self._reward = reward
		if reward ~= nil and self._earned > 0 then
			self._payout = { At = now, Profile = profile }
		end
	end
]==]
local NEW = [==[	local reward = if type(store) == "table" then store.Reward else nil
	if reward ~= self._reward then
		self._reward = reward
		if reward ~= nil then
			-- (2026-11-13, audit client_ui_hud#13) the payout carries every coin of the round, also the ones still flying or
			-- waiting to leave: they finish their flight but add nothing (no count on top of the profile that has them)
			for _, flying in self._flying do
				flying.Amount = 0
			end
			for _, entry in self._pending do
				entry.Amount = 0
			end
		end
		if reward ~= nil and self._earned > 0 then
			self._payout = { At = now, Profile = profile }
		end
	end
]==]
local text = inst.Source
if sum(text) ~= BASE then
	return "REFUSED: live " .. sum(text)
end
local a, b = string.find(text, OLD, 1, true)
if a == nil or string.find(text, OLD, b + 1, true) ~= nil then
	return "REFUSED: anchor not unique"
end
text = string.sub(text, 1, a - 1) .. NEW .. string.sub(text, b + 1)
if sum(text) ~= AFTER then
	return "REFUSED: draft sum " .. sum(text)
end
if loadstring(text, "=Coins") == nil then
	return "REFUSED: does not compile"
end
local rollback = game.ServerStorage.AuditRollback.Hud
local full = inst:GetFullName()
local copy = nil
for _, c in rollback:GetChildren() do
	if c:GetAttribute("Path") == full then
		copy = c
	end
end
if copy == nil then
	copy = Instance.new("ModuleScript")
	copy.Name = inst.Name .. "_before"
	copy.Archivable = true
	copy.Source = inst.Source
	copy:SetAttribute("Path", full)
	copy:SetAttribute("BeforeSum", sum(inst.Source))
	copy.Parent = rollback
end
SES:UpdateSourceAsync(inst, function()
	return text
end)
local now = sum(inst.Source)
copy:SetAttribute("AfterSum", now)
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4D", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/CoinPayout > ", "Hud/FinalCoins > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, string.match(tostring(run.Report), "^[^\n]*") or "?")
			for _, f in run.Failures do
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR4D", table.concat(lines, "\n"))
end)
return string.format("LIVE %s %d -> %d%s (copy %s, before %d); copies now %d; runs in 0.2 s", full, BASE, now, if now == AFTER then "" else " MISMATCH", copy.Name, copy:GetAttribute("BeforeSum"), #rollback:GetChildren())