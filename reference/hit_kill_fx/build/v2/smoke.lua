-- v2/smoke.lua (2026-10-28, hit markers second pass): the new CombatTextScreen from a temporary sibling copy, before
-- anything live changes: the running total, shoulderPlace against the Studio camera, Side and the shards' origin
local Http = game:GetService("HttpService")
local RS, SG, SP = game:GetService("ReplicatedStorage"), game:GetService("StarterGui"), game:GetService("StarterPlayer")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = Http:GetAsync("http://127.0.0.1:8894/v2/after/CombatTextScreen.lua?t=" .. os.clock(), true)
if #src ~= 78865 or sum(src) ~= 147143705 then return "source checksum mismatch " .. #src .. " " .. sum(src) end
local screens = SP.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local temp = Instance.new("ModuleScript")
temp.Name = "CombatTextScreen_V2Smoke"
temp.Archivable = false
temp.Source = src
temp.Parent = screens
local out = {}
local host = Instance.new("Folder")
local ok, err = pcall(function()
	local M = require(temp)
	local ScreenCloner = require(SP.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner)
	local folder = ScreenCloner.FindTemplates(RS, SG)
	local gui = ScreenCloner.CloneScreen(folder:FindFirstChild("CombatTextScreen"), host)
	local screen = M.new(gui)
	local cam = workspace.CurrentCamera
	local chest = cam.CFrame.Position + cam.CFrame.LookVector * 30
	local function at(t) screen:Step({ Dt = 1 / 60, Now = t, Camera = cam }) end
	-- the running total across slow hits (1.5 s apart: past the old 1 s hold)
	local seen = {}
	screen:OnHit(7, 20, "Body", chest, false, false, 1); table.insert(seen, screen:Inspect().Numbers[1])
	at(2.4); screen:OnHit(7, 20, "Body", chest, false, false, 2.5); table.insert(seen, screen:Inspect().Numbers[1])
	at(3.9); screen:OnHit(7, 20, "Body", chest, false, false, 4); table.insert(seen, screen:Inspect().Numbers[1])
	local fading = 4 + M.InkHold + M.NumberFade * 0.5
	at(fading); screen:OnHit(7, 20, "Body", chest, false, false, fading); table.insert(seen, screen:Inspect().Numbers[1])
	at(fading + M.InkHold + M.NumberFade + 0.05); out.ActiveAfterWindow = screen:Inspect().ActiveNumbers
	screen:OnHit(7, 20, "Body", chest, false, false, fading + M.InkHold + M.NumberFade + 0.1); table.insert(seen, screen:Inspect().Numbers[1])
	out.Totals = seen
	-- the shoulder spot
	out.Viewport = { cam.ViewportSize.X, cam.ViewportSize.Y }
	local c1, s1 = M.shoulderPlace(cam, chest, "Left", 80, 1)
	local c2, s2 = M.shoulderPlace(cam, chest, "Right", 80, 1)
	local p = cam:WorldToViewportPoint(chest)
	out.Chest = { math.round(p.X), math.round(p.Y) }
	out.Left = { s1, c1 and math.round(c1.X), c1 and math.round(c1.Y) }
	out.Right = { s2, c2 and math.round(c2.X), c2 and math.round(c2.Y) }
	local ray = cam:ViewportPointToRay(20, cam.ViewportSize.Y / 2)
	local _, s3 = M.shoulderPlace(cam, ray.Origin + ray.Direction * 30, "Left", 80, 1)
	out.LeftEdgeSide = s3
	-- the screen: Side, the shards' origin
	local screen2 = M.new(ScreenCloner.CloneScreen(folder:FindFirstChild("CombatTextScreen"), host))
	screen2:SetLocate(function(id) return if id == 7 then chest else nil end)
	screen2:OnHit(7, 20, "Body", chest - Vector3.new(0, 3.5, 0), false, false, 1)
	out.ShardFrom = screen2:Inspect().ShardFrom
	screen2:Step({ Dt = 1 / 60, Now = 1.05, Camera = cam })
	out.Sides = screen2:Inspect().NumberSides
	screen2:OnHit(7, 30, "Head", nil, false, false, 1.2)
	out.ShardFromHead = screen2:Inspect().ShardFrom
	screen2:OnHit(7, 200, "Head", nil, false, true, 1.3)
	out.KillNumbers = screen2:Inspect().Numbers
	out.Look = screen2:Inspect().Look
end)
host:Destroy()
temp:Destroy()
if not ok then return "ERROR " .. tostring(err) end
return Http:JSONEncode(out)
