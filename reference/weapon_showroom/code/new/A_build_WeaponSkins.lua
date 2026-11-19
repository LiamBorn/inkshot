--!strict
--[[
	Authoring script (stream A, weapon showroom 2026-10-08): builds ReplicatedStorage.WeaponSkins, the skin looks
	SkinLook draws. Run once in Studio (Edit, execute_luau). It replaces the two TEST BUNDLE looks it owns and
	leaves any other look in the folder alone. Returns a summary string.

	The Ivory arsenal guns are palette meshes (one 512x256 atlas of 8 flat swatches; the Dark half uses the 3 dark
	swatches, the Ivory half the light ones), so the Koi skins are recolours (decision S12):
	  * Dark half (receiver, barrel, grip, magazine, scope): deep ocean blue, SmoothPlastic, palette dropped;
	  * Ivory half (bands, plates, stock, foregrip): gold Metal, the "trim" (Foil looked crinkled and noisy up close,
	    SmoothPlastic + Reflectance washed out; compared in Studio 2026-10-08);
	  * Decor: a koi badge on both sides of the receiver (AK) / slide (pistol): a gold rim, an orange-red disc and
	    a white spot. Parts can't be thinner than 0.05 studs, so each disc is 0.05 thick and mostly sunk into the
	    flat face: they stand out 0.016 / 0.020 / 0.024 studs (stacked), and no gap shows.
	The guns sit yawed 16 degrees about Y inside their models (measured from the meshes' side faces), so the
	badges are placed in that gun frame: Grip-at-origin CFrame = GUN * CFrame.new(x, y, z).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KOI_BLUE = Color3.fromRGB(8, 96, 168)
local KOI_GOLD = Color3.fromRGB(255, 190, 60)
local KOI_RED = Color3.fromRGB(255, 84, 44)
local KOI_WHITE = Color3.fromRGB(250, 247, 240)

local GUN = CFrame.Angles(0, math.rad(16), 0) -- the guns' own frame inside their models (barrel along its -Z)
local THICK = 0.05 -- the smallest Part size

-- Badge placement per gun, in the gun frame: the flat side faces' x (right side faces +X, left side -X), the
-- badge centre (y, z) and radius. Measured from the exported meshes (reference/weapon_showroom/A_NOTES.md).
local BADGES = {
	InkAK = { Right = 0.3573, Left = 0.0740, Y = 0.39, Z = -0.79, Radius = 0.095 },
	InkPistol = { Right = 0.3352, Left = 0.0399, Y = 0.51, Z = -0.726, Radius = 0.085 },
}

local function partLook(parent: Instance, name: string, color: Color3, material: string)
	local look = Instance.new("Configuration")
	look.Name = name
	look:SetAttribute("Color", color)
	look:SetAttribute("Material", material)
	look:SetAttribute("TextureID", "") -- drop the palette atlas so Color and Material show
	look.Parent = parent
end

local function disc(parent: Instance, name: string, cframe: CFrame, diameter: number, color: Color3, material: Enum.Material)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder -- axis along the part's X = the face normal
	part.Size = Vector3.new(THICK, diameter, diameter)
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Parent = parent
end

local function badges(decor: Instance, spec: { [string]: number })
	local r = spec.Radius
	for _, side in { "Right", "Left" } do
		local sign = if side == "Right" then 1 else -1
		local face = spec[side]
		local turn = if side == "Right" then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		local function at(out: number, y: number, z: number): CFrame
			-- the disc's outer face stands `out` studs off the gun's face (the rest is sunk into the gun)
			return GUN * CFrame.new(face + sign * (out - THICK / 2), y, z) * turn
		end
		disc(decor, "KoiRim" .. side, at(0.016, spec.Y, spec.Z), 2 * r, KOI_GOLD, Enum.Material.Metal)
		disc(decor, "KoiBadge" .. side, at(0.020, spec.Y, spec.Z), 2 * r * 0.76, KOI_RED, Enum.Material.SmoothPlastic)
		disc(decor, "KoiSpot" .. side, at(0.024, spec.Y + r * 0.22, spec.Z - r * 0.22), 2 * r * 0.34, KOI_WHITE, Enum.Material.SmoothPlastic)
	end
end

local folder = ReplicatedStorage:FindFirstChild("WeaponSkins")
if folder == nil then
	folder = Instance.new("Folder")
	folder.Name = "WeaponSkins"
	folder.Parent = ReplicatedStorage
end
local root = folder :: Instance

local made = {}
for _, entry in { { "InkAK_Koi", "InkAK" }, { "InkPistol_Koi", "InkPistol" } } do
	local skinId, itemId = entry[1], entry[2]
	local old = root:FindFirstChild(skinId)
	if old ~= nil then
		old:Destroy()
	end
	local look = Instance.new("Folder")
	look.Name = skinId
	look:SetAttribute("ItemId", itemId)
	partLook(look, "Dark", KOI_BLUE, "SmoothPlastic")
	partLook(look, "Ivory", KOI_GOLD, "Metal")
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	badges(decor, BADGES[itemId])
	decor.Parent = look
	look.Parent = root
	table.insert(made, string.format("%s (%s): %d decor parts", skinId, itemId, #decor:GetChildren()))
end
return table.concat(made, "; ")
