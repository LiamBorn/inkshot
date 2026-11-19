# Builds the patched sources from orig/ (exact copies of the live scripts):
#   fix/MatchHud.lua, fix/UiScreens.lua              the fix (2026-10-08 boot race)
#   instr/MatchHud_orig.lua, instr/UiScreens_orig.lua  orig + temporary instrumentation (playtest A)
#   instr/MatchHud_fix.lua,  instr/UiScreens_fix.lua   fix + temporary instrumentation (playtest B)
# Every replacement must match exactly once.
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def sub(src, old, new, count=1):
    n = src.count(old)
    if n != count:
        sys.exit("anchor matched %d time(s), expected %d:\n%s" % (n, count, old))
    return src.replace(old, new)


def read(rel):
    with open(os.path.join(HERE, rel), encoding="utf-8", newline="") as f:
        return f.read()


def write(rel, text):
    path = os.path.join(HERE, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(text)


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h


# ------------------------------------------------------------------------------------------------
# MatchHud fix
# ------------------------------------------------------------------------------------------------

def fix_matchhud(src):
    src = sub(src,
        "\tglow in the middle (GooWipe.CoverLead before the timer's respawn), then a glowing hole opens onto the spawn.\n",
        "\tglow in the middle (GooWipe.CoverLead before the timer's respawn), then a glowing hole opens onto the spawn.\n"
        "\t(2026-10-08) A screen that UiScreens has not bound when its wait runs out (a slow client boot once bound the\n"
        "\tdesigner screens ~55 s in, after the death screen's 40 s wait: it stayed off for the whole session) binds as\n"
        "\tsoon as UiScreens has it (UiScreens.Bound / Ready, :_bindLate); a death screen bound during a splat shows that\n"
        "\tdeath. Only a UiScreens that finished without the screen turns that part of the HUD off.\n")
    src = sub(src,
        "type Device = KeyHints.Device\n",
        "type Device = KeyHints.Device\n"
        "-- (2026-10-08) a screen whose wait ran out before UiScreens bound it (MatchHud._bindLate binds it later)\n"
        "type LateScreen = { Name: string, Bind: (gui: ScreenGui) -> () }\n")
    src = sub(src,
        "\t_splatMapHidden: boolean, -- the death screen is hidden because the stage map is open\n",
        "\t_splatMapHidden: boolean, -- the death screen is hidden because the stage map is open\n"
        "\t_deathEvent: CombatTypes.EliminationEvent?, -- (2026-10-08) the elimination of the current death (late binding)\n"
        "\t_lateScreens: { LateScreen }, -- (2026-10-08) screens not bound yet (a slow boot): bound when UiScreens has them\n"
        "\t_lateConnections: { any }, -- UiScreens.Bound / Ready while screens are late\n")
    src = sub(src,
        "\t\t_splatMapHidden = false,\n",
        "\t\t_splatMapHidden = false,\n"
        "\t\t_deathEvent = nil,\n"
        "\t\t_lateScreens = {},\n"
        "\t\t_lateConnections = {},\n")
    # SetSource: a death of the old source is over
    src = sub(src,
        "\tself._localAlive = nil\n\tself._lastDeath = nil\n\tself._dismissedResults = nil\n",
        "\tself._localAlive = nil\n\tself._lastDeath = nil\n\tself._deathEvent = nil\n\tself._dismissedResults = nil\n")
    # _bindScreens: a screen that is not bound yet waits for UiScreens instead of switching its part off
    src = sub(src,
        "\tlocal function try(name: string, build: (gui: ScreenGui) -> ())\n"
        "\t\tlocal gui = wait(name)\n"
        "\t\tif gui == nil or self._destroyed then\n"
        "\t\t\tif gui == nil then\n"
        "\t\t\t\twarn(\"[MatchHud] \" .. name .. \" is not available; that part of the HUD is off\")\n"
        "\t\t\tend\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal ok, err = pcall(function(): string?\n"
        "\t\t\tbuild(gui :: ScreenGui)\n"
        "\t\t\treturn nil\n"
        "\t\tend)\n"
        "\t\tif not ok then\n"
        "\t\t\twarn(string.format(\"[MatchHud] binding %s failed: %s\", name, tostring(err)))\n"
        "\t\tend\n"
        "\tend\n",
        "\tlocal function bind(name: string, gui: ScreenGui, build: (gui: ScreenGui) -> ())\n"
        "\t\tlocal ok, err = pcall(function(): string?\n"
        "\t\t\tbuild(gui)\n"
        "\t\t\treturn nil\n"
        "\t\tend)\n"
        "\t\tif ok then\n"
        "\t\t\tremember(self, \"bind:\" .. name)\n"
        "\t\telse\n"
        "\t\t\twarn(string.format(\"[MatchHud] binding %s failed: %s\", name, tostring(err)))\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal function try(name: string, build: (gui: ScreenGui) -> ())\n"
        "\t\tlocal gui = wait(name)\n"
        "\t\tif self._destroyed then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tif gui == nil then\n"
        "\t\t\t-- (2026-10-08) not bound yet (UiScreens may still be binding: a slow boot): it binds when UiScreens has it\n"
        "\t\t\t-- (:_bindLate after this pass); the screens after it keep their order\n"
        "\t\t\ttable.insert(self._lateScreens, {\n"
        "\t\t\t\tName = name,\n"
        "\t\t\t\tBind = function(late: ScreenGui)\n"
        "\t\t\t\t\tbind(name, late, build)\n"
        "\t\t\t\tend,\n"
        "\t\t\t})\n"
        "\t\t\tremember(self, \"late:\" .. name)\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tbind(name, gui, build)\n"
        "\tend\n")
    src = sub(src,
        "\tself._ready = true\n\tremember(self, \"screens:ready\")\nend\n",
        "\tself._ready = true\n\tremember(self, \"screens:ready\")\n"
        "\tif #self._lateScreens > 0 then\n"
        "\t\tself:_watchLate()\n"
        "\tend\n"
        "end\n")
    # showDeath: remember the elimination of the current death
    src = sub(src,
        "\tif fresh then\n"
        "\t\tflow:Died(self._now, entry ~= nil and not entry.Alive)\n"
        "\t\tself._deadRoot = localRoot()\n"
        "\tend\n",
        "\tif fresh then\n"
        "\t\tflow:Died(self._now, entry ~= nil and not entry.Alive)\n"
        "\t\tself._deadRoot = localRoot()\n"
        "\t\tself._deathEvent = event\n"
        "\telseif event ~= nil then\n"
        "\t\tself._deathEvent = event -- (2026-10-08) the message came after the record (late binding shows it)\n"
        "\tend\n")
    # late binding, after the death flow helpers
    src = sub(src,
        "\tself._instant[SCREENS.CombatTextScreen] = true\n"
        "\tremember(self, \"respawn\")\n"
        "end\n",
        "\tself._instant[SCREENS.CombatTextScreen] = true\n"
        "\tremember(self, \"respawn\")\n"
        "end\n"
        "\n"
        "-- (2026-10-08) A death screen bound during a splat (a slow boot) shows that death: the splat came before there\n"
        "-- was a screen to show it on.\n"
        "local function catchUpDeath(self: MatchHud)\n"
        "\tlocal splatted = self._screens.Splatted\n"
        "\tif splatted == nil or splatted:IsShowing() or self._respawn:GetPhase() ~= \"Dead\" then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal info = deathInfo(self, self._deathEvent)\n"
        "\tself._deathRespawnAt = info.RespawnAt\n"
        "\tsplatted:Show(info, self._now)\n"
        "\tremember(self, \"death:late:\" .. (info.KillerName or \"?\"))\n"
        "end\n"
        "\n"
        "--[[\n"
        "\t(2026-10-08) Binds the screens whose wait in _bindScreens ran out, once UiScreens has them (a slow client boot\n"
        "\tbound the designer screens ~55 s in, after the death screen's 40 s wait). Called after the first pass and on\n"
        "\tUiScreens.Bound / Ready; a UiScreens that is ready without a screen turns that part of the HUD off.\n"
        "]]\n"
        "function MatchHud._bindLate(self: MatchHud)\n"
        "\tlocal ui = self._options.UiScreens\n"
        "\tlocal late = self._lateScreens\n"
        "\tif ui == nil or self._destroyed or #late == 0 then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal okReady, isReady = pcall(function(): any\n"
        "\t\treturn ui:IsReady()\n"
        "\tend)\n"
        "\tlocal ready = okReady and isReady == true\n"
        "\tlocal index = 1\n"
        "\twhile index <= #late do\n"
        "\t\tlocal screen = late[index]\n"
        "\t\tlocal ok, found = pcall(function(): any\n"
        "\t\t\treturn ui:Get(screen.Name)\n"
        "\t\tend)\n"
        "\t\tif ok and typeof(found) == \"Instance\" and found:IsA(\"ScreenGui\") then\n"
        "\t\t\ttable.remove(late, index)\n"
        "\t\t\tscreen.Bind(found)\n"
        "\t\t\tif screen.Name == SCREENS.SplattedScreen then\n"
        "\t\t\t\tcatchUpDeath(self)\n"
        "\t\t\tend\n"
        "\t\telseif ready then\n"
        "\t\t\ttable.remove(late, index)\n"
        "\t\t\twarn(\"[MatchHud] \" .. screen.Name .. \" is not available; that part of the HUD is off\")\n"
        "\t\telse\n"
        "\t\t\tindex += 1\n"
        "\t\tend\n"
        "\tend\n"
        "\tif #late == 0 then\n"
        "\t\tfor _, connection in self._lateConnections do\n"
        "\t\t\tconnection:Disconnect()\n"
        "\t\tend\n"
        "\t\ttable.clear(self._lateConnections)\n"
        "\tend\n"
        "end\n"
        "\n"
        "-- (2026-10-08) The late screens bind on UiScreens.Bound (one screen bound) and Ready (all bound), or now.\n"
        "function MatchHud._watchLate(self: MatchHud)\n"
        "\tlocal ui = self._options.UiScreens\n"
        "\tfor _, key in { \"Bound\", \"Ready\" } do\n"
        "\t\tlocal signal = ui[key]\n"
        "\t\tif type(signal) == \"table\" and type(signal.Connect) == \"function\" then\n"
        "\t\t\ttable.insert(self._lateConnections, signal:Connect(function()\n"
        "\t\t\t\tself:_bindLate()\n"
        "\t\t\tend))\n"
        "\t\tend\n"
        "\tend\n"
        "\tself:_bindLate()\n"
        "\tfor _, screen in self._lateScreens do\n"
        "\t\twarn(\"[MatchHud] \" .. screen.Name .. \" is not bound yet (UiScreens is still binding); it binds when it appears\")\n"
        "\tend\n"
        "end\n")
    # Inspect: the late screens
    src = sub(src,
        "\tlocal store = self._store\n\tlocal splatted = screens.Splatted\n\treturn {\n\t\tReady = self._ready,\n",
        "\tlocal store = self._store\n\tlocal splatted = screens.Splatted\n"
        "\tlocal late: { string } = {}\n"
        "\tfor _, screen in self._lateScreens do\n"
        "\t\ttable.insert(late, screen.Name)\n"
        "\tend\n"
        "\treturn {\n\t\tReady = self._ready,\n"
        "\t\tLateScreens = late, -- (2026-10-08) screens waiting for UiScreens to bind them\n")
    # Destroy
    src = sub(src,
        "\tself._destroyed = true\n"
        "\tfor _, connection in self._connections do\n"
        "\t\tconnection:Disconnect()\n"
        "\tend\n"
        "\ttable.clear(self._connections)\n",
        "\tself._destroyed = true\n"
        "\tfor _, connection in self._connections do\n"
        "\t\tconnection:Disconnect()\n"
        "\tend\n"
        "\ttable.clear(self._connections)\n"
        "\tfor _, connection in self._lateConnections do\n"
        "\t\tconnection:Disconnect()\n"
        "\tend\n"
        "\ttable.clear(self._lateConnections)\n"
        "\ttable.clear(self._lateScreens)\n")
    return src


# ------------------------------------------------------------------------------------------------
# UiScreens fix: Bound signal, bind duration in the log line
# ------------------------------------------------------------------------------------------------

def fix_uiscreens(src):
    src = sub(src,
        "\t  UiScreens.Ready: Signal<()>   UiScreens.Shown: Signal<(name)>   UiScreens.Hidden: Signal<(name)>\n",
        "\t  UiScreens.Ready: Signal<()>   UiScreens.Shown: Signal<(name)>   UiScreens.Hidden: Signal<(name)>\n"
        "\t  (2026-10-08) UiScreens.Bound: Signal<(name)>  one screen was bound (before Ready): late waiters (MatchHud)\n")
    src = sub(src,
        "\tReady = Signal.new() :: Signal<()>,\n",
        "\tReady = Signal.new() :: Signal<()>,\n"
        "\tBound = Signal.new() :: Signal<string>, -- (2026-10-08) one screen bound (fires before Ready)\n")
    src = sub(src,
        "local function build()\n\tlocal player = Players.LocalPlayer\n",
        "local function build()\n\tlocal started = os.clock()\n\tlocal player = Players.LocalPlayer\n")
    src = sub(src,
        "\t\t\t\tentries[name] = result\n\t\t\t\ttable.insert(names, name)\n",
        "\t\t\t\tentries[name] = result\n\t\t\t\ttable.insert(names, name)\n\t\t\t\tUiScreens.Bound:Fire(name)\n")
    src = sub(src,
        "\tlog:Info(\"bound %d designer screen(s) from %s\", #names, tostring(source))\n",
        "\t-- (2026-10-08) the time it took: a slow client boot once took ~55 s (waits on the screens can run out)\n"
        "\tlog:Info(\"bound %d designer screen(s) from %s in %.1f s\", #names, tostring(source), os.clock() - started)\n")
    return src


# ------------------------------------------------------------------------------------------------
# Temporary instrumentation (playtests A / B only; never left in the place)
# ------------------------------------------------------------------------------------------------

def instr_uiscreens(src):
    src = sub(src,
        "local devSplatter: InkSplatter.Handle? = nil\n",
        "local devSplatter: InkSplatter.Handle? = nil\n"
        "-- DBG (temporary, reference/splatted_bootrace): a timeline on LocalPlayer.DbgUiLog (os.clock); SplattedScreen is\n"
        "-- bound last, after LocalPlayer.DbgRelease = true (or 150 s): a slow boot's late SplattedScreen on purpose\n"
        "local dbgBuilds = 0\n"
        "local function dbg(line: string)\n"
        "\tlocal player = Players.LocalPlayer\n"
        "\tif player == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal old = player:GetAttribute(\"DbgUiLog\")\n"
        "\tplayer:SetAttribute(\"DbgUiLog\", (if type(old) == \"string\" then old .. \"\\n\" else \"\") .. string.format(\"%.2f %s\", os.clock(), line))\n"
        "end\n")
    src = sub(src,
        "\tfor _, template in templates do\n"
        "\t\tlocal name = template.Name\n"
        "\t\tif entries[name] == nil then\n",
        "\tdbgBuilds += 1\n"
        "\tdbg(string.format(\"build #%d: %d templates from %s, ready=%s, entries=%d\", dbgBuilds, #templates, tostring(from), tostring(ready), #names))\n"
        "\tlocal held: ScreenGui? = nil\n"
        "\tfor _, template in templates do\n"
        "\t\tlocal name = template.Name\n"
        "\t\tif name == \"SplattedScreen\" and held == nil then\n"
        "\t\t\theld = template\n"
        "\t\t\tdbg(\"holding SplattedScreen until LocalPlayer.DbgRelease\")\n"
        "\t\t\tcontinue\n"
        "\t\tend\n"
        "\t\tif entries[name] == nil then\n")
    src = sub(src,
        "\t\t\t\ttable.insert(names, name)\n",
        "\t\t\t\ttable.insert(names, name)\n"
        "\t\t\t\tdbg(\"bound \" .. name .. \" (#\" .. #names .. \")\")\n")
    src = sub(src,
        "\tlocal splatter = entries[Keys.UiScreens.InkSplatterScreen]\n",
        "\tif held ~= nil then\n"
        "\t\tlocal holdStart = os.clock()\n"
        "\t\twhile (player :: Player):GetAttribute(\"DbgRelease\") ~= true and os.clock() - holdStart < 150 do\n"
        "\t\t\ttask.wait(0.1)\n"
        "\t\tend\n"
        "\t\tlocal heldGui = held :: ScreenGui\n"
        "\t\tlocal ok, result = pcall(bindScreen, heldGui.Name, heldGui, playerGui)\n"
        "\t\tif ok then\n"
        "\t\t\tentries[heldGui.Name] = result\n"
        "\t\t\ttable.insert(names, heldGui.Name)\n"
        "\t\t\tlocal bound = (UiScreens :: any).Bound\n"
        "\t\t\tif bound ~= nil then\n"
        "\t\t\t\tbound:Fire(heldGui.Name)\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tdbg(\"bound held SplattedScreen: ok=\" .. tostring(ok) .. \" (#\" .. #names .. \")\")\n"
        "\tend\n"
        "\tlocal splatter = entries[Keys.UiScreens.InkSplatterScreen]\n")
    src = sub(src,
        "\tready = true\n",
        "\tready = true\n"
        "\tdbg(\"ready = true (\" .. #names .. \" entries)\")\n")
    src = sub(src,
        "\tlocal deadline = os.clock() + (timeout or 30)\n"
        "\twhile entries[name] == nil and os.clock() < deadline do\n"
        "\t\tif ready then\n"
        "\t\t\treturn nil -- bound everything: this screen does not exist\n"
        "\t\tend\n"
        "\t\ttask.wait(0.1)\n"
        "\tend\n"
        "\treturn UiScreens:Get(name)\n",
        "\tlocal deadline = os.clock() + (timeout or 30)\n"
        "\tdbg(string.format(\"WaitFor(%s, %s) in: ready=%s entry=%s\", name, tostring(timeout), tostring(ready), tostring(entries[name] ~= nil)))\n"
        "\twhile entries[name] == nil and os.clock() < deadline do\n"
        "\t\tif ready then\n"
        "\t\t\tdbg(string.format(\"WaitFor(%s) -> nil: ready without the entry\", name))\n"
        "\t\t\treturn nil -- bound everything: this screen does not exist\n"
        "\t\tend\n"
        "\t\ttask.wait(0.1)\n"
        "\tend\n"
        "\tdbg(string.format(\"WaitFor(%s) out: ready=%s entry=%s deadlinePassed=%s\", name, tostring(ready), tostring(entries[name] ~= nil), tostring(os.clock() >= deadline)))\n"
        "\treturn UiScreens:Get(name)\n")
    return src


def instr_matchhud(src):
    return sub(src,
        "\tlocal function wait(name: string): ScreenGui?\n"
        "\t\tlocal ok, gui = pcall(function(): any\n"
        "\t\t\treturn ui:WaitFor(name, 40)\n"
        "\t\tend)\n",
        "\tlocal function wait(name: string): ScreenGui?\n"
        "\t\tlocal waitStart = os.clock()\n"
        "\t\tlocal ok, gui = pcall(function(): any\n"
        "\t\t\treturn ui:WaitFor(name, 40)\n"
        "\t\tend)\n"
        "\t\t-- DBG (temporary, reference/splatted_bootrace)\n"
        "\t\tlocal dbgPlayer = Players.LocalPlayer\n"
        "\t\tif dbgPlayer ~= nil then\n"
        "\t\t\tlocal old = dbgPlayer:GetAttribute(\"DbgHudLog\")\n"
        "\t\t\tdbgPlayer:SetAttribute(\"DbgHudLog\", (if type(old) == \"string\" then old .. \"\\n\" else \"\") .. string.format(\n"
        "\t\t\t\t\"%.2f wait(%s) after %.2f s: pcall ok=%s, result=%s, UiScreens ready=%s\",\n"
        "\t\t\t\tos.clock(), name, os.clock() - waitStart, tostring(ok), tostring(gui), tostring(ui:IsReady())\n"
        "\t\t\t))\n"
        "\t\tend\n")


def main():
    mh = read("orig/MatchHud.lua")
    ui = read("orig/UiScreens.lua")
    mh_fix = fix_matchhud(mh)
    ui_fix = fix_uiscreens(ui)
    out = {
        "fix/MatchHud.lua": mh_fix,
        "fix/UiScreens.lua": ui_fix,
        "instr/MatchHud_orig.lua": instr_matchhud(mh),
        "instr/UiScreens_orig.lua": instr_uiscreens(ui),
        "instr/MatchHud_fix.lua": instr_matchhud(mh_fix),
        "instr/UiScreens_fix.lua": instr_uiscreens(ui_fix),
    }
    for rel, text in out.items():
        write(rel, text)
    for rel in ["orig/MatchHud.lua", "orig/UiScreens.lua"] + list(out):
        text = read(rel)
        print("%-26s %6d bytes  checksum %d" % (rel, len(text.encode("utf-8")), checksum(text)))


main()
