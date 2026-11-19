#!/usr/bin/env python3
"""The two existing specs that pin the old behaviour (edited from execute_luau: dotted names). before/ -> after/ + edits/."""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from cks import cks  # noqa: E402
from hunks import T  # noqa: E402

NEW_KEYS = ["ControllerDeadzone", "DamageMarkerType", "OverrideSpecial", "ReducedVignettes", "ScrollWheelEquip",
            "ShowDeathEffects", "ShowNametags", "ToggleMatchInfo"]
NOTE = "-- 2026-11-18 (additive): NewInkShot Settings"


def settings_spec(src):
    start = src.index("local CONTRACT_KEYS = {\n")
    end = src.index("\n}\n", start) + 3
    old = src[start:end]
    lines = old.split("\n")
    body = [l for l in lines[1:-2]]  # entries
    entries = []
    for l in body:
        m = re.match(r'\t"([A-Za-z]+)",', l)
        assert m, l
        entries.append((m.group(1), l))
    for k in NEW_KEYS:
        entries.append((k, f'\t"{k}", {NOTE}'))
    entries.sort(key=lambda e: e[0])
    new = "local CONTRACT_KEYS = {\n" + "\n".join(e[1] for e in entries) + "\n}\n"
    return [(old, new)]


def keybinds_spec(src):
    old = T("""        t.it("clears the spare only", function()
            local cleared, result = KeyBinds.Clear({}, "Squid", 2)
            t.expect(cleared).toEqual({ Squid = { "LeftShift" } })
            t.expect(result.Changed).toEqual({ "Squid" })
            local _, main = KeyBinds.Clear({}, "Squid", 1)
            t.expect(main.Error).toBe("MainRequired")
            local nothing = KeyBinds.Clear({}, "Reload")
            t.expect(nothing).toEqual({})
        end)
""")
    new = T("""        -- (2026-11-18, NewInkShot Settings D24: the trash) slot 1 now empties the whole row (it was "MainRequired")
        t.it("clears the spare, or with slot 1 the whole row (no key)", function()
            local cleared, result = KeyBinds.Clear({}, "Squid", 2)
            t.expect(cleared).toEqual({ Squid = { "LeftShift" } })
            t.expect(result.Changed).toEqual({ "Squid" })
            local emptied, main = KeyBinds.Clear({}, "Squid", 1)
            t.expect(main.Error).toBeNil()
            t.expect(emptied).toEqual({ Squid = {} })
            t.expect(KeyBinds.Resolve(emptied).Squid).toEqual({})
            local nothing = KeyBinds.Clear({}, "Reload")
            t.expect(nothing).toEqual({})
        end)
""")
    assert src.count(old) == 1
    return [(old, new)]


def main():
    report = []
    for name, fn in (("Tests.InputCamera.Settings.spec", settings_spec), ("Tests.InputCamera.KeyBinds.spec", keybinds_spec)):
        src = open(os.path.join(ROOT, "before", name + ".lua"), "rb").read().decode("utf-8")
        before = src.encode("utf-8")
        edits = fn(src)
        for old, new in edits:
            assert src.count(old) == 1, name
            src = src.replace(old, new)
        after = src.encode("utf-8")
        open(os.path.join(ROOT, "after", name + ".lua"), "wb").write(after)
        json.dump([{"old_string": o, "new_string": n} for o, n in edits], open(os.path.join(ROOT, "edits", name + ".json"), "w"),
                  ensure_ascii=False, indent=1)
        report.append(f"{name}\t{len(before)}\t{cks(before)}\t->\t{len(after)}\t{cks(after)}")
    print("\n".join(report))


if __name__ == "__main__":
    main()
