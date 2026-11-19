"""spec_fix2 (2026-11-18, new lobby build, after the swap's suite run)

The post-swap suites: Lobby 1267 passed / 2 failed, UIKit, Matchmaking, Settings all passed.
  1. Lobby/MatchingBar "has every part ..." expected FredokaOne on the Matching Bar texts: the swap turned them
     Luckiest Guy (TextFont "Luckiest"). The spec now expects the font the gui's TextFont names (rollback: FredokaOne).
  2. Lobby/MatchingBar "sizes the texts itself ..." expected the FredokaOne px (Figma x 1.155): with TextFont
     "Luckiest" the binder uses Figma's 60 / 30 / 40. The case now checks both looks on a clone each.
  3. Console: "Signal handler error: ...HudPolished:1744: attempt to call a nil value" = actions.Deploy() from
     LobbyHudQuests' green PLAY press: the spec's bind had no SpawnAction / Deploy. It now has the live pair
     (SpawnAction "Matchmaking" -> PLAY opens Gamemodes) and the case checks Gamemodes opened, nothing deployed.

Applies the edits to the local mirrors (code/specs/) and writes tools/spec_fix2.lua, the Studio splice: every
target is checked against its 'before' checksum, every edit must match exactly once, and it returns the new sums.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def checksum(b: bytes):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return len(b), h


EDITS = {
    "MatchingBar.spec": {
        "local": "code/specs/MatchingBar.spec.lua",
        "studio": ("Tests", "Lobby", "MatchingBar.spec"),
        "edits": [
            (
                "\t\t\t\tt.expect(label.FontFace.Family).toBe(Font.fromEnum(Enum.Font.FredokaOne).Family)\n",
                "\t\t\t\t-- (2026-11-18, the new lobby's all-Luckiest Guy round) TextFont \"Luckiest\" = Luckiest Guy; the rollback restores FredokaOne\n"
                "\t\t\t\tlocal face = if gui:GetAttribute(\"TextFont\") == \"Luckiest\" then Enum.Font.LuckiestGuy else Enum.Font.FredokaOne\n"
                "\t\t\t\tt.expect(label.FontFace.Family).toBe(Font.fromEnum(face).Family)\n",
            ),
            (
                "\t\tt.it(\"sizes the texts itself: screen px = design px x height / 1080, the outline 10 design px\", function()\n"
                "\t\t\tlocal gui = clone()\n"
                "\t\t\tlocal b = landed(gui)\n"
                "\t\t\tlocal u = unit(gui)\n"
                "\t\t\tt.expect(math.abs(find(gui, P .. \"Card.Mode\").TextSize - 69.3 * u) <= 1).toBe(true)\n"
                "\t\t\tt.expect(math.abs(find(gui, P .. \"Panel.Status\").TextSize - 34.65 * u) <= 1).toBe(true)\n"
                "\t\t\tt.expect(math.abs(find(gui, P .. \"Panel.Clock\").TextSize - 46.2 * u) <= 1).toBe(true)\n"
                "\t\t\tt.expect(find(gui, P .. \"Card.Mode.UIStroke\").Thickness).toBeCloseTo(math.max(1, 10 * u / bigOf(69.3, u)), 0.01)\n"
                "\t\t\t-- the \"1v1\" look: an opaque fill, black 52 % over the card's grey\n"
                "\t\t\tt.expect(find(gui, P .. \"Card.Mode\").TextTransparency).toBeCloseTo(0, 1e-3)\n"
                "\t\t\tt.expect(same(find(gui, P .. \"Card.Mode\").TextColor3, CARD_GREY:Lerp(Color3.new(), 0.52))).toBe(true)\n"
                "\t\t\tb:Destroy()\n"
                "\t\tend)\n",
                "\t\tt.it(\"sizes the texts itself: screen px = design px x height / 1080, the outline 10 design px (FredokaOne and Luckiest Guy)\", function()\n"
                "\t\t\t-- FredokaOne px = Figma x 1.155; Luckiest Guy (2026-11-18, the new lobby: TextFont \"Luckiest\") measures as Figma: 60 / 30 / 40\n"
                "\t\t\tfor _, lg in { true, false } do\n"
                "\t\t\t\tlocal gui = clone()\n"
                "\t\t\t\tgui:SetAttribute(\"TextFont\", if lg then \"Luckiest\" else nil)\n"
                "\t\t\t\tlocal b = landed(gui)\n"
                "\t\t\t\tlocal u = unit(gui)\n"
                "\t\t\t\tlocal modePx, statusPx, clockPx = if lg then 60 else 69.3, if lg then 30 else 34.65, if lg then 40 else 46.2\n"
                "\t\t\t\tt.expect(math.abs(find(gui, P .. \"Card.Mode\").TextSize - modePx * u) <= 1).toBe(true)\n"
                "\t\t\t\tt.expect(math.abs(find(gui, P .. \"Panel.Status\").TextSize - statusPx * u) <= 1).toBe(true)\n"
                "\t\t\t\tt.expect(math.abs(find(gui, P .. \"Panel.Clock\").TextSize - clockPx * u) <= 1).toBe(true)\n"
                "\t\t\t\tt.expect(find(gui, P .. \"Card.Mode.UIStroke\").Thickness).toBeCloseTo(math.max(1, 10 * u / bigOf(modePx, u)), 0.01)\n"
                "\t\t\t\t-- the \"1v1\" look: an opaque fill, black 52 % over the card's grey\n"
                "\t\t\t\tt.expect(find(gui, P .. \"Card.Mode\").TextTransparency).toBeCloseTo(0, 1e-3)\n"
                "\t\t\t\tt.expect(same(find(gui, P .. \"Card.Mode\").TextColor3, CARD_GREY:Lerp(Color3.new(), 0.52))).toBe(true)\n"
                "\t\t\t\tb:Destroy()\n"
                "\t\t\tend\n"
                "\t\tend)\n",
            ),
        ],
    },
    "LobbyHudQuests.spec": {
        "local": "code/specs/LobbyHudQuests.spec.lua",
        "studio": ("Tests", "Lobby", "LobbyHudQuests.spec"),
        "edits": [
            (
                "\tlocal box: { [string]: any } = { View = sampleView(), Quests = sampleQuests(), Opens = {} }\n"
                "\tlocal actions = {\n"
                "\t\tOpen = function(id: string)\n"
                "\t\t\ttable.insert(box.Opens, id)\n"
                "\t\tend,\n",
                "\tlocal box: { [string]: any } = { View = sampleView(), Quests = sampleQuests(), Opens = {}, Deploys = 0 }\n"
                "\tlocal actions = {\n"
                "\t\tOpen = function(id: string)\n"
                "\t\t\ttable.insert(box.Opens, id)\n"
                "\t\tend,\n"
                "\t\tSpawnAction = function(): string\n"
                "\t\t\treturn \"Matchmaking\" -- as the live lobby: PLAY opens the Gamemodes screen\n"
                "\t\tend,\n"
                "\t\tDeploy = function()\n"
                "\t\t\tbox.Deploys += 1\n"
                "\t\tend,\n",
            ),
            (
                "\t\t\tt.expect(lo < 0.96 and hi > 1.04).toBe(true)\n"
                "\t\t\tdone(gui, binder)\n"
                "\t\tend)\n"
                "\t\tt.it(\"the coin / gem counters",
                "\t\t\tt.expect(lo < 0.96 and hi > 1.04).toBe(true)\n"
                "\t\t\tt.expect(table.find(box.Opens, \"Gamemodes\") ~= nil).toBe(true) -- PLAY opens the Gamemodes screen\n"
                "\t\t\tt.expect(box.Deploys).toBe(0)\n"
                "\t\t\tdone(gui, binder)\n"
                "\t\tend)\n"
                "\t\tt.it(\"the coin / gem counters",
            ),
        ],
    },
}


def lua_str(s: str) -> str:
    n = 0
    while ("]" + "=" * n + "]") in s or s.endswith("]" + "=" * n):
        n += 1
    eq = "=" * n
    # a long bracket drops a first newline: none of these start with one
    assert not s.startswith("\n")
    return "[" + eq + "[" + s + "]" + eq + "]"


def main():
    targets = []
    for name, spec in EDITS.items():
        path = os.path.join(ROOT, spec["local"])
        src = open(path, "rb").read().decode("utf-8")
        before = checksum(src.encode("utf-8"))
        for old, new in spec["edits"]:
            count = src.count(old)
            if count != 1:
                sys.exit(f"{name}: an edit matches {count} times")
            src = src.replace(old, new)
        after = checksum(src.encode("utf-8"))
        open(path, "wb").write(src.encode("utf-8"))
        targets.append((name, spec, before, after))
        print(name, "before", *before, "after", *after)

    out = ["-- spec_fix2.lua (generated by tools/spec_fix2.py): splice the spec fixes into Studio, checksum-checked",
           "local SS = game:GetService(\"ServerStorage\")",
           "local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
           "local plan = {}"]
    for name, spec, before, after in targets:
        a, b, c = spec["studio"]
        edits = ", ".join("{ " + lua_str(o) + ", " + lua_str(n) + " }" for o, n in spec["edits"])
        out.append(f"table.insert(plan, {{ Name = {json.dumps(name)}, Inst = SS[{json.dumps(a)}][{json.dumps(b)}][{json.dumps(c)}], "
                   f"Before = {{ {before[0]}, {before[1]} }}, After = {{ {after[0]}, {after[1]} }}, Edits = {{ {edits} }} }})")
    out.append("""local staged, report = {}, {}
for _, p in plan do
	local src = p.Inst.Source
	if #src ~= p.Before[1] or sum(src) ~= p.Before[2] then
		return p.Name .. ": not the expected before (" .. #src .. " " .. sum(src) .. "), nothing changed"
	end
	for i, e in p.Edits do
		local at = string.find(src, e[1], 1, true)
		if at == nil or string.find(src, e[1], at + 1, true) ~= nil then
			return p.Name .. ": edit " .. i .. " does not match exactly once, nothing changed"
		end
		src = string.sub(src, 1, at - 1) .. e[2] .. string.sub(src, at + #e[1])
	end
	if #src ~= p.After[1] or sum(src) ~= p.After[2] then
		return p.Name .. ": result " .. #src .. " " .. sum(src) .. " is not the local mirror's, nothing changed"
	end
	staged[p.Inst] = src
	table.insert(report, p.Name .. " " .. #src .. " " .. sum(src) .. " match")
end
for inst, src in staged do
	inst.Source = src
end
for inst, src in staged do
	local fn, err = loadstring(inst.Source)
	table.insert(report, inst.Name .. (if fn ~= nil then " compiles" else " COMPILE ERROR " .. tostring(err)))
end
return table.concat(report, "\\n")""")
    lua = "\n".join(out) + "\n"
    open(os.path.join(HERE, "spec_fix2.lua"), "wb").write(lua.encode("utf-8"))
    print("spec_fix2.lua", *checksum(lua.encode("utf-8")))


if __name__ == "__main__":
    main()
