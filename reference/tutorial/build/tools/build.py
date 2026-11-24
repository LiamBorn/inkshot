"""Builds the first-time tutorial's Studio scripts from code/ and the studio/ export.

  python3 -I reference/tutorial/build/tools/build.py

Writes into reference/tutorial/build/:
  before/<Name>.lua, after/<Name>.lua   the four edited scripts as in the studio/ export (2026-11-19) and with the hunks
  push_dry.lua / push.lua                new modules fetched from a local server (http://127.0.0.1:PORT/<file>, PORT at
                                         the top), the hunks embedded; dry = every check, no change
  install_dry.lua / install.lua          the same with every source embedded (no server: paste into the Command Bar or
                                         run through the Studio MCP)
  rollback_dry.lua / rollback.lua        reverse hunks + delete the new modules (refuses a module edited since the push)
  manifest.json                          what each step does, with bytes / checksums
Checksums: h = (h * 31 + byte) mod 2^32 (the house sum, tools of roblox-ui-go-live).

The edits are exact-string hunks applied to the LIVE source (each old string must occur exactly once, and the new text
must not be there yet), so unrelated live changes since the export don't block the push. Pass 1 checks everything and
compiles every resulting source with loadstring; pass 2 applies it all inside one ChangeHistory recording.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(os.path.dirname(BUILD)))
EXPORT = os.path.join(REPO, "studio")
PORT = 8897
CONTROLLERS = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers"
DATE = "2026-11-24"


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def sums(text: str):
    data = text.encode("utf-8")
    return len(data), checksum(data)


# ---------------------------------------------------------------------------------------------------------------------
# Edits to live scripts (exact-string hunks)
# ---------------------------------------------------------------------------------------------------------------------

HELD = """-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) TutorialController sets TutorialHold (a function:
-- true while the tutorial runs in this lobby); the join's Update List pop and bundle card wait while it answers true
function LobbyController.TutorialHeld(): boolean
	local hold = (LobbyController :: any).TutorialHold
	if type(hold) ~= "function" then
		return false
	end
	local ok, held = pcall(hold)
	return ok and held == true
end

"""

WEAPONS = """-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) TutorialController reads the Loadout's binder
-- (Inspect: rows, open slot, action button) to point at the Assault Rifle / Pistol / Grenade; nil while it isn't bound
function LobbyController.TutorialWeapons(): any
	return weaponsUi.Binder
end

"""

LOADING_UP = "-- (2026-10-10, loading screen) the join's loading screen is still up (revealing or not): SPAWN waits for it to go"
BUSY_OLD = "\t\t\tor LobbyController.LoadingHeld(), -- (loading screen) never under the join's loading screen"
BUSY_NEW = (
    "\t\t\tor LobbyController.LoadingHeld() -- (loading screen) never under the join's loading screen\n"
    "\t\t\tor LobbyController.TutorialHeld(), -- (2026-11-23, first-time tutorial) never while the tutorial runs"
)
CALL = "weaponsUi.Call = function(method: string, ...: any)"

SETTINGS_ANCHOR = "\t} :: { [string]: FieldSpec },\n})"
SETTINGS_NEW = (
    "\t\t-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) the tutorial's finished steps (persisted\n"
    "\t\t-- state, not a menu option): 0 = not started .. 3 = done (TutorialController, TutorialModel.Total)\n"
    "\t\tTutorialStep = { Kind = \"number\", Default = 0, Min = 0, Max = 3, Hidden = true },\n"
    + SETTINGS_ANCHOR
)

PLAYER_ANCHOR = "\n}\n\nexport type ProfileStats = {"
PLAYER_NEW = (
    "\n\tTutorialStep: number, -- (2026-11-23, first-time tutorial, additive) finished tutorial steps 0..3 (hidden, not an option)"
    + PLAYER_ANCHOR
)

SPEC_ANCHOR = '\t"TouchSensitivity",\n'
SPEC_NEW = SPEC_ANCHOR + '\t"TutorialStep", -- 2026-11-23 (additive, Hidden): the first-time tutorial\'s finished steps\n'

EDITS = [
    {
        "name": "LobbyController",
        "path": CONTROLLERS + ".LobbyController",
        "export": "StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController.module.lua",
        "why": "TutorialHeld (the join pop-ups wait while the tutorial runs) and TutorialWeapons (the Loadout binder)",
        "hunks": [
            (LOADING_UP, HELD + LOADING_UP),
            (BUSY_OLD, BUSY_NEW),
            (CALL, WEAPONS + CALL),
        ],
    },
    {
        "name": "SettingsConfig",
        "path": "game.ReplicatedStorage.Shared.Config.SettingsConfig",
        "export": "ReplicatedStorage/Shared/Config/SettingsConfig.module.lua",
        "why": "the Hidden number setting TutorialStep (0..3), saved like LastSeenUpdate",
        "hunks": [(SETTINGS_ANCHOR, SETTINGS_NEW)],
    },
    {
        "name": "Player",
        "path": "game.ReplicatedStorage.Shared.Types.Player",
        "export": "ReplicatedStorage/Shared/Types/Player.module.lua",
        "why": "PlayerSettings.TutorialStep (the type)",
        "hunks": [(PLAYER_ANCHOR, PLAYER_NEW)],
    },
    {
        "name": "InputCamera.Settings.spec",
        "path": "game.ServerStorage.Tests.InputCamera.Settings.spec",
        "export": "ServerStorage/Tests/InputCamera/Settings.spec.module.lua",
        "why": "CONTRACT_KEYS (the PlayerSettings contract, sorted) lists TutorialStep",
        "hunks": [(SPEC_ANCHOR, SPEC_NEW)],
    },
]

# ---------------------------------------------------------------------------------------------------------------------
# New scripts
# ---------------------------------------------------------------------------------------------------------------------

NEW = [
    {"file": "code/TutorialController.lua", "parent": CONTROLLERS, "name": "TutorialController",
     "attributes": {"Enabled": True, "AllowSkip": True, "Narrator": True, "PortraitImage": ""}},
    {"file": "code/TutorialModel.lua", "parent": CONTROLLERS + ".TutorialController", "name": "TutorialModel"},
    {"file": "code/TutorialView.lua", "parent": CONTROLLERS + ".TutorialController", "name": "TutorialView"},
    {"file": "code/UiHider.lua", "parent": CONTROLLERS + ".TutorialController", "name": "UiHider"},
    {"file": "code/NarratorView.lua", "parent": CONTROLLERS + ".TutorialController", "name": "NarratorView"},
    {"file": "code/specs/TutorialModel.spec.lua", "parent": "game.ServerStorage.Tests.Lobby", "name": "TutorialModel.spec"},
    {"file": "code/specs/TutorialView.spec.lua", "parent": "game.ServerStorage.Tests.Lobby", "name": "TutorialView.spec"},
    {"file": "code/specs/NarratorView.spec.lua", "parent": "game.ServerStorage.Tests.Lobby", "name": "NarratorView.spec"},
]


def apply_hunks(text: str, hunks, name: str) -> str:
    for i, (old, new) in enumerate(hunks, 1):
        count = text.count(old)
        if count != 1:
            sys.exit("%s hunk %d: the old string occurs %d times in the export" % (name, i, count))
        if new in text:
            sys.exit("%s hunk %d: already applied" % (name, i))
        text = text.replace(old, new)
    return text


def long_string(s: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in s:
        level += 1
    o, c = "[" + "=" * level + "[", "]" + "=" * level + "]"
    return o + ("\n" + s if s.startswith("\n") else s) + c


def lua_str(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


LUA_HEAD = r'''local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
-- "game.A.B.Name.spec": at each level the LONGEST run of segments that names a child wins (names with dots)
local function resolve(path: string): (Instance?, string?)
	local segs = string.split(path, ".")
	local i = if segs[1] == "game" then 2 else 1
	local cur: Instance = game
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil, table.concat(segs, ".", i)
		end
		cur = found
	end
	return cur, nil
end
local function once(src: string, s: string): (number?, number?, number)
	local a, b = string.find(src, s, 1, true)
	if a == nil then
		return nil, nil, 0
	end
	local again = string.find(src, s, b + 1, true)
	return a, b, if again ~= nil then 2 else 1
end
local function compiles(src: string, label: string)
	local fn, err = loadstring(src, label)
	assert(fn ~= nil, label .. " does not compile: " .. tostring(err))
end
'''

PUSH_BODY = r'''
-- pass 1: fetch, resolve, splice and compile everything; nothing changes yet
local creating: { [string]: boolean } = {}
for _, n in NEW do
	local src = n.Source
	if src == nil then
		src = Http:GetAsync(string.format("http://127.0.0.1:%d/%s?t=%s", PORT, n.File, tostring(os.clock())), true)
	end
	assert(#src == n.Bytes and sum(src) == n.Sum, string.format("%s: got %d / %d, expected %d / %d", n.File, #src, sum(src), n.Bytes, n.Sum))
	n.Source = src
	compiles(src, n.Name)
	local parent = resolve(n.Parent)
	if parent == nil then
		assert(creating[n.Parent], "no parent " .. n.Parent)
	else
		assert(parent:FindFirstChild(n.Name) == nil, n.Parent .. "." .. n.Name .. " already exists (pushed before? run rollback first)")
	end
	creating[n.Parent .. "." .. n.Name] = true
end
for _, e in EDITS do
	local inst = resolve(e.Path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. e.Path)
	e.Target = inst
	local src = (inst :: any).Source
	e.BeforeBytes, e.BeforeSum = #src, sum(src)
	for i, h in e.Hunks do
		local _, _, newCount = once(src, h[2])
		assert(newCount == 0, string.format("%s hunk %d is already in the live source (pushed before?)", e.Name, i))
		local a, b, count = once(src, h[1])
		assert(count == 1, string.format("%s hunk %d: its anchor occurs %d times in the live source", e.Name, i, count))
		src = string.sub(src, 1, (a :: number) - 1) .. h[2] .. string.sub(src, (b :: number) + 1)
	end
	compiles(src, e.Name)
	e.Source = src
end
local plan = {}
for _, n in NEW do
	table.insert(plan, string.format("create ModuleScript %s.%s %d / %d", n.Parent, n.Name, n.Bytes, n.Sum))
end
for _, e in EDITS do
	table.insert(plan, string.format("edit %s: %d hunk(s), %d / %d -> %d / %d", e.Path, #e.Hunks, e.BeforeBytes, e.BeforeSum, #e.Source, sum(e.Source)))
end
if DRY then
	return "DRY RUN ok, every check passed and every source compiles; would:\n" .. table.concat(plan, "\n")
end

-- pass 2: apply inside one recording (Undo takes it all back)
local rec = CHS:TryBeginRecording(RECORDING)
local ok, err = pcall(function()
	for _, n in NEW do
		local parent = resolve(n.Parent)
		assert(parent ~= nil, "no parent " .. n.Parent)
		local inst = Instance.new("ModuleScript")
		inst.Name = n.Name
		for key, value in n.Attributes do
			inst:SetAttribute(key, value)
		end
		inst.Parent = parent
		n.Target = inst
		SES:UpdateSourceAsync(inst, function()
			return n.Source
		end)
	end
	for _, e in EDITS do
		SES:UpdateSourceAsync(e.Target, function()
			return e.Source
		end)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)

-- verify (read back)
local out = {}
for _, n in NEW do
	local src = (n.Target :: any).Source
	table.insert(out, string.format("%s %d %d %s", n.Target:GetFullName(), #src, sum(src),
		if #src == n.Bytes and sum(src) == n.Sum then "match" else "MISMATCH"))
end
for _, e in EDITS do
	local src = (e.Target :: any).Source
	table.insert(out, string.format("%s %d %d (was %d %d) %s", e.Target:GetFullName(), #src, sum(src), e.BeforeBytes, e.BeforeSum,
		if src == e.Source then "match" else "MISMATCH"))
end
return table.concat(out, "\n")
'''

ROLLBACK_BODY = r'''
-- pass 1: check everything; nothing changes yet
local plan = {}
for _, n in NEW do
	local parent = resolve(n.Parent)
	local inst = if parent ~= nil then parent:FindFirstChild(n.Name) else nil
	n.Target = inst
	if inst == nil then
		table.insert(plan, "missing (skipped) " .. n.Parent .. "." .. n.Name)
	else
		local src = (inst :: any).Source
		assert(FORCE or (#src == n.Bytes and sum(src) == n.Sum),
			string.format("%s.%s changed since the push (%d / %d, pushed %d / %d): set FORCE = true to delete it anyway", n.Parent, n.Name, #src, sum(src), n.Bytes, n.Sum))
		table.insert(plan, "delete " .. inst:GetFullName())
	end
end
for _, e in EDITS do
	local inst = resolve(e.Path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. e.Path)
	e.Target = inst
	local src = (inst :: any).Source
	for i = #e.Hunks, 1, -1 do
		local h = e.Hunks[i]
		local a, b, count = once(src, h[2])
		assert(count == 1, string.format("%s hunk %d: the pushed text occurs %d times in the live source", e.Name, i, count))
		src = string.sub(src, 1, (a :: number) - 1) .. h[1] .. string.sub(src, (b :: number) + 1)
	end
	compiles(src, e.Name)
	e.Source = src
	table.insert(plan, string.format("edit %s back: %d hunk(s) -> %d / %d", e.Path, #e.Hunks, #src, sum(src)))
end
if DRY then
	return "DRY RUN ok; would:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording(RECORDING)
local ok, err = pcall(function()
	for _, e in EDITS do
		SES:UpdateSourceAsync(e.Target, function()
			return e.Source
		end)
	end
	for i = #NEW, 1, -1 do
		local inst = NEW[i].Target
		if inst ~= nil and inst.Parent ~= nil then
			inst:Destroy()
		end
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "rolled back:\n" .. table.concat(plan, "\n")
'''


def lua_edits(embed_old=True) -> str:
    rows = []
    for e in EDITS:
        hunks = ",\n".join("\t\t{ %s, %s }" % (long_string(o), long_string(n)) for o, n in e["hunks"])
        rows.append("\t{ Name = %s, Path = %s, Hunks = {\n%s\n\t} },\n" % (lua_str(e["name"]), lua_str(e["path"]), hunks))
    return "local EDITS = {\n" + "".join(rows) + "}\n"


def lua_new(sources: dict, embed: bool) -> str:
    rows = []
    for n in NEW:
        b, s = sources[n["file"]]["sums"]
        attrs = ", ".join("%s = %s" % (k, "true" if v is True else "false" if v is False else lua_str(v))
                          for k, v in n.get("attributes", {}).items())
        src = (", Source = " + long_string(sources[n["file"]]["text"])) if embed else ""
        rows.append("\t{ File = %s, Parent = %s, Name = %s, Bytes = %d, Sum = %d, Attributes = { %s }%s },\n" % (
            lua_str(n["file"]), lua_str(n["parent"]), lua_str(n["name"]), b, s, attrs, src))
    return "local NEW = {\n" + "".join(rows) + "}\n"


def header(kind: str, dry: bool, port: bool) -> str:
    lines = [
        "-- generated by reference/tutorial/build/tools/build.py (%s): the first-time tutorial, %s" % (DATE, kind),
        "-- Edit mode only. Record: reference/tutorial/build/CHANGES.md",
        "local DRY = %s" % ("true" if dry else "false"),
    ]
    if port:
        lines.append("local PORT = %d -- python3 -m http.server %d --bind 127.0.0.1 --directory reference/tutorial/build" % (PORT, PORT))
    return "\n".join(lines) + "\n"


def main():
    os.makedirs(os.path.join(BUILD, "before"), exist_ok=True)
    os.makedirs(os.path.join(BUILD, "after"), exist_ok=True)
    manifest = {"date": DATE, "export": "studio/ (2026-11-19 08:39)", "edits": [], "new": []}
    for e in EDITS:
        before = open(os.path.join(EXPORT, e["export"]), encoding="utf-8").read()
        after = apply_hunks(before, e["hunks"], e["name"])
        open(os.path.join(BUILD, "before", e["name"] + ".lua"), "w", encoding="utf-8").write(before)
        open(os.path.join(BUILD, "after", e["name"] + ".lua"), "w", encoding="utf-8").write(after)
        manifest["edits"].append({
            "name": e["name"], "path": e["path"], "why": e["why"], "hunks": len(e["hunks"]),
            "export_before": sums(before), "export_after": sums(after),
        })
    sources = {}
    for n in NEW:
        text = open(os.path.join(BUILD, n["file"]), encoding="utf-8").read()
        sources[n["file"]] = {"text": text, "sums": sums(text)}
        manifest["new"].append({"file": n["file"], "path": n["parent"] + "." + n["name"], "bytes_sum": sums(text),
                                "attributes": n.get("attributes", {})})

    def write(name: str, text: str):
        open(os.path.join(BUILD, name), "w", encoding="utf-8").write(text)
        b, s = sums(text)
        print("wrote %-18s %7d bytes  sum %d" % (name, b, s))
        manifest.setdefault("scripts", {})[name] = [b, s]

    for dry in (True, False):
        suffix = "_dry" if dry else ""
        write("push%s.lua" % suffix,
              header("push (new modules from the local server)", dry, True)
              + 'local RECORDING = "First-time tutorial"\n' + LUA_HEAD + lua_new(sources, False) + lua_edits() + PUSH_BODY)
        write("install%s.lua" % suffix,
              header("standalone install (every source embedded)", dry, False)
              + "local PORT = 0\n" + 'local RECORDING = "First-time tutorial"\n' + LUA_HEAD + lua_new(sources, True) + lua_edits() + PUSH_BODY)
        write("rollback%s.lua" % suffix,
              header("rollback", dry, False)
              + "local FORCE = false -- true: delete the new modules even if they were edited after the push\n"
              + 'local RECORDING = "First-time tutorial rollback"\n' + LUA_HEAD + lua_new(sources, False) + lua_edits() + ROLLBACK_BODY)
    json.dump(manifest, open(os.path.join(BUILD, "manifest.json"), "w"), indent=1)
    for e in manifest["edits"]:
        print("edit %-28s export %s -> %s" % (e["name"], e["export_before"], e["export_after"]))
    for n in manifest["new"]:
        print("new  %-60s %s" % (n["path"], n["bytes_sum"]))


if __name__ == "__main__":
    main()
