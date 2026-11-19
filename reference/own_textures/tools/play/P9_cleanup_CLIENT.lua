-- own-textures playtest: Client. Removes the rig and the live swap (the playtest's end removes them anyway).
local out = {}
if _G.OwnTexRig then pcall(_G.OwnTexRig.Stop) table.insert(out, "rig stopped") end
if _G.OwnTexLive then for _, c in _G.OwnTexLive do c:Disconnect() end _G.OwnTexLive = nil table.insert(out, "live swap hooks off") end
local wb = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.WeaponController:FindFirstChild("DevBridge")
if wb then pcall(function() wb:Invoke("Trigger", false) end) end
return table.concat(out, ", ")
