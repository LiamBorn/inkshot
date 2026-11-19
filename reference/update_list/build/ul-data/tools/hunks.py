#!/usr/bin/env python3
"""ul-data (Update List build, 2026-11-11): the exact-string hunks for the four live scripts this session edits.
Applies them to the exact before-copies in ../before/, writes ../code/<name> (after) and ../tools/hunks.json (each hunk's
old / new text, the script's path and before / after length + checksum = (h*31+byte) mod 2^32), and prints the table.
Every `old` must match exactly once."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def checksum(data: bytes):
    h = 0
    for c in data:
        h = (h * 31 + c) % 4294967296
    return len(data), h


SCRIPTS = [
    {
        "file": "SettingsConfig.lua",
        "path": "ReplicatedStorage.Shared.Config.SettingsConfig",
        "hunks": [
            (
                '\tevery saved profile starts in first person (CameraView, the 2026-11-03 setting, was saved as "Third" by default).\n]]\n',
                '\tevery saved profile starts in first person (CameraView, the 2026-11-03 setting, was saved as "Third" by default).\n'
                "\t(2026-11-11, Update List build, additive; reference/update_list/build/CONTRACT.md, PLAN D14 / D15) LastSeenUpdate\n"
                "\t(Hidden): the newest Update of Shared.Config.UpdateLog this player has seen. UpdateListController opens the Update\n"
                "\tList by itself once while UpdateLogModel.latest() is above it, and closing the list saves latest() into it.\n"
                "]]\n",
            ),
            (
                '\t\tAvatarRig = { Kind = "enum", Default = "R6", Values = { "R6", "R15" } },\n\t} :: { [string]: FieldSpec },\n',
                '\t\tAvatarRig = { Kind = "enum", Default = "R6", Values = { "R6", "R15" } },\n'
                "\t\t-- (2026-11-11, Update List D15) the newest UpdateLog Update this player has seen (persisted state, not a menu\n"
                "\t\t-- option): the list opens by itself while UpdateLogModel.latest() is above it (D14)\n"
                '\t\tLastSeenUpdate = { Kind = "number", Default = 0, Min = 0, Max = 1000000, Hidden = true },\n'
                "\t} :: { [string]: FieldSpec },\n",
            ),
        ],
    },
    {
        "file": "Player.lua",
        "path": "ReplicatedStorage.Shared.Types.Player",
        "hunks": [
            (
                "\t(2026-11-10) PlayerSettings MatchView (additive SettingsConfig field; reference/camera_view_setting).\n",
                "\t(2026-11-10) PlayerSettings MatchView (additive SettingsConfig field; reference/camera_view_setting).\n"
                "\t(2026-11-11) PlayerSettings LastSeenUpdate (additive Hidden SettingsConfig field; reference/update_list/build).\n",
            ),
            (
                '\tAvatarRig: "R6" | "R15", -- (2026-11-08, reference/avatar_r6) the body you wear\n',
                '\tAvatarRig: "R6" | "R15", -- (2026-11-08, reference/avatar_r6) the body you wear\n'
                "\tLastSeenUpdate: number, -- (2026-11-11, Update List, additive) the newest UpdateLog Update seen (hidden, not an option)\n",
            ),
        ],
    },
    {
        "file": "InputCamera.Settings.spec.lua",
        "path": "ServerStorage.Tests.InputCamera.Settings.spec",
        "hunks": [
            (
                '\t"InvertY",\n\t"MasterVolume",\n',
                '\t"InvertY",\n\t"LastSeenUpdate", -- 2026-11-11 (additive, Hidden): the Update List\'s seen mark\n\t"MasterVolume",\n',
            ),
            (
                '\t\t\tend).toThrow("must be a table")\n\t\tend)\n\tend)\nend\n',
                '\t\t\tend).toThrow("must be a table")\n\t\tend)\n\tend)\n'
                "\n"
                "\t-- (2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3) LastSeenUpdate: the\n"
                "\t-- newest UpdateLog Update this player has seen. A Hidden number like OnboardingDone, read with\n"
                '\t-- SettingsController:GetValue("LastSeenUpdate") and written with SettingsController:Set("LastSeenUpdate", n).\n'
                '\tt.describe("LastSeenUpdate (the Update List\'s seen mark)", function()\n'
                '\t\tt.it("is a hidden number from 0 to 1000000 that starts at 0", function()\n'
                "\t\t\tlocal field = (SettingsConfig.Fields :: any).LastSeenUpdate\n"
                "\t\t\tt.expect(field).never.toBeNil()\n"
                '\t\t\tt.expect(field.Kind).toBe("number")\n'
                "\t\t\tt.expect(field.Default).toBe(0)\n"
                "\t\t\tt.expect(field.Min).toBe(0)\n"
                "\t\t\tt.expect(field.Max).toBe(1000000)\n"
                "\t\t\tt.expect(field.Hidden).toBe(true)\n"
                "\t\t\tt.expect((SettingsSchema.defaults() :: any).LastSeenUpdate).toBe(0)\n"
                '\t\t\tt.expect(SettingsSchema.isKey("LastSeenUpdate")).toBe(true)\n'
                "\t\tend)\n"
                "\n"
                '\t\tt.it("GetValue reads 0 at first; Set stores the number, clamps it and fires Changed once per change", function()\n'
                '\t\t\tt.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(0)\n'
                "\t\t\tlocal changes: { string } = {}\n"
                "\t\t\tlocal connection = SettingsController.Changed:Connect(function(key: string, value: any)\n"
                '\t\t\t\ttable.insert(changes, key .. "=" .. tostring(value))\n'
                "\t\t\tend)\n"
                '\t\t\tSettingsController:Set("LastSeenUpdate", 5)\n'
                '\t\t\tSettingsController:Set("LastSeenUpdate", 5) -- the same value: no event\n'
                '\t\t\tSettingsController:Set("LastSeenUpdate", -3)\n'
                '\t\t\tSettingsController:Set("LastSeenUpdate", 5000000)\n'
                "\t\t\tconnection:Disconnect()\n"
                '\t\t\tt.expect(changes).toEqual({ "LastSeenUpdate=5", "LastSeenUpdate=0", "LastSeenUpdate=1000000" })\n'
                '\t\t\tt.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(1000000)\n'
                "\t\t\tt.expect((SettingsController:Get() :: any).LastSeenUpdate).toBe(1000000)\n"
                "\t\tend)\n"
                "\n"
                '\t\tt.it("Set refuses text and non-finite numbers", function()\n'
                "\t\t\tt.expect(function()\n"
                '\t\t\t\tSettingsController:Set("LastSeenUpdate", "5")\n'
                '\t\t\tend).toThrow("finite number")\n'
                "\t\t\tt.expect(function()\n"
                '\t\t\t\tSettingsController:Set("LastSeenUpdate", 0 / 0)\n'
                '\t\t\tend).toThrow("finite number")\n'
                "\t\t\tt.expect(function()\n"
                '\t\t\t\tSettingsController:Set("LastSeenUpdate", math.huge)\n'
                '\t\t\tend).toThrow("finite number")\n'
                '\t\t\tt.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(0)\n'
                "\t\tend)\n"
                "\n"
                '\t\tt.it("takes the saved mark from the profile and keeps it when a bad one arrives", function()\n'
                "\t\t\tSettingsController:ApplyProfileSettings({ LastSeenUpdate = 4 } :: any)\n"
                '\t\t\tt.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(4)\n'
                '\t\t\tSettingsController:ApplyProfileSettings({ LastSeenUpdate = "7" } :: any)\n'
                '\t\t\tt.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(4)\n'
                "\t\tend)\n"
                "\tend)\n"
                "end\n",
            ),
        ],
    },
    {
        "file": "Data.Settings.spec.lua",
        "path": "ServerStorage.Tests.Data.Settings.spec",
        "hunks": [
            (
                '\t\t\tt.expect(repaired).toEqual({ "GraphicsQuality", "InvertY", "MouseSensitivity" })\n'
                "\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n\t\tend)\n\tend)\nend\n",
                '\t\t\tt.expect(repaired).toEqual({ "GraphicsQuality", "InvertY", "MouseSensitivity" })\n'
                "\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n\t\tend)\n\tend)\n"
                "\n"
                "\t-- (2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3) LastSeenUpdate, the\n"
                "\t-- Update List's hidden seen mark, is saved by the existing RequestSaveSettings path like every SettingsConfig\n"
                "\t-- field: no profile schema bump, no new remote. A profile saved before it existed loads with 0.\n"
                '\tt.describe("LastSeenUpdate (the Update List\'s seen mark)", function()\n'
                '\t\tt.it("is 0 in new settings, which stay valid", function()\n'
                "\t\t\tt.expect((current :: any).LastSeenUpdate).toBe(0)\n"
                "\t\t\tt.expect((SettingsSchema.isValid(current))).toBe(true)\n"
                "\t\tend)\n"
                "\n"
                '\t\tt.it("RequestSaveSettings takes it alone or in a full save, clamped into 0..1000000", function()\n'
                "\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = 5 }))).toBe(true)\n"
                "\t\t\tlocal full = table.clone(current) :: any\n"
                "\t\t\tfull.LastSeenUpdate = 5\n"
                "\t\t\tt.expect((SettingsSchema.validateRequest(full))).toBe(true)\n"
                "\t\t\tlocal saved = SettingsSchema.sanitize({ LastSeenUpdate = 5 }, current) :: any\n"
                "\t\t\tt.expect(saved.LastSeenUpdate).toBe(5)\n"
                "\t\t\tt.expect(saved.FieldOfView).toBe(current.FieldOfView) -- a partial save keeps the rest\n"
                "\t\t\tt.expect((SettingsSchema.isValid(saved))).toBe(true)\n"
                "\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = -2 }, current) :: any).LastSeenUpdate).toBe(0)\n"
                "\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = 5000000 }, current) :: any).LastSeenUpdate).toBe(1000000)\n"
                "\t\tend)\n"
                "\n"
                '\t\tt.it("refuses text, booleans and non-finite numbers", function()\n'
                '\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = "5" }))).toBe(false)\n'
                "\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = true }))).toBe(false)\n"
                "\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = 0 / 0 }))).toBe(false)\n"
                '\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = "5" }, current))).toBeNil()\n'
                "\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = math.huge }, current))).toBeNil()\n"
                "\t\tend)\n"
                "\n"
                '\t\tt.it("a profile saved without it loads with 0, and a saved mark survives a reload", function()\n'
                "\t\t\tlocal old = table.clone(current) :: any\n"
                "\t\t\told.LastSeenUpdate = nil\n"
                "\t\t\tlocal settings, repaired = SettingsSchema.reconcile(old)\n"
                "\t\t\tt.expect((settings :: any).LastSeenUpdate).toBe(0)\n"
                '\t\t\tt.expect(table.find(repaired, "LastSeenUpdate")).toBeNil() -- a missing field is filled, not reported\n'
                "\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n"
                "\t\t\tlocal saved = table.clone(current) :: any\n"
                "\t\t\tsaved.LastSeenUpdate = 5\n"
                "\t\t\tlocal reloaded = SettingsSchema.reconcile(saved)\n"
                "\t\t\tt.expect((reloaded :: any).LastSeenUpdate).toBe(5)\n"
                "\t\tend)\n"
                "\tend)\n"
                "end\n",
            ),
        ],
    },
]


def main():
    report = []
    for script in SCRIPTS:
        before = open(os.path.join(ROOT, "before", script["file"]), "rb").read().decode("utf-8")
        text = before
        for old, new in script["hunks"]:
            count = text.count(old)
            assert count == 1, (script["file"], count, old[:60])
            text = text.replace(old, new)
        after = text.encode("utf-8")
        open(os.path.join(ROOT, "code", script["file"]), "wb").write(after)
        b_len, b_sum = checksum(before.encode("utf-8"))
        a_len, a_sum = checksum(after)
        script["before"] = [b_len, b_sum]
        script["after"] = [a_len, a_sum]
        report.append("%-32s %6d / %-10d -> %6d / %d" % (script["file"], b_len, b_sum, a_len, a_sum))
    json.dump(
        [{"file": s["file"], "path": s["path"], "before": s["before"], "after": s["after"], "hunks": [{"old": o, "new": n} for o, n in s["hunks"]]} for s in SCRIPTS],
        open(os.path.join(HERE, "hunks.json"), "w"),
        indent=1,
    )
    for name in ("UpdateLog.lua", "UpdateLogModel.lua", "UpdateLogModel.spec.lua"):
        n, h = checksum(open(os.path.join(ROOT, "code", name), "rb").read())
        report.append("%-32s (new)                -> %6d / %d" % (name, n, h))
    print("\n".join(report))


if __name__ == "__main__":
    main()
