# audit-hud-ui round 6 item 0 (leave queue + LobbyBack): Studio payloads from plan_r6d.json.
#   w13_spec.lua  step A: my LeaveTiming spec -> v2 (whole-text swap, gated on 1433845710), run it (HudR6E; must fail)
#   w13_land.lua  step B: gated swaps on SplattedScreenV2 + MatchHud + RespawnFlow (copies: made when missing, else
#                 AfterSum moved), then the runs (HudR6F). DRY = true: checks only.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
plan = {e["Path"]: e for e in json.load(open(os.path.join(HERE, "plan_r6d.json")))}

def lb(s):
    assert "]==]" not in s and "]===]" not in s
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
				if i > 8 then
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

CHECK = """local ready = {}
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
"""

def plan_lua(paths, insts):
    out = ["local PLAN = {}\n"]
    for path in paths:
        e = plan[path]
        out.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Swaps = {\n" % (insts[path], e["Base"], e["After"]))
        for o, n in e["Swaps"]:
            out.append("\t{ %s, %s },\n" % (lb(o), lb(n)))
        out.append("} })\n")
    return "".join(out)

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
CARD, HUD, FLOW = U + "MatchHud.Screens.SplattedScreenV2", U + "MatchHud", U + "MatchHud.RespawnFlow"
SPEC = "ServerStorage.Tests.Audit.Hud.LeaveTiming.spec"
insts = {
    CARD: "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2",
    HUD: "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud",
    FLOW: "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.RespawnFlow",
    SPEC: "game.ServerStorage.Tests.Audit.Hud:FindFirstChild(\"LeaveTiming.spec\")",
}
SES = "local SES = game:GetService(\"ScriptEditorService\")\n"

a = ["-- audit-hud-ui round 6 item 0, step A: my spec Audit/Hud/LeaveTiming -> v2 (the leave queue + LobbyBack cases; own spec,\n",
     "-- no rollback copy) and a run of it on the old code (it must fail). Result in DevTools attribute HudR6E.\n", SES, SUM,
     plan_lua([SPEC], insts), CHECK,
     "for _, r in ready do\n\tlocal text = r.Text\n\tSES:UpdateSourceAsync(r.Inst, function()\n\t\treturn text\n\tend)\nend\n",
     runs("HudR6E", ["Audit/Hud/LeaveTiming > "]),
     "return string.format(\"SPEC v2 %d (predicted %d); runs in 0.2 s\", sum(ready[1].Inst.Source), ready[1].P.After)\n"]
open(os.path.join(HERE, "w13_spec.lua"), "w", encoding="utf8").write("".join(a))

b = ["-- audit-hud-ui round 6 item 0, step B: the leave queue + LobbyBack (SplattedScreenV2), MatchHud (LeaveLockAt, the row's\n",
     "-- reason, HoldTimer), RespawnFlow (HoldTimer). Every check before any write; rollback copies made when missing.\n",
     "local DRY = true\n", SES, SUM, plan_lua([CARD, HUD, FLOW], insts), CHECK,
     """local rollback = game.ServerStorage.AuditRollback.Hud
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
""",
     runs("HudR6F", ["Audit/Hud/LeaveTiming > ", "Hud/DeathLeave > ", "Hud/SplattedScreenV2 > ", "Hud/DeathFlow > ", "Audit/Hud/SplattedParts > ", "Audit/Hud/SplatPayout > ", "Hud/InspectPill > "]),
     "return table.concat(out, \"\\n\") .. string.format(\"\\ncopies now %d; runs in 0.2 s\", #rollback:GetChildren())\n"]
open(os.path.join(HERE, "w13_land.lua"), "w", encoding="utf8").write("".join(b))
open(os.path.join(HERE, "w13_land_live.lua"), "w", encoding="utf8").write("".join(b).replace("local DRY = true\n", "local DRY = false\n", 1))
for n in ("w13_spec.lua", "w13_land.lua", "w13_land_live.lua"):
    print(n, os.path.getsize(os.path.join(HERE, n)), "B")
