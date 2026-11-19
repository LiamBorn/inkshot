# Builds instr/UiScreens.lua from orig/UiScreens.lua (the live source, checksum 1992219810): a TEMPORARY build that,
# only while ReplicatedStorage has the string attribute DbgHoldScreen, holds that screen's bind until
# LocalPlayer.DbgRelease = true (or 120 s), binds it last (Bound fires), and logs a timeline on LocalPlayer.DbgUiLog.
# Without the attribute it behaves exactly like the live build. Used for playtest A (a late LobbyScreen).
import os, sys
ROOT = os.path.dirname(os.path.abspath(__file__))

def sub(src, old, new):
    n = src.count(old)
    if n != 1:
        sys.exit("anchor matched %d time(s), expected 1:\n%s" % (n, old))
    return src.replace(old, new)

def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h

src = open(os.path.join(ROOT, "orig/UiScreens.lua"), encoding="utf-8").read()
assert checksum(src) == 1992219810, checksum(src)
src = sub(src,
    "local devSplatter: InkSplatter.Handle? = nil\n",
    "local devSplatter: InkSplatter.Handle? = nil\n"
    "-- DBG (temporary, reference/lobby_bootrace): with ReplicatedStorage.DbgHoldScreen = <name>, that screen binds last,\n"
    "-- after LocalPlayer.DbgRelease = true (or 120 s): a slow boot's late screen on purpose. Timeline on LocalPlayer.DbgUiLog\n"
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
    "\tlocal holdName = ReplicatedStorage:GetAttribute(\"DbgHoldScreen\")\n"
    "\tlocal held: ScreenGui? = nil\n"
    "\tdbg(string.format(\"build: %d templates, hold=%s\", #templates, tostring(holdName)))\n"
    "\tfor _, template in templates do\n"
    "\t\tlocal name = template.Name\n"
    "\t\tif type(holdName) == \"string\" and name == holdName and held == nil then\n"
    "\t\t\theld = template\n"
    "\t\t\tdbg(\"holding \" .. name .. \" until LocalPlayer.DbgRelease\")\n"
    "\t\t\tcontinue\n"
    "\t\tend\n"
    "\t\tif entries[name] == nil then\n")
src = sub(src,
    "\t\t\t\tUiScreens.Bound:Fire(name)\n",
    "\t\t\t\tUiScreens.Bound:Fire(name)\n"
    "\t\t\t\tif held ~= nil then\n"
    "\t\t\t\t\tdbg(\"bound \" .. name)\n"
    "\t\t\t\tend\n")
src = sub(src,
    "\tlocal splatter = entries[Keys.UiScreens.InkSplatterScreen]\n",
    "\tif held ~= nil then\n"
    "\t\tlocal holdStart = os.clock()\n"
    "\t\twhile (player :: Player):GetAttribute(\"DbgRelease\") ~= true and os.clock() - holdStart < 120 do\n"
    "\t\t\ttask.wait(0.1)\n"
    "\t\tend\n"
    "\t\tlocal heldGui = held :: ScreenGui\n"
    "\t\tlocal ok, result = pcall(bindScreen, heldGui.Name, heldGui, playerGui)\n"
    "\t\tif ok then\n"
    "\t\t\tentries[heldGui.Name] = result\n"
    "\t\t\ttable.insert(names, heldGui.Name)\n"
    "\t\t\tdbg(\"binding held \" .. heldGui.Name .. \", Bound fires\")\n"
    "\t\t\tUiScreens.Bound:Fire(heldGui.Name)\n"
    "\t\tend\n"
    "\t\tdbg(\"bound held \" .. heldGui.Name .. \": ok=\" .. tostring(ok))\n"
    "\tend\n"
    "\tlocal splatter = entries[Keys.UiScreens.InkSplatterScreen]\n")
src = sub(src,
    "\tready = true\n",
    "\tready = true\n"
    "\tif held ~= nil then\n"
    "\t\tdbg(\"ready = true (\" .. #names .. \" entries)\")\n"
    "\tend\n")
open(os.path.join(ROOT, "instr/UiScreens.lua"), "w", encoding="utf-8").write(src)
print("instr/UiScreens.lua", len(src.encode("utf-8")), checksum(src))
