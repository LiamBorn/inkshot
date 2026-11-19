"""Weapon bar sketch icons (2026-10-08, user request: "redesign the weapon bar ... When a gun is selected it'll look
white; when a gun is not selected it'll be faded out ... remake the icons of the guns to look like this as a
sketch"): exact-text edits to MatchHud/WeaponIcon and MatchHud/Screens/GameplayScreen.

Usage: python3 patch_sketch.py   (reads received/<Name>.lua, writes <Name>.before.lua and <Name>.lua here)
"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
EDITS = {}

EDITS["WeaponIcon"] = [
("""	  WeaponIcon.Set(container, weaponId?, size?) -> boolean
	      true = a model is shown (false: no model; the caller keeps its own fallback art); `size` (scale of
	      the container, default 1 x 1, centred) lets the picture overflow a small slot""",
"""	  WeaponIcon.Set(container, weaponId?, size?, style?) -> boolean
	      true = a model is shown (false: no model; the caller keeps its own fallback art); `size` (scale of
	      the container, default 1 x 1, centred) lets the picture overflow a small slot; `style` (2026-10-08)
	      "Sketch" = a flat white silhouette of the gun (every part white, no textures, full ambient light, no
	      shading) over a faint dark copy of itself a few pixels down-right ("WeaponShadow", so a white gun
	      reads on a white wall): the HUD's weapon bar, user request; default "Model" = the gun as authored"""),
("""local FOV = 18
local MARGIN = 1.12
""", """local FOV = 18
local MARGIN = 1.12
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SHADOW_NAME = "WeaponShadow" -- (2026-10-08) the sketch's faint drop shadow
local SHADOW_OFFSET = UDim2.fromOffset(2, 3)
local SHADOW_TRANSPARENCY = 0.7

export type Style = "Model" | "Sketch"
"""),
("""	Key: string?,
	Size: Vector3,
	Frame: CFrame,
	Connection: RBXScriptConnection,
}""", """	Key: string?, -- weapon id .. "|" .. style
	Size: Vector3,
	Frame: CFrame,
	Connection: RBXScriptConnection,
	Shadow: ViewportFrame?, -- (2026-10-08) the sketch's drop shadow (its own copy of the model)
	ShadowCamera: Camera?,
}"""),
("""	holder.Camera.CFrame = CFrame.lookAt(center.Position + center.RightVector * distance, center.Position, center.UpVector)
end""", """	holder.Camera.CFrame = CFrame.lookAt(center.Position + center.RightVector * distance, center.Position, center.UpVector)
	if holder.ShadowCamera ~= nil then
		(holder.ShadowCamera :: Camera).CFrame = holder.Camera.CFrame
	end
end"""),
("""		Connection = view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if holder.Model ~= nil then
				frame(holder)
			end
		end),
	}""", """		Connection = view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if holder.Model ~= nil then
				frame(holder)
			end
		end),
		Shadow = nil,
		ShadowCamera = nil,
	}"""),
("""function WeaponIcon.Set(container: GuiObject, weaponId: string?, size: Vector2?): boolean
	local source = template(weaponId)
	if source == nil then
		WeaponIcon.Clear(container)
		return false
	end
	local key = weaponId :: string
	local holder = holderFor(container)
	local scale = size or Vector2.one
	holder.View.Size = UDim2.fromScale(scale.X, scale.Y)""", """-- (2026-10-08) A sketch: the gun's flat white silhouette (no textures or shading; ImageColor3 / ImageTransparency
-- on the view then make it white or faded).
local function sketch(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = WHITE
			item.Material = Enum.Material.SmoothPlastic
			item.Reflectance = 0
			if item:IsA("MeshPart") then
				item.TextureID = ""
			end
		elseif item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Texture") then
			item:Destroy()
		elseif item:IsA("SpecialMesh") then
			item.TextureId = ""
			item.VertexColor = Vector3.one
		end
	end
end

-- (2026-10-08) The view's light for a style: the sketch is lit by white ambient light only (flat white).
local function light(view: ViewportFrame, style: Style)
	if style == "Sketch" then
		view.Ambient = WHITE
		view.LightColor = BLACK
	else
		view.Ambient = Color3.fromRGB(190, 190, 200)
		view.LightColor = Color3.fromRGB(255, 255, 255)
	end
end

local function dropShadow(holder: Holder)
	local shadow = holder.Shadow
	if shadow ~= nil then
		shadow:Destroy()
	end
	holder.Shadow = nil
	holder.ShadowCamera = nil
end

-- (2026-10-08) The sketch's shadow: a black copy of `model` under the view, a few pixels down-right.
local function castShadow(holder: Holder, container: GuiObject, model: Model)
	dropShadow(holder)
	local view = holder.View
	local shadow = Instance.new("ViewportFrame")
	shadow.Name = SHADOW_NAME
	shadow.BackgroundTransparency = 1
	shadow.BorderSizePixel = 0
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = view.Position + SHADOW_OFFSET
	shadow.Size = view.Size
	shadow.ZIndex = view.ZIndex - 1
	shadow.Ambient = WHITE
	shadow.LightColor = BLACK
	shadow.ImageColor3 = BLACK
	shadow.ImageTransparency = 1 - (1 - SHADOW_TRANSPARENCY) * (1 - view.ImageTransparency)
	shadow.Active = false
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = shadow
	shadow.CurrentCamera = camera
	model:Clone().Parent = shadow
	shadow.Parent = container
	holder.Shadow = shadow
	holder.ShadowCamera = camera
end

function WeaponIcon.Set(container: GuiObject, weaponId: string?, size: Vector2?, style: Style?): boolean
	local source = template(weaponId)
	if source == nil then
		WeaponIcon.Clear(container)
		return false
	end
	local look: Style = if style == "Sketch" then "Sketch" else "Model"
	local key = (weaponId :: string) .. "|" .. look
	local holder = holderFor(container)
	local scale = size or Vector2.one
	holder.View.Size = UDim2.fromScale(scale.X, scale.Y)
	if holder.Shadow ~= nil then
		(holder.Shadow :: ViewportFrame).Size = holder.View.Size
	end"""),
("""	local pivot, extents = model:GetBoundingBox()
	holder.Frame = pivot
	holder.Size = extents
	model.Parent = holder.View
	holder.Model = model
	holder.Key = key
	holder.View.Visible = true
	frame(holder)
	return true
end""", """	if look == "Sketch" then
		sketch(model)
	end
	light(holder.View, look)
	local pivot, extents = model:GetBoundingBox()
	holder.Frame = pivot
	holder.Size = extents
	if look == "Sketch" then
		castShadow(holder, container, model)
	else
		dropShadow(holder)
	end
	model.Parent = holder.View
	holder.Model = model
	holder.Key = key
	holder.View.Visible = true
	frame(holder)
	return true
end"""),
("""	holder.View.ImageColor3 = color
	holder.View.ImageTransparency = transparency or 0
end""", """	holder.View.ImageColor3 = color
	holder.View.ImageTransparency = transparency or 0
	local shadow = holder.Shadow
	if shadow ~= nil then
		shadow.ImageTransparency = 1 - (1 - SHADOW_TRANSPARENCY) * (1 - (transparency or 0))
	end
end"""),
("""	holder.Connection:Disconnect()
	holders[container] = nil
	holder.View:Destroy()
end""", """	holder.Connection:Disconnect()
	holders[container] = nil
	dropShadow(holder)
	holder.View:Destroy()
end"""),
]

EDITS["GameplayScreen"] = [
("""local ITEM_ICON_SIZE = Vector2.new(1.45, 1.45) -- weapon model over the loadout slot's well
""", """local ITEM_ICON_SIZE = Vector2.new(1.45, 1.45) -- weapon model over the loadout slot's well
-- (2026-10-08, user request: the weapon bar's guns as white sketches) the selected gun white, the others faded
local ITEM_IDLE_COLOR = Color3.fromRGB(150, 150, 162)
local ITEM_IDLE_TRANSPARENCY = 0.35
"""),
("""			-- The model fills the dark well (and a little past it); the authored art is a placeholder.
			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				WeaponIcon.Set(holder, weaponId, ITEM_ICON_SIZE)
			end""", """			-- The model fills the dark well (and a little past it); the authored art is a placeholder.
			-- (2026-10-08) drawn as a sketch: the gun's flat white silhouette
			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				WeaponIcon.Set(holder, weaponId, ITEM_ICON_SIZE, "Sketch")
			end"""),
("""			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				WeaponIcon.SetTint(holder, WHITE, if isActive then 0 else 0.35)
			end""", """			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				-- (2026-10-08) selected: white; not selected: faded out
				WeaponIcon.SetTint(holder, if isActive then WHITE else ITEM_IDLE_COLOR, if isActive then 0 else ITEM_IDLE_TRANSPARENCY)
			end"""),
]

EDITS["HudScreens.spec"] = [
("""local Store = require(MatchHudFolder.Store)
""", """local Store = require(MatchHudFolder.Store)
local WeaponIcon = require(MatchHudFolder.WeaponIcon)
"""),
("""		-- (Group 356) centre-anchored fills keep their bottom / left edge; (2026-10-07, user request) the killstreak meter
""",
"""		t.it("(2026-10-08) draws the weapon bar's guns as white sketches: the selected one white, the others faded", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3) -- slots InkAK, InkPistol, InkGrenade; slot 2 active
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local root = gui:FindFirstChild("Screen") :: any
			local checked = 0
			for slot, weaponId in { "InkAK", "InkPistol", "InkGrenade" } do
				if not WeaponIcon.HasModel(weaponId) then
					continue
				end
				local view = root.Loadout["Item" .. slot .. "Btn"]:FindFirstChild("WeaponView", true) :: ViewportFrame?
				t.expect(view).never.toBeNil()
				if view == nil then
					continue
				end
				checked += 1
				-- a flat white silhouette: white parts, no textures, lit by white ambient light only
				t.expect(view.Ambient).toBe(Color3.new(1, 1, 1))
				t.expect(view.LightColor).toBe(Color3.new(0, 0, 0))
				-- a faint dark copy behind it, so a white gun reads on a white wall
				local shadow = view.Parent and (view.Parent :: Instance):FindFirstChild("WeaponShadow") :: ViewportFrame?
				t.expect(shadow).never.toBeNil()
				if shadow ~= nil then
					t.expect(shadow.ImageColor3).toBe(Color3.new(0, 0, 0))
					t.expect(shadow.ZIndex).toBeLessThan(view.ZIndex)
					t.expect(shadow.ImageTransparency > view.ImageTransparency).toBe(true)
				end
				for _, item in view:GetDescendants() do
					if item:IsA("BasePart") then
						t.expect(item.Color).toBe(Color3.new(1, 1, 1))
					end
					t.expect(item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Texture")).toBe(false)
				end
				if slot == 2 then
					t.expect(view.ImageColor3).toBe(Color3.new(1, 1, 1))
					t.expect(view.ImageTransparency).toBe(0)
				else
					t.expect(view.ImageTransparency).toBeCloseTo(0.35, 1e-6)
					t.expect(view.ImageColor3.R < 0.9).toBe(true)
				end
			end
			t.expect(checked >= 2).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		-- (Group 356) centre-anchored fills keep their bottom / left edge; (2026-10-07, user request) the killstreak meter
"""),
]


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:90]!r}")
        text = text.replace(old, new)
    return text


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    for name in EDITS:
        src = os.path.join(HERE, "received", name + ".lua")
        shutil.copy(src, os.path.join(HERE, name + ".before.lua"))
        text = open(src).read()
        out = apply(name, text)
        open(os.path.join(HERE, name + ".lua"), "w").write(out)
        print(f"{name}: {checksum(text.encode())} -> {checksum(out.encode())} ({len(out.encode())} bytes)")
