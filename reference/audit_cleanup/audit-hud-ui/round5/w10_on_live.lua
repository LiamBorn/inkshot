-- audit-hud-ui round 5b: R5-1 ON (GameplayHUDNew.SameGPress = true) + the GPress spec's default line. Every check before
-- any write; GameplayHUDNew's rollback copy gets the new AfterSum (the spec is mine: no copy). DRY = true: checks only.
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
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew, Base = 2847309414, After = 816128839, Copy = true, Swaps = {
	{ [==[-- key, a tap on the G slot, a click on the G hint). false (default) = today: a tap on the G slot is refused while the Ink
]==], [==[-- key, a tap on the G slot, a click on the G hint). false = the old answers: a tap on the G slot is refused while the Ink
]==] },
	{ [==[GameplayHUDNew.SameGPress = false
]==], [==[GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission
]==] },
} })
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Audit.Hud:FindFirstChild("GPress.spec"), Base = 3976515962, After = 3596262909, Copy = false, Swaps = {
	{ [==[so the G key is never refused for it. Today
-- (GameplayHUDNew.SameGPress = false, the default) a tap]==], [==[so the G key is never refused for it. Off
-- (GameplayHUDNew.SameGPress = false; on since R5-1) a tap]==] },
	{ [==[			t.expect((HudNew :: any).SameGPress).toBe(false) -- the default keeps today's answers
]==], [==[			t.expect((HudNew :: any).SameGPress).toBe(true) -- R5-1: ON since 11-13; this case pins the OFF answers
]==] },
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
local copyOf = nil
for _, r in ready do
	if r.P.Copy then
		for _, c in game.ServerStorage.AuditRollback.Hud:GetChildren() do
			if c:GetAttribute("Path") == r.Inst:GetFullName() then
				copyOf = c
			end
		end
		if copyOf == nil or copyOf:GetAttribute("AfterSum") ~= r.P.Base then
			return "REFUSED (nothing landed): GameplayHUDNew's rollback copy missing or not at the base"
		end
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B)", r.Inst.Name, r.P.Base, r.P.After, #r.Text))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
local out = {}
for _, r in ready do
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	if r.P.Copy then
		copyOf:SetAttribute("AfterSum", now)
	end
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR5C", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/GPress > ", "Hud/GameplayHUDNew > ", "Hud/FinalHud > ", "Hud/InspectPill > ", "Hud/GameplayShowcase > " } do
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
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR5C", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. "\nruns in 0.2 s"
