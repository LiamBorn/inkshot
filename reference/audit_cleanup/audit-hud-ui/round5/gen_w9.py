# audit-hud-ui round 5: Studio payloads for client_ui_hud#62 from plan_r5.json + the spec in after/.
#   w9_gpress_spec.lua  step A: create Tests.Audit.Hud["GPress.spec"] (own spec) and run it + the HUD baseline (HudR5A)
#   w9_gpress_land.lua  step B: gated swaps on GameplayHUDNew + Trythis (every check before any write), the rollback
#                       copies' AfterSum, then the same runs (HudR5B). DRY = true: every check, no write (safe to run early)
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
plan = json.load(open(os.path.join(HERE, "plan_r5.json")))
spec = open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud.GPress.spec.lua"), encoding="utf8").read()

def lb(s):
    assert "]==]" not in s
    return "[==[" + s + "]==]"

FILTERS = ["Audit/Hud/GPress > ", "Hud/GameplayHUDNew > ", "Hud/FinalHud > ", "Hud/InspectPill > ", "Hud/GameplayShowcase > "]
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
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute(%(attr)s, table.concat(lines, "\\n"))
end)
"""
def runs(attr, filters=None):
    return RUNS % {"attr": '"' + attr + '"', "filters": ", ".join('"' + f + '"' for f in (filters or FILTERS))}

SUM = """local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
"""

a = []
a.append("-- audit-hud-ui round 5, client_ui_hud#62, step A: the new spec Audit/Hud/GPress (own spec; fails before step B) and the\n")
a.append("-- HUD specs it sits beside, as the baseline. Result in DevTools attribute HudR5A.\n")
a.append(SUM)
a.append("local SRC = " + lb(spec) + "\n")
a.append("assert(sum(SRC) == %d, \"spec sum \" .. sum(SRC))\n" % plan["spec"]["Sum"])
a.append("assert(loadstring(SRC) ~= nil, \"spec does not compile\")\n")
a.append("local hud = game.ServerStorage.Tests.Audit.Hud\n")
a.append("assert(hud:FindFirstChild(\"GPress.spec\") == nil, \"GPress.spec already exists\")\n")
a.append("local spec = Instance.new(\"ModuleScript\")\nspec.Name = \"GPress.spec\"\nspec.Archivable = true\nspec.Source = SRC\nspec.Parent = hud\n")
a.append(runs("HudR5A", ["Audit/Hud/GPress > "]))
a.append("return string.format(\"SPEC %s %d B %d; runs in 0.2 s\", spec:GetFullName(), #spec.Source, sum(spec.Source))\n")
open(os.path.join(HERE, "w9_gpress_spec.lua"), "w", encoding="utf8").write("".join(a))

b = []
b.append("-- audit-hud-ui round 5, client_ui_hud#62, step B: GameplayHUDNew.SameGPress (default false = today) + PressG, and the\n")
b.append("-- G hint's way to it in Trythis. Every check before any write; the rollback copies (both exist: the first before\n")
b.append("-- stays) get the new AfterSum. DRY = true: checks only. Result in DevTools attribute HudR5B.\n")
b.append("local DRY = true\n")
b.append("local SES = game:GetService(\"ScriptEditorService\")\n")
b.append(SUM)
b.append("local S = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens\n")
b.append("local PLAN = {}\n")
insts = {
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew": "S.GameplayHUDNew",
    "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Trythis": "S.GameplayHUDNew.Trythis",
}
for e in plan["plan"]:
    b.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Swaps = {\n" % (insts[e["Path"]], e["Base"], e["After"]))
    for old, new in e["Swaps"]:
        b.append("\t{ %s, %s },\n" % (lb(old), lb(new)))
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
	if loadstring(text, "=" .. p.Inst.Name) == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile"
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
	if copies[r] == nil then
		return "REFUSED (nothing landed): no rollback copy for " .. full
	end
	if copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B)", r.Inst.Name, r.P.Base, r.P.After, #r.Text))
	end
	return "DRY ok, would land:\\n" .. table.concat(names, "\\n")
end
local out = {}
for _, r in ready do
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copies[r]:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
""")
b.append(runs("HudR5B"))
b.append("return table.concat(out, \"\\n\") .. \"\\nruns in 0.2 s\"\n")
open(os.path.join(HERE, "w9_gpress_land.lua"), "w", encoding="utf8").write("".join(b))
for n in ("w9_gpress_spec.lua", "w9_gpress_land.lua"):
    print(n, os.path.getsize(os.path.join(HERE, n)), "B")
