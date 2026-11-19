-- Lobby camera rollback (2026-11-03, "Roblox" style). Run in EDIT mode (Studio command bar or execute_luau), then
-- re-enter the lobby (the style is read at each walk start). Pick ONE line.
local LobbyWalk = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk

LobbyWalk:SetAttribute("CameraStyle", "Match") -- the 2026-10-18 match camera (drag either button to turn, no wheel zoom)
-- LobbyWalk:SetAttribute("CameraStyle", "Orbit") -- the 2026-10-12 orbit camera (drag + wheel, own rig)
-- LobbyWalk:SetAttribute("CameraStyle", nil) -- back to Roblox's own camera (the default, Tuning.DefaultStyle)

-- Tuning without code (numbers on the same module, read when the lobby takes the camera):
-- LobbyWalk:SetAttribute("RobloxMinZoom", 0.5) -- allow Roblox's first-person zoom (locks the mouse; default 4 studs)
-- LobbyWalk:SetAttribute("RobloxMaxZoom", 40) -- cap the zoom-out (default: the player's own, StarterPlayer 128)

-- Full code rollback: push the five files in before/ back over the live scripts (checksums in CHANGES.md); the
-- additive APIs (CameraController:SetRobloxCamera, InputController:SetRobloxMouse) are unused by anything else.
