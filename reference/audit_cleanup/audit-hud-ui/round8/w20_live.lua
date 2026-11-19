-- audit-hud-ui round 8, window C: the three fixes window B's runs asked for (UiRestore parent-first restore, Results'
-- UiFxScale mark, Tests.Hud.FinalHud.spec counts after both HUD binders). Gated; runs -> DevTools attribute HudR8C.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.UI.UiRestore, Base = 3068645382, After = 3065394834, Swaps = {
	{ [==[-- Destroys the marked instances, then puts the captured ones back (parent and name first, then the values).
function UiRestore.restore(snapshot: Snapshot, attribute: string?)
	if attribute ~= nil then
		for _, instance in snapshot.Root:GetDescendants() do
			if instance.Parent ~= nil and instance:GetAttribute(attribute) == true then
				instance:Destroy()
			end
		end
	end
	for _, entry in snapshot.Entries do
		local instance = entry.Instance
		if instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then
			pcall(function()
				instance.Parent = entry.Parent
			end)
		end
	end
]==], [==[-- Puts the captured instances back under their parents first (a template part a bind lifted into a part it made comes
-- out before that part goes), then destroys the marked ones, then writes the values back.
function UiRestore.restore(snapshot: Snapshot, attribute: string?)
	for _, entry in snapshot.Entries do
		local instance = entry.Instance
		if instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then
			pcall(function()
				instance.Parent = entry.Parent
			end)
		end
	end
	if attribute ~= nil then
		for _, instance in snapshot.Root:GetDescendants() do
			if instance.Parent ~= nil and instance:GetAttribute(attribute) == true then
				instance:Destroy()
			end
		end
	end
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.ResultsScreen, Base = 2000824335, After = 2085331563, Swaps = {
	{ [==[		local handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })
]==], [==[		local hadScale = lobby:FindFirstChild("UiFxScale")
		local handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })
		-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the scale UiFx adds to the button is this bind's: Destroy removes it
		local madeScale = if hadScale == nil then lobby:FindFirstChild("UiFxScale") else nil
		if madeScale ~= nil then
			mark(madeScale)
		end
]==], 1 },
} })
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Hud:FindFirstChild("FinalHud.spec"), Base = 2473840241, After = 2759651855, Swaps = {
	{ [==[			-- nothing it built is left behind
			r.Hud:Destroy()
			r.Hud = nil
			task.wait() -- Destroying handlers run deferred
			t.expect(runtimeLeft(r.Gui)).toBe(0)
]==], [==[			-- nothing it built is left behind. (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) GameplayScreen marks its
			-- own parts too (GameplayRuntime), so both HUD binders this rig bound go before the count
			r.Hud:Destroy()
			r.Hud = nil
			if r.Screen ~= nil then
				r.Screen:Destroy()
				r.Screen = nil
			end
			task.wait() -- Destroying handlers run deferred
			t.expect(runtimeLeft(r.Gui)).toBe(0)
]==], 1 },
} })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local count, from = 0, 1
		while true do
			local a, b = string.find(text, swap[1], from, true)
			if a == nil then
				break
			end
			count += 1
			from = b + 1
		end
		if count ~= swap[3] then
			return string.format("REFUSED (nothing landed): %s swap %d found %d times, expected %d", p.Inst:GetFullName(), i, count, swap[3])
		end
		local pieces, at = {}, 1
		while true do
			local a, b = string.find(text, swap[1], at, true)
			if a == nil then
				break
			end
			table.insert(pieces, string.sub(text, at, a - 1))
			table.insert(pieces, swap[2])
			at = b + 1
		end
		table.insert(pieces, string.sub(text, at))
		text = table.concat(pieces)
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
DevTools:SetAttribute("HudR8C", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/Teardown > ", "Hud/FinalHud > ", "Hud/HudScreens > ", "Hud/ResultsBoard > ", "Hud/ResultsTimeline > ", "Hud/RoundEnd > ", "Menus/SettingsFinal > ", "Menus/SettingsLobby > ", "Hud/SplattedScreenV2 > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 10 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 360))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR8C", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
