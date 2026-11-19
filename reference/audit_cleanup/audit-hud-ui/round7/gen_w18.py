# audit-hud-ui round 7: the Studio payload that lands it (one Edit window).
#   w18_land.lua (DRY = true: checks only) / w18_land_live.lua: gated swaps on SettingsFinal (plan_r7a: PhoneTap, PhoneEdge),
#   GameplayHUDNew + ServerStatus (plan_r7b: TopBarClear); three new specs (Audit/Hud/PhoneLayout, SafeScreens, TopBar);
#   rollback copies (made when missing, else AfterSum moved); then the runs (DevTools attribute HudR7A).
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
plan = json.load(open(os.path.join(HERE, "plan_r7a.json"))) + json.load(open(os.path.join(HERE, "plan_r7b.json")))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

def lb(s):
    assert "]==]" not in s and "]===]" not in s
    return "[==[" + s + "]==]"

SUM = "local function sum(s)\n\tlocal h = 0\n\tfor i = 1, #s do\n\t\th = (h * 31 + string.byte(s, i)) % 4294967296\n\tend\n\treturn h\nend\n"
INST = {
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal":
        "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal",
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew":
        "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew",
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus":
        "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus",
}
SPECS = [("PhoneLayout.spec", "PhoneLayout.spec.lua"), ("SafeScreens.spec", "SafeScreens.spec.lua"), ("TopBar.spec", "TopBar.spec.lua")]

out = ["-- audit-hud-ui round 7, window 3: SettingsFinal PhoneTap / PhoneEdge (#26 #46), GameplayHUDNew TopBarClear + ServerStatus\n",
       "-- offsets (#28), specs Audit/Hud/PhoneLayout, SafeScreens (#27 + meta #8 kit part), TopBar. Every switch OFF. Every\n",
       "-- check before any write; rollback copies made when missing. Runs land in DevTools attribute HudR7A.\n",
       "local DRY = true\n",
       "local SES = game:GetService(\"ScriptEditorService\")\n", SUM,
       "local PLAN = {}\n"]
for e in plan:
    out.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Swaps = {\n" % (INST[e["Path"]], e["Base"], e["After"]))
    for o, n in e["Swaps"]:
        out.append("\t{ %s, %s },\n" % (lb(o), lb(n)))
    out.append("} })\n")
out.append("local SPECS = {}\n")
for name, fname in SPECS:
    text = open(os.path.join(HERE, fname), encoding="utf8").read()
    out.append("table.insert(SPECS, { Name = %s, Sum = %d, Text = %s })\n" % (json.dumps(name), h(text.encode("utf8")), lb(text)))
out.append("""local ready = {}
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
local folder = game.ServerStorage.Tests.Audit.Hud
for _, s in SPECS do
	if sum(s.Text) ~= s.Sum then
		return "REFUSED (nothing landed): spec text " .. s.Name .. " checksum"
	end
	local fn, cerr = loadstring(s.Text, "=" .. s.Name)
	if fn == nil then
		return "REFUSED (nothing landed): spec " .. s.Name .. " does not compile: " .. tostring(cerr)
	end
	local existing = folder:FindFirstChild(s.Name)
	if existing ~= nil and sum(existing.Source) ~= s.Sum then
		return "REFUSED (nothing landed): spec " .. s.Name .. " exists with other text"
	end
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
	for _, s in SPECS do
		table.insert(names, string.format("spec %s %d (%d B) %s", s.Name, s.Sum, #s.Text, if folder:FindFirstChild(s.Name) ~= nil then "exists (same)" else "to make"))
	end
	return "DRY ok, would land:\\n" .. table.concat(names, "\\n")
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
for _, s in SPECS do
	local m = folder:FindFirstChild(s.Name)
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = s.Name
		m.Parent = folder
		local text = s.Text
		SES:UpdateSourceAsync(m, function()
			return text
		end)
	end
	table.insert(out, string.format("SPEC %s %d%s", s.Name, sum(m.Source), if sum(m.Source) == s.Sum then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR7A", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/PhoneLayout > ", "Audit/Hud/SafeScreens > ", "Audit/Hud/TopBar > ", "Audit/Hud/DeviceSettle > ", "Menus/SettingsFinal > ", "Menus/SettingsLobby > ", "Menus/SettingsInMatch > ", "Hud/GameplayHUDNew > ", "Hud/GameplayShowcase > ", "Hud/FinalHud > ", "CrossPlatform/TouchLayout > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\\n]*") or "?"))
			for i, f in run.Failures do
				if i > 8 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR7A", table.concat(lines, "\\n"))
end)
return table.concat(out, "\\n") .. string.format("\\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
""")
text = "".join(out)
open(os.path.join(HERE, "w18_land.lua"), "w", encoding="utf8").write(text)
open(os.path.join(HERE, "w18_land_live.lua"), "w", encoding="utf8").write(text.replace("local DRY = true\n", "local DRY = false\n", 1))
for n in ("w18_land.lua", "w18_land_live.lua"):
    print(n, os.path.getsize(os.path.join(HERE, n)), "B")
