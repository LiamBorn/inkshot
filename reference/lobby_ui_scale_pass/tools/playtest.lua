-- Lobby UI scale pass (2026-11-20): live playtest blocks (Client datamodel, one block per execute_luau call).
-- Each returns a one-line report; screen_capture after the ones that open a screen.

-- A: the lobby at the live window: Roblox's real top bar (TopbarInset), the bar / PLAY centring
local P = game.Players.LocalPlayer
local pg = P.PlayerGui
local GS = game:GetService("GuiService")
local ls = pg:WaitForChild("LobbyScreen", 30)
local s = ls.Screen
local function dx(g)
	return (g.AbsolutePosition.X + g.AbsoluteSize.X / 2) - (ls.AbsolutePosition.X + ls.AbsoluteSize.X / 2)
end
return string.format("TopbarInset %s | GuiInset %s | lobby gui %s %s | bar dx %.1f PLAY dx %.1f | QuestsPhoneSize %s | vp %s",
	tostring(GS.TopbarInset), tostring(GS:GetGuiInset()), tostring(ls.AbsolutePosition), tostring(ls.AbsoluteSize), dx(s.Hotbar), dx(s.SpawnBtn),
	tostring(ls:GetAttribute("QuestsPhoneSize")), tostring(workspace.CurrentCamera.ViewportSize))

-- B: TASKS opens (LobbyController DevBridge Open Pass): the live copy is DeviceSafeInsets, the board centred
-- local LC = P.PlayerScripts.Client.Controllers.LobbyController
-- LC.DevBridge:Invoke("Open", { Screen = "Pass" }); task.wait(2.5)
-- local ps = pg.PassScreen; local bd = ps.Missions.Board
-- return ps.ScreenInsets.Name, ps.Enabled, bd centre - gui centre

-- C: TASKS forced to the phone layout at this window: the list banner starts under the real band
-- P.PlayerScripts.Client.Controllers.PassController.DevBridge:Invoke("Missions", { Method = "SetDevice", Args = { "Phone" } })

-- D: Shop forced to the phone layout: the title's words start under the real band
-- P.PlayerScripts.Client.Controllers.ShopController.DevBridge:Invoke("Device", { Name = "Phone" })

-- E: Settings (K): window centred, status line in place; F: Inventory: card names whole
