# audit-hud-ui round 6 items 1-2: Studio payloads from plan_r6.json + the two specs in after/.
#   w12_specs.lua  step A: create Tests.Audit.Hud VoteCooldown.spec + DeviceSettle.spec (own specs) and run them (HudR6B)
#   w12_land.lua   step B: gated swaps on MapVotingScreenV2 + SettingsFinal (every check before any write; a rollback copy
#                  made for a script without one, else its AfterSum moved), then the runs (HudR6C). DRY = true: checks only.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
plan = json.load(open(os.path.join(HERE, "plan_r6.json")))

def lb(s):
    assert "]==]" not in s
    return "[==[" + s + "]==]"

SUM = "local function sum(s)\n\tlocal h = 0\n\tfor i = 1, #s do\n\t\th = (h * 31 + string.byte(s, i)) % 4294967296\n\tend\n\treturn h\nend\n"
RUNS = """local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute(%(attr)s, "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { %(filters)s } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\\n]*") or "?"))
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute(%(attr)s, table.concat(lines, "\\n"))
end)
"""
def runs(attr, filters):
    return RUNS % {"attr": '"' + attr + '"', "filters": ", ".join('"' + f + '"' for f in filters)}

# step A: the two specs
a = ["-- audit-hud-ui round 6 items 1-2, step A: the new specs Audit/Hud/VoteCooldown (#33) and Audit/Hud/DeviceSettle (#23)\n",
     "-- (own specs; both must fail before step B). Result in DevTools attribute HudR6B.\n", SUM,
     "local hud = game.ServerStorage.Tests.Audit.Hud\nlocal made = {}\n"]
for name, meta in plan["specs"].items():
    text = open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud." + name + ".lua"), encoding="utf8").read()
    a.append("do\n\tlocal SRC = " + lb(text) + "\n")
    a.append("\tassert(sum(SRC) == %d, \"%s sum \" .. sum(SRC))\n" % (meta["Sum"], name))
    a.append("\tlocal fn, err = loadstring(SRC)\n\tassert(fn ~= nil, \"%s does not compile: \" .. tostring(err))\n" % name)
    a.append("\tassert(hud:FindFirstChild(\"%s\") == nil, \"%s already exists\")\n" % (name, name))
    a.append("\ttable.insert(made, { Name = \"%s\", Source = SRC })\nend\n" % name)
a.append("for _, m in made do\n\tlocal spec = Instance.new(\"ModuleScript\")\n\tspec.Name = m.Name\n\tspec.Archivable = true\n\tspec.Source = m.Source\n\tspec.Parent = hud\nend\n")
a.append(runs("HudR6B", ["Audit/Hud/VoteCooldown > ", "Audit/Hud/DeviceSettle > "]))
a.append("return \"SPECS made: \" .. #made .. \"; runs in 0.2 s\"\n")
open(os.path.join(HERE, "w12_specs.lua"), "w", encoding="utf8").write("".join(a))

# step B: the swaps
insts = {
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.MapVotingScreenV2": "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.MapVotingScreenV2",
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal": "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal",
}
b = ["-- audit-hud-ui round 6 items 1-2, step B: MapVotingScreenV2.VoteCooldown (#33) + SettingsFinal.SettleDevice (#23), both\n",
     "-- default false (today). Every check before any write; rollback copies (made when missing, else AfterSum moved).\n",
     "local DRY = true\nlocal SES = game:GetService(\"ScriptEditorService\")\n", SUM, "local PLAN = {}\n"]
for e in plan["plan"]:
    b.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Swaps = {\n" % (insts[e["Path"]], e["Base"], e["After"]))
    for o, n in e["Swaps"]:
        b.append("\t{ %s, %s },\n" % (lb(o), lb(n)))
    b.append("} })\n")
b.append("""local ready = {}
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
""")
b.append(runs("HudR6C", ["Audit/Hud/VoteCooldown > ", "Audit/Hud/DeviceSettle > ", "Hud/MapVotingScreenV2 > ", "Menus/SettingsFinal > ", "Menus/SettingsInMatch > "]))
b.append("return table.concat(out, \"\\n\") .. string.format(\"\\ncopies now %d; runs in 0.2 s\", #rollback:GetChildren())\n")
open(os.path.join(HERE, "w12_land.lua"), "w", encoding="utf8").write("".join(b))
for n in ("w12_specs.lua", "w12_land.lua"):
    print(n, os.path.getsize(os.path.join(HERE, n)), "B")
