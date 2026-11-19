--!strict
--[[
	CratePreview — Edit-mode preview of a crate show (skin crates build, helper C1, 2026-10-12; build/CONTRACT.md §4).
	DevTools only, never required by game code. Builds a show from FAKE data at a world point with a MANUAL clock,
	inside a non-Archivable Workspace folder "CratesPreview_C1" (white floor + an opener stand-in), so screen_capture
	can grab key frames while Studio is not playing (tweens / RenderStepped don't run then; this needs neither).

	  local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	  local P = F.new():Require(game.ServerStorage.DevTools.CratePreview)
	  local preview = P.new({ CrateId = "StreetPaint", Rarities = { "Legendary" }, Origin = Vector3.new(0, 400, 0),
	      Camera = Vector3.new(...), Lod = "Full", Yaw = 0 })
	  preview:Run(3.3)    -- steps the clock from its time to 3.3 s at 30 fps (one-shots fire on the way)
	  preview:At(5)       -- jumps (no one-shots)
	  preview:State()     -- handle:GetState()
	  P.clear()           -- removes the folder (do it after the capture)
	(2026-10-12, helper KC) CrateId "KoiCrate" previews the Koi opening (CrateShow -> Styles.Koi): its slots come from
	CrateMath.layout(count, CrateId) (the Koi's wider arcs), its times from CrateMath.times(count, best, CrateId)
	(preview.Handle.Times has Unlock / Slam / Sink). Key moments: Lands[k], Thumps[1..3] (lid cracked + leak),
	Unlock + 0.1, Open + 0.3, Open + 1.2 (reveal), Slam + 0.2, Sink + 0.4.
	Owner: skin crates build, helper C1 (reference/skin_crates/build/C1/CHANGES.md); KoiCrate support helper KC.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local CrateShow = require(StarterPlayer.StarterPlayerScripts.Client.Crates.CrateShow)

export type Options = {
	CrateId: string?,
	Count: number?,
	Rarities: { string }?, -- one per crate (cycled); default Common
	Origin: Vector3?, -- the opener's feet
	Yaw: number?,
	Camera: Vector3?, -- the viewer the guns turn to (match the capture camera)
	Lod: string?,
	Place: string?, -- "Plate" (default) | "Pedestal"
	FolderName: string?,
}

export type Preview = {
	Handle: CrateShow.Handle,
	Data: CrateShow.Data,
	Folder: Folder,
	Time: number,
	Run: (self: Preview, to: number, fps: number?) -> (),
	At: (self: Preview, t: number) -> (),
	State: (self: Preview) -> CrateShow.State,
	Destroy: (self: Preview) -> (),
	-- (Edit-mode captures don't draw BillboardGuis) copies each shown card into a 2-D ScreenGui at the spot the
	-- capture camera (position, look-at, default FOV) would see it; P.clear() removes it too
	FlatCards: (self: Preview, camera: Vector3, lookAt: Vector3) -> number,
}

local CratePreview = {}

CratePreview.FolderName = "CratesPreview_C1"

function CratePreview.clear(name: string?)
	for _, root in { Workspace, game:GetService("StarterGui") } do
		local found = root:FindFirstChild(name or CratePreview.FolderName)
		while found ~= nil do
			found:Destroy()
			found = root:FindFirstChild(name or CratePreview.FolderName)
		end
	end
end

-- A skin of `tier` from the crate's pool (no Mythic pool yet: a Legendary skin dressed as Mythic).
function CratePreview.skinOf(crateId: string, tier: string): (string, string)
	local list = CrateConfig.skinsOf(crateId, tier)
	if #list == 0 then
		list = CrateConfig.skinsOf(crateId, "Legendary")
	end
	local skin = list[1]
	return skin.SkinId, skin.ItemId
end

-- The payload CrateService would broadcast for these rarities (StartAt 0, Plate positions from the layout).
function CratePreview.data(crateId: string, rarities: { string }, origin: Vector3, yaw: number, place: string?): CrateShow.Data
	local count = math.clamp(#rarities, 1, CrateConfig.MaxOpen)
	local order = CrateMath.dropOrder(count, crateId)
	local layout = CrateMath.layout(count, crateId) -- (KC) the Koi Crate's wider arcs; Default crates unchanged
	local frame = CFrame.new(origin) * CFrame.fromOrientation(0, yaw, 0)
	local items = {}
	local best = 1
	for k = 1, count do
		local slot = order[k]
		local tier = rarities[k]
		local skinId, itemId = CratePreview.skinOf(crateId, tier)
		local offset = layout[slot]
		best = math.max(best, CrateConfig.tierOrder(tier))
		items[k] = {
			Slot = slot,
			SkinId = skinId,
			ItemId = itemId,
			Rarity = tier,
			Pos = if place == "Pedestal" then nil else frame.Position + frame.RightVector * offset.X + frame.LookVector * offset.Z,
			Seed = 1000 + k * 37,
			Dupe = false,
			Refund = 0,
		}
	end
	return {
		SessionId = "Preview_" .. crateId .. "_" .. count,
		UserId = 0,
		DisplayName = "Preview",
		CrateId = crateId,
		StartAt = 0,
		Place = place or "Plate",
		Origin = if place == "Pedestal" then nil else origin,
		Yaw = yaw,
		Best = best,
		Refund = 0,
		Items = items,
	}
end

function CratePreview.new(options: Options?): Preview
	local o: Options = options or {}
	local name = o.FolderName or CratePreview.FolderName
	CratePreview.clear(name)
	local crateId = o.CrateId or "StreetPaint"
	local count = math.clamp(o.Count or (if o.Rarities ~= nil then #(o.Rarities :: { string }) else 1), 1, CrateConfig.MaxOpen)
	local rarities: { string } = {}
	for k = 1, count do
		rarities[k] = if o.Rarities ~= nil and #(o.Rarities :: { string }) > 0
			then (o.Rarities :: { string })[((k - 1) % #(o.Rarities :: { string })) + 1]
			else "Common"
	end
	local origin = o.Origin or Vector3.new(0, 400, 0)
	local yaw = o.Yaw or 0
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Archivable = false
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(140, 1, 140)
	floor.CFrame = CFrame.new(origin - Vector3.new(0, 0.5, 0))
	floor.Color = Color3.fromRGB(232, 234, 240)
	floor.Material = Enum.Material.SmoothPlastic
	floor.TopSurface = Enum.SurfaceType.Smooth
	floor.Parent = folder
	local opener = Instance.new("Part")
	opener.Name = "Opener"
	opener.Anchored = true
	opener.CanCollide = false
	opener.Size = Vector3.new(1.4, 4.4, 0.8)
	opener.CFrame = CFrame.new(origin + Vector3.new(0, 2.2, 0)) * CFrame.fromOrientation(0, yaw, 0)
	opener.Color = Color3.fromRGB(255, 140, 40)
	opener.Parent = folder
	folder.Parent = Workspace
	local data = CratePreview.data(crateId, rarities, origin, yaw, o.Place)
	local clockT = 0
	local camera = o.Camera
	local pedestal = CFrame.new(origin) * CFrame.fromOrientation(0, yaw, 0)
	local handle = CrateShow.play(data, {
		Folder = folder,
		IsOpener = true,
		Lod = o.Lod or "Full",
		OriginCFrame = pedestal,
		Clock = function(): number
			return clockT
		end,
		Camera = function(): Vector3?
			return camera
		end,
		OpenerPosition = function(): Vector3?
			return origin + Vector3.new(0, 3.4, 0)
		end,
	})
	local preview = {} :: Preview
	preview.Handle = handle
	preview.Data = data
	preview.Folder = folder
	preview.Time = 0
	function preview.Run(self: Preview, to: number, fps: number?)
		local dt = 1 / (fps or 30)
		local t = self.Time
		while t < to - 1e-6 do
			t = math.min(to, t + dt)
			clockT = t
			handle:Step(t)
		end
		self.Time = to
	end
	function preview.At(self: Preview, t: number)
		clockT = t
		handle:Step(t)
		self.Time = t
	end
	function preview.State(_self: Preview): CrateShow.State
		return handle:GetState()
	end
	function preview.Destroy(_self: Preview)
		handle:Stop()
		CratePreview.clear(name)
	end
	function preview.FlatCards(_self: Preview, at: Vector3, lookAt: Vector3): number
		local starter = game:GetService("StarterGui")
		local old = starter:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
		local screen = Instance.new("ScreenGui")
		screen.Name = name
		screen.Archivable = false
		screen.DisplayOrder = 50
		screen.IgnoreGuiInset = true
		local view = Workspace.CurrentCamera
		local viewport = if view ~= nil then view.ViewportSize else Vector2.new(1920, 1080)
		local fov = math.rad(if view ~= nil then view.FieldOfView else 70)
		local eye = CFrame.lookAt(at, lookAt)
		local focal = (viewport.Y / 2) / math.tan(fov / 2)
		local made = 0
		for _, gui in folder:GetDescendants() do
			if gui:IsA("BillboardGui") and gui.Name == "Card" and gui.Enabled and gui.Adornee ~= nil then
				local world = (gui.Adornee :: BasePart).Position + gui.StudsOffsetWorldSpace
				local p = eye:PointToObjectSpace(world)
				if p.Z < -0.5 then
					local depth = -p.Z
					local w = gui.Size.X.Scale / depth * focal
					local h = gui.Size.Y.Scale / depth * focal
					local frame = Instance.new("Frame")
					frame.Name = "Card"
					frame.BackgroundTransparency = 1
					frame.AnchorPoint = Vector2.new(0.5, 0.5)
					frame.Size = UDim2.fromOffset(w, h)
					frame.Position = UDim2.fromOffset(viewport.X / 2 + p.X / depth * focal, viewport.Y / 2 - p.Y / depth * focal)
					for _, child in gui:GetChildren() do
						child:Clone().Parent = frame
					end
					frame.Parent = screen
					made += 1
				end
			end
		end
		screen.Parent = starter
		return made
	end
	return preview
end

return table.freeze(CratePreview)
