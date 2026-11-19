# audit-hud-ui round 5b (the lead 23:0xZ): R5-1's recommended option taken under the user's standing permission:
# GameplayHUDNew.SameGPress = true. One value line + its comment's "default" words; my own spec Audit/Hud/GPress pins the
# new default (its OFF case still runs through withSwitch(false)). Bases = the live sums after the 22:54Z landing.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

G = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew"
SPEC = "ServerStorage.Tests.Audit.Hud.GPress.spec"
EDITS = {}
EDITS[G] = (2847309414, [
("""-- key, a tap on the G slot, a click on the G hint). false (default) = today: a tap on the G slot is refused while the Ink
""",
"""-- key, a tap on the G slot, a click on the G hint). false = the old answers: a tap on the G slot is refused while the Ink
"""),
("""GameplayHUDNew.SameGPress = false
""",
"""GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission
"""),
])
EDITS[SPEC] = (3976515962, [
("""so the G key is never refused for it. Today
-- (GameplayHUDNew.SameGPress = false, the default) a tap""",
 """so the G key is never refused for it. Off
-- (GameplayHUDNew.SameGPress = false; on since R5-1) a tap"""),
("""			t.expect((HudNew :: any).SameGPress).toBe(false) -- the default keeps today's answers
""",
"""			t.expect((HudNew :: any).SameGPress).toBe(true) -- R5-1: ON since 11-13; this case pins the OFF answers
"""),
])

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src_path = os.path.join(HERE, "after", path + ".lua")
    src = open(src_path, "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, "after_b"), exist_ok=True)
    open(os.path.join(HERE, "after_b", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-50s %10d -> %10d  %6d -> %6d B" % (path[-50:], base_sum, h(out), len(src), len(out)))
json.dump({"plan": plan}, open(os.path.join(HERE, "plan_r5b.json"), "w"), indent=1)

def lb(s):
    assert "]==]" not in s
    return "[==[" + s + "]==]"
insts = {G: "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew",
         SPEC: "game.ServerStorage.Tests.Audit.Hud:FindFirstChild(\"GPress.spec\")"}
L = []
L.append("-- audit-hud-ui round 5b: R5-1 ON (GameplayHUDNew.SameGPress = true) + the GPress spec's default line. Every check before\n")
L.append("-- any write; GameplayHUDNew's rollback copy gets the new AfterSum (the spec is mine: no copy). DRY = true: checks only.\n")
L.append("local DRY = true\nlocal SES = game:GetService(\"ScriptEditorService\")\n")
L.append("local function sum(s)\n\tlocal h = 0\n\tfor i = 1, #s do\n\t\th = (h * 31 + string.byte(s, i)) % 4294967296\n\tend\n\treturn h\nend\n")
L.append("local PLAN = {}\n")
for e in plan:
    L.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Copy = %s, Swaps = {\n" % (insts[e["Path"]], e["Base"], e["After"], "true" if e["Path"] == G else "false"))
    for o, n in e["Swaps"]:
        L.append("\t{ %s, %s },\n" % (lb(o), lb(n)))
    L.append("} })\n")
L.append("""local ready = {}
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
	return "DRY ok, would land:\\n" .. table.concat(names, "\\n")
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
	DevTools:SetAttribute("HudR5C", table.concat(lines, "\\n"))
end)
return table.concat(out, "\\n") .. "\\nruns in 0.2 s"
""")
open(os.path.join(HERE, "w10_on.lua"), "w", encoding="utf8").write("".join(L))
print("w10_on.lua", os.path.getsize(os.path.join(HERE, "w10_on.lua")), "B")
