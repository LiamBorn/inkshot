import json, os
H = {}
H["Store"] = [
 ("local ATTR = Keys.CombatantAttributes\n",
  "local ATTR = Keys.CombatantAttributes\n"
  "-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the equipped title on a record\n"
  "-- (\"TitleId\" until Keys.CombatantAttributes has it)\n"
  "local TITLE_ID: string = (ATTR :: any).TitleId or \"TitleId\"\n"),
 ("\tSkins: { [number]: string },\n}\n",
  "\tSkins: { [number]: string },\n"
  "\tTitleId: string, -- (titles build, 2026-10-12) the equipped title id (\"\": none); the TAB rows show it\n}\n"),
 ("\t[ATTR.Alive] = true,\n}\n",
  "\t[ATTR.Alive] = true,\n"
  "\t[TITLE_ID] = true, -- (titles build, 2026-10-12) the TAB rows show titles\n}\n"),
 ("\t\tSkins = {},\n\t}\nend\n",
  "\t\tSkins = {},\n\t\tTitleId = \"\",\n\t}\nend\n"),
 ("\tlocal slot = SLOT_WEAPON[name]\n",
  "\tif name == TITLE_ID then\n"
  "\t\treturn set(\"TitleId\", str(value) or \"\") -- (titles build, 2026-10-12)\n"
  "\tend\n"
  "\tlocal slot = SLOT_WEAPON[name]\n"),
]
H["LeaderboardScreen"] = [
 ("local Ui = require(script.Parent.Parent.Ui)\n\ntype Store = Store.Store\n",
  "local Ui = require(script.Parent.Parent.Ui)\n\n"
  "-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the rows' titles: a board from\n"
  "-- Client.Controllers.TitleController when it is there (nil: the plain names, as before)\n"
  "local function rowTitles(): any\n"
  "\tlocal controllers = script.Parent.Parent.Parent.Parent\n"
  "\tlocal module = if controllers ~= nil then controllers:FindFirstChild(\"TitleController\") else nil\n"
  "\tif module == nil or not module:IsA(\"ModuleScript\") then\n"
  "\t\treturn nil\n"
  "\tend\n"
  "\tlocal ok, board = pcall(function(): any\n"
  "\t\treturn (require :: any)(module):RowBoard()\n"
  "\tend)\n"
  "\treturn if ok then board else nil\n"
  "end\n\n"
  "type Store = Store.Store\n"),
 ("\t_destroyed: boolean,\n}\n",
  "\t_destroyed: boolean,\n"
  "\t_titles: any, -- (titles build, 2026-10-12) TitleController's RowTitles board (nil: plain names)\n}\n"),
 ("\t\t_destroyed = false,\n\t} :: Fields, LeaderboardScreen)\n",
  "\t\t_destroyed = false,\n\t\t_titles = rowTitles(),\n\t} :: Fields, LeaderboardScreen)\n"),
 ("\t\t\tframe:SetAttribute(\"You\", row.You)\n",
  "\t\t\tframe:SetAttribute(\"You\", row.You)\n"
  "\t\t\tlocal titles = self._titles\n"
  "\t\t\tif titles ~= nil then\n"
  "\t\t\t\t-- (titles build, 2026-10-12) the row's title in its name cell (TitleController.RowTitles)\n"
  "\t\t\t\tlocal entry = store:Get(row.Id)\n"
  "\t\t\t\ttitles:Restyle(row.Id, frame, if entry ~= nil then entry.TitleId else nil, row.Name, ink)\n"
  "\t\t\tend\n"),
 ("\t\t\tself._rows[id] = nil\n\t\tend\n\tend\n",
  "\t\t\tself._rows[id] = nil\n\t\tend\n\tend\n"
  "\tif self._titles ~= nil then\n"
  "\t\tself._titles:Prune(usedRows) -- (titles build, 2026-10-12)\n"
  "\tend\n"),
 ("\tself._shown = shown\n",
  "\tself._shown = shown\n"
  "\tif self._titles ~= nil then\n"
  "\t\tself._titles:SetShown(shown) -- (titles build, 2026-10-12) the rows' titles animate only while the board shows\n"
  "\tend\n"),
 ("\tself._scrollPending = false\n\tfor _, frame in self._rows do\n",
  "\tself._scrollPending = false\n"
  "\tif self._titles ~= nil then\n"
  "\t\tself._titles:Clear() -- (titles build, 2026-10-12)\n"
  "\tend\n"
  "\tfor _, frame in self._rows do\n"),
 ("\t\tCanvasY = if list ~= nil then list.CanvasPosition.Y else 0,\n\t}\n",
  "\t\tCanvasY = if list ~= nil then list.CanvasPosition.Y else 0,\n"
  "\t\tTitles = if self._titles ~= nil then self._titles:Inspect() else nil, -- (titles build, 2026-10-12)\n\t}\n"),
 ("\tself:Reset()\n\tself._destroyed = true\n",
  "\tself:Reset()\n"
  "\tif self._titles ~= nil then\n"
  "\t\tself._titles:Destroy() -- (titles build, 2026-10-12)\n"
  "\t\tself._titles = nil\n"
  "\tend\n"
  "\tself._destroyed = true\n"),
]
H["LobbyView"] = [
 ("\tDestroy: (self: View) -> (),\n}\n",
  "\tDestroy: (self: View) -> (),\n"
  "\t-- (titles build, helper B2, 2026-10-12) the pedestal puppet for TitleController's lobby title\n"
  "\tGetAvatar: (self: View) -> { Puppet: any, Form: string, Ink: Color3? }?,\n}\n"),
 ("local T = LobbyView.Tuning\n",
  "local T = LobbyView.Tuning\n\n"
  "-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the running view, for\n"
  "-- TitleController's pedestal title: LobbyView.current():GetAvatar()\n"
  "local currentView: View? = nil\n"
  "function LobbyView.current(): View?\n"
  "\treturn currentView\n"
  "end\n"),
 ("\t\tactive = true\n\t\tstartedAt = os.clock()\n",
  "\t\tactive = true\n\t\tcurrentView = self -- (titles build, 2026-10-12)\n\t\tstartedAt = os.clock()\n"),
 ("\t\tactive = false\n\t\tpointer = nil\n",
  "\t\tactive = false\n"
  "\t\tif currentView == self then\n"
  "\t\t\tcurrentView = nil -- (titles build, 2026-10-12)\n"
  "\t\tend\n"
  "\t\tpointer = nil\n"),
 ("\tfunction self.IsActive(_self: View): boolean\n",
  "\t-- (titles build, helper B2, 2026-10-12) the pedestal puppet while it shows (not hidden under a screen, not while\n"
  "\t-- the weapon showroom has the camera): the DisplayPuppet, its form (\"Squid\" in the loading pose) and the ink\n"
  "\tfunction self.GetAvatar(_self: View): { Puppet: any, Form: string, Ink: Color3? }?\n"
  "\t\tif not active or suspended or not avatarVisible or puppet == nil then\n"
  "\t\t\treturn nil\n"
  "\t\tend\n"
  "\t\treturn { Puppet = puppet, Form = if loading then \"Squid\" else \"Kid\", Ink = look.Color }\n"
  "\tend\n\n"
  "\tfunction self.IsActive(_self: View): boolean\n"),
]
base = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(base)
def cs(b):
    h=0
    for x in b: h=(h*31+x)%4294967296
    return h
out = {}
for name, hunks in H.items():
    src = open(os.path.join(root, "before", name + ".lua"), encoding="utf-8").read()
    for old, new in hunks:
        n = src.count(old)
        assert n == 1, (name, n, old[:60])
        src = src.replace(old, new)
    os.makedirs(os.path.join(root, "after"), exist_ok=True)
    open(os.path.join(root, "after", name + ".lua"), "w", encoding="utf-8").write(src)
    out[name] = [{"old_string": o, "new_string": n} for o, n in hunks]
    print(name, "after checksum", cs(src.encode("utf-8")), len(src.encode("utf-8")))
json.dump(out, open(os.path.join(base, "hunks.json"), "w"), indent=1, ensure_ascii=False)
