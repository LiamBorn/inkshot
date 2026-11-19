# audit-hud-ui round 8 (client_ui_hud#10): the Studio payloads that land it, in two Edit windows (each payload well under
# the size that timed out in round 7's 41 KB call: the swaps for 9 scripts are split in two).
#   w19a_live.lua: Client.UI.UiRestore (new module) + MatchHud, MatchEndShow, StageMapScreen, CombatTextScreen (plan_r8a)
#                  + ResultsScreen, JudgingMeterScreen (plan_r8b). Runs -> DevTools attribute HudR8A.
#   w19b_live.lua: SettingsFinal, SplattedScreenV2, GameplayScreen (plan_r8c) + the spec Audit/Hud/Teardown, then the runs
#                  (HudR8B): Teardown + every suite these binders have.
# Gated as before: every check (base sums, swap counts, predicted after sums, compile) before any write; rollback copies
# made when missing, else AfterSum moved. A swap is [old, new, count]: old must occur exactly count times.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

def lb(s):
    assert "]==]" not in s and "]===]" not in s
    return "[==[" + s + "]==]"

SUM = "local function sum(s)\n\tlocal h = 0\n\tfor i = 1, #s do\n\t\th = (h * 31 + string.byte(s, i)) % 4294967296\n\tend\n\treturn h\nend\n"
def inst(path):
    return "game." + path

def plan_lua(entries):
    out = ["local PLAN = {}\n"]
    for e in entries:
        out.append("table.insert(PLAN, { Inst = %s, Base = %d, After = %d, Swaps = {\n" % (inst(e["Path"]), e["Base"], e["After"]))
        for o, n, c in e["Swaps"]:
            out.append("\t{ %s, %s, %d },\n" % (lb(o), lb(n), c))
        out.append("} })\n")
    return "".join(out)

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
"""
NEWMOD = """local NEW = %(new)s
local fnNew, cerrNew = loadstring(NEW.Text, "=" .. NEW.Name)
if fnNew == nil then
	return "REFUSED (nothing landed): new module " .. NEW.Name .. " does not compile: " .. tostring(cerrNew)
end
if sum(NEW.Text) ~= NEW.Sum then
	return "REFUSED (nothing landed): new module text checksum"
end
local existingNew = NEW.Parent:FindFirstChild(NEW.Name)
if existingNew ~= nil and sum(existingNew.Source) ~= NEW.Sum then
	return "REFUSED (nothing landed): " .. NEW.Name .. " exists with other text"
end
"""
LAND = """local out = {}
%(newland)s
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
	table.insert(out, string.format("LIVE %%s %%d -> %%d%%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
"""
NEWLAND = """do
	local m = NEW.Parent:FindFirstChild(NEW.Name)
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = NEW.Name
		m.Parent = NEW.Parent
		local text = NEW.Text
		SES:UpdateSourceAsync(m, function()
			return text
		end)
	end
	table.insert(out, string.format("NEW %s %d%s", m:GetFullName(), sum(m.Source), if sum(m.Source) == NEW.Sum then "" else " MISMATCH"))
end
"""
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
				if i > 10 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\\n", " | "), 1, 360))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute(%(attr)s, table.concat(lines, "\\n"))
end)
"""
def runs(attr, filters):
    return RUNS % {"attr": '"' + attr + '"', "filters": ", ".join('"' + f + '"' for f in filters)}

def newmod(name, parent_expr, path):
    text = open(path, encoding="utf8").read()
    return NEWMOD % {"new": "{ Name = %s, Parent = %s, Sum = %d, Text = %s }" % (json.dumps(name), parent_expr, h(text.encode("utf8")), lb(text))}

a = json.load(open(os.path.join(HERE, "plan_r8a.json"))) + json.load(open(os.path.join(HERE, "plan_r8b.json")))
c = json.load(open(os.path.join(HERE, "plan_r8c.json")))

wa = ["-- audit-hud-ui round 8, window A: Client.UI.UiRestore (new) + the teardown of MatchHud, MatchEndShow, StageMapScreen,\n",
      "-- CombatTextScreen, ResultsScreen, JudgingMeterScreen (client_ui_hud#10). Gated; runs -> DevTools attribute HudR8A.\n",
      "local SES = game:GetService(\"ScriptEditorService\")\n", SUM, plan_lua(a), CHECK,
      newmod("UiRestore", "game.StarterPlayer.StarterPlayerScripts.Client.UI", os.path.join(HERE, "UiRestore.lua")),
      LAND % {"newland": NEWLAND},
      runs("HudR8A", ["Hud/HudScreens > ", "Hud/ResultsBoard > ", "Hud/ResultsColumns > ", "Hud/ResultsTimeline > ", "Hud/RoundEnd > ",
                      "MatchEnd/JudgingMeterScreen > ", "MatchEnd/MatchEndShow > ", "MatchEnd/MatchEndShowcase > ", "MatchEnd/RoundEndShow > ",
                      "Hud/HudRedesignCallouts > ", "Audit/Hud/HudLifecycle > ", "Audit/Hud/LeaveTiming > ", "Hud/DeathLeave > "]),
      "return table.concat(out, \"\\n\") .. string.format(\"\\ncopies now %d; runs in 0.2 s\", #rollback:GetChildren())\n"]
wb = ["-- audit-hud-ui round 8, window B: the teardown of SettingsFinal, SplattedScreenV2 and GameplayScreen (UiRestore, marks)\n",
      "-- + the spec Audit/Hud/Teardown (client_ui_hud#10). Gated; runs -> DevTools attribute HudR8B.\n",
      "local SES = game:GetService(\"ScriptEditorService\")\n", SUM, plan_lua(c), CHECK,
      "if game.StarterPlayer.StarterPlayerScripts.Client.UI:FindFirstChild(\"UiRestore\") == nil then\n\treturn \"REFUSED (nothing landed): window A first (no Client.UI.UiRestore)\"\nend\n",
      newmod("Teardown.spec", "game.ServerStorage.Tests.Audit.Hud", os.path.join(HERE, "Teardown.spec.lua")),
      LAND % {"newland": NEWLAND},
      runs("HudR8B", ["Audit/Hud/Teardown > ", "Menus/SettingsFinal > ", "Menus/SettingsLobby > ", "Menus/SettingsInMatch > ", "Audit/Hud/DeviceSettle > ",
                      "Audit/Hud/PhoneLayout > ", "Hud/SplattedScreenV2 > ", "Hud/SplattedScreen > ", "Hud/DeathFlow > ", "Hud/DeathLeave > ",
                      "Audit/Hud/SplattedParts > ", "Audit/Hud/LeaveTiming > ", "Hud/HudScreens > ", "Hud/FinalHud > ", "Hud/CrosshairNew > ",
                      "Hud/HudPolish > ", "CrossPlatform/TouchLayout > ", "Audit/Hud/SafeScreens > "]),
      "return table.concat(out, \"\\n\") .. string.format(\"\\ncopies now %d; runs in 0.2 s\", #rollback:GetChildren())\n"]
for name, parts in (("w19a_live.lua", wa), ("w19b_live.lua", wb)):
    text = "".join(parts)
    open(os.path.join(HERE, name), "w", encoding="utf8").write(text)
    print(name, len(text.encode("utf8")), "B")
