"""code/new/MatchHud.lua from code/received/MatchHud.lua (live 2116194519), 2026-10-11 points feed motion:
the victim's ink to CombatText OnKill / OnAssist (E1), and a CombatText frame with Device + Zoomed (touch spot, E2)."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "received", "MatchHud.lua"), encoding="utf-8").read()
def sub(old, new):
    global src
    assert src.count(old) == 1, (src.count(old), old[:70])
    src = src.replace(old, new)
sub("			screens.CombatText:OnKill(event.VictimId, victimName, reward, now)\n",
    "			-- (2026-10-11, points feed E1) the splash in the victim's ink\n"
    "			screens.CombatText:OnKill(event.VictimId, victimName, reward, now, store:InkColor(event.VictimId))\n")
sub("			screens.CombatText:OnAssist(event.VictimId, reward, now)\n",
    "			screens.CombatText:OnAssist(event.VictimId, reward, now, store:InkColor(event.VictimId))\n")
sub("""		stepScreen(self, "CombatText", function()
			combatText:Step(frame)
		end)""",
    """		stepScreen(self, "CombatText", function()
			-- (2026-10-11, points feed) Device places the feed (touch: its TouchPosition); Zoomed dims it (E2)
			combatText:Step({ Dt = frame.Dt, Now = frame.Now, Camera = frame.Camera, Device = frame.Device, Zoomed = viewerZoomed(self) })
		end)""")
sub("""function MatchHud._readDevice(self: MatchHud): Device""",
    """-- (2026-10-11, points feed E2) whether the viewer aims: the weapon in hand is zoomed
local function viewerZoomed(self: MatchHud): boolean
	local weapon = self._options.Weapon
	if weapon == nil or type(weapon.GetWeapon) ~= "function" then
		return false
	end
	local ok, current = pcall(weapon.GetWeapon, weapon)
	if not ok or current == nil or type(current.IsZoomed) ~= "function" then
		return false
	end
	local zoomedOk, zoomed = pcall(current.IsZoomed, current)
	return zoomedOk and zoomed == true
end

function MatchHud._readDevice(self: MatchHud): Device""")
open(os.path.join(HERE, "new", "MatchHud.lua"), "w", encoding="utf-8", newline="").write(src)
print("ok", len(src))
