-- Edit-mode smoke test (no push): compiles code/MinimapView.lua from the build server, runs it with `script` = the live
-- MinimapView ModuleScript (so its requires resolve), mounts it on a throwaway round card (detached, never in StarterGui)
-- and drives Update / Step through the round-mode flows. Returns Inspect() snapshots as JSON-ish lines.
local Http = game:GetService("HttpService")
local folder = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local src = Http:GetAsync("http://127.0.0.1:8868/code/MinimapView.lua?t=" .. os.clock(), true)
local fn, err = loadstring(src, "=MinimapView(build)")
if fn == nil then
	return "COMPILE ERROR " .. tostring(err)
end
local env = setmetatable({ script = folder.MinimapView }, { __index = getfenv() })
setfenv(fn, env)
local MinimapView = fn()
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local MapProjection = FreshRequire.new():Require(folder.MapProjection)

local out = {}
local function line(label: string, value: any)
	table.insert(out, label .. ": " .. (if type(value) == "table" then Http:JSONEncode(value) else tostring(value)))
end

-- the card: Minimap (MapStyle = "Round") > MapScreen > MapClip (circular CanvasGroup)
local holder = Instance.new("Folder")
local cardFrame = Instance.new("Frame")
cardFrame.Name = "Minimap"
cardFrame:SetAttribute("MapStyle", "Round")
cardFrame.Parent = holder
local screen = Instance.new("Frame")
screen.Name = "MapScreen"
screen.Parent = cardFrame
local clip = Instance.new("CanvasGroup")
clip.Name = "MapClip"
clip.Parent = screen
local view = MinimapView.new()
view.Root.Parent = clip

local projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1)
local function frame(now: number, overrides: { [string]: any }?): any
	local f: { [string]: any } = {
		Projection = projection,
		SelfWorld = Vector3.new(20, 0, 60),
		SelfFacing = Vector3.new(0, 0, -1),
		TeamColor = Color3.fromRGB(253, 58, 228),
		Dots = {
			{ Id = 2, Position = Vector3.new(30, 0, 40), Color = Color3.fromRGB(253, 58, 228), Ally = true },
			{ Id = 3, Position = Vector3.new(-90, 0, -170), Color = Color3.fromRGB(253, 58, 228), Ally = true },
			{ Id = 7, Position = Vector3.new(25, 0, 20), Color = Color3.fromRGB(162, 240, 12), Ally = false },
		},
		Pads = { { Position = Vector3.new(0, 0, 160), Color = Color3.fromRGB(253, 58, 228) } },
		Marks = {},
		ServerNow = 1000 + now,
		Flags = {
			{ Id = "Flag1", TeamId = 1, Position = Vector3.new(0, 0, 150), Status = "Home", Color = Color3.fromRGB(253, 58, 228) },
			{ Id = "Flag2", TeamId = 2, Position = Vector3.new(0, 0, -150), Status = "Home", Color = Color3.fromRGB(162, 240, 12) },
		},
		CameraLook = Vector3.new(0, 0, -1),
		Now = now,
	}
	for k, v in overrides or {} do
		f[k] = v
	end
	return f
end
local ok, problem = pcall(function()
	view:Update(frame(0))
	local i = view:Inspect()
	line("t=0 style", i.Style)
	line("t=0 radius/map", { i.RadiusStuds, i.MapSize })
	line("t=0 self/pairs/rot", { i.Self, i.Pairs, i.MapRotation, i.FixedRotation, i.Arrow })
	line("t=0 mates", i.Mates)
	line("t=0 foes", i.Foes)
	line("t=0 flags", i.Flags)
	-- turn the camera to face +X (east): heading eases toward it
	for k = 1, 10 do
		view:Update(frame(0.05 * k, { CameraLook = Vector3.new(1, 0, 0) }))
	end
	i = view:Inspect()
	line("t=0.5 heading/target/rot", { i.Heading, i.HeadingTarget, i.MapRotation })
	line("t=0.5 mates", i.Mates)
	-- teammate 2 splatted (gone), enemy 7 dives (gone), flag 2 taken
	view:Update(frame(0.6, {
		CameraLook = Vector3.new(1, 0, 0),
		Dots = { { Id = 3, Position = Vector3.new(-90, 0, -170), Color = Color3.fromRGB(253, 58, 228), Ally = true } },
		Flags = {
			{ Id = "Flag1", TeamId = 1, Position = Vector3.new(0, 0, 150), Status = "Home", Color = Color3.fromRGB(253, 58, 228) },
			{ Id = "Flag2", TeamId = 2, Position = Vector3.new(5, 0, -140), Status = "Carried", Color = Color3.fromRGB(253, 58, 228) },
		},
	}))
	view:Step(0.7)
	i = view:Inspect()
	line("t=0.7 splats", i.Splats)
	line("t=0.7 foes", i.Foes)
	line("t=0.7 flags", i.Flags)
	view:Step(1.2)
	i = view:Inspect()
	line("t=1.2 foes (gone)", i.Foes)
	-- north-up
	cardFrame:SetAttribute("MapTurn", false)
	view:Update(frame(1.25, { CameraLook = Vector3.new(1, 0, 0) }))
	i = view:Inspect()
	line("north-up rot/fixed", { i.Turn, i.MapRotation, i.FixedRotation })
	line("mates after respawn of 2", i.Mates)
	-- card mode when MapStyle goes away
	cardFrame:SetAttribute("MapStyle", nil)
	view:Update(frame(5))
	line("card style", view:Inspect().Style)
	line("fit visible", (view.Root:FindFirstChild("Fit") :: Frame).Visible)
end)
view:Destroy()
holder:Destroy()
if not ok then
	table.insert(out, "ERROR " .. tostring(problem))
end
return table.concat(out, "\n")
