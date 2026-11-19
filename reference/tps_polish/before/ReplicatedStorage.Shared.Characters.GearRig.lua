--!strict
--[[
	GearRig — the kid form's game gear worn over the player's avatar (data only, Chat 18B):
	  * Tank: the ink-tank backpack on the avatar's UpperTorso back. The ink column shows the
	    combatant's ink (team colour, height = Ink / MaxInk) — the main team-readability cue.
	  * Weapon: the placeholder weapon in the right hand (hidden once a real weapon model is welded
	    to its WeaponGrip attachment).
	Built with RigBuilder like the squid (parts + SpecialMeshes, colour roles) and placed every frame
	relative to the solved avatar parts. Units are studs for an avatar of AvatarConfig.BodyHeight.

	Tank space: origin at the tank centre, +Y up, -Z toward the wearer's back.
	Weapon space: origin at the grip (palm), -Z = barrel forward, +Y = weapon top.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local RigContract = require(script.Parent.RigContract)

type RigSpec = RigContract.RigSpec

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local GLASS = Enum.Material.Glass
local TANK_INK_HEIGHT = 1.3
local TANK_RADIUS = 0.52

local TANK: RigSpec = {
	Form = "Kid",
	-- stylua: ignore
	Bones = {
		{ Name = "Tank", Offset = CFrame.identity },
		-- The ink column: the puppet lowers it as the tank empties (its mesh is scaled to the fill).
		{ Name = "TankFill", Parent = "Tank", Offset = CFrame.identity },
	},
	-- stylua: ignore
	Parts = {
		{ Name = "TankGlass", Bone = "Tank", Shape = "CylinderY", Size = v(TANK_RADIUS * 2, 1.5, TANK_RADIUS * 2), Offset = CFrame.identity, Color = "Glass", Material = GLASS, Transparency = 0.45, Shadow = false },
		{ Name = "TankInk", Bone = "TankFill", Shape = "CylinderY", Size = v(0.84, TANK_INK_HEIGHT, 0.84), Offset = CFrame.identity, Color = "Ink", Shadow = false },
		{ Name = "TankTop", Bone = "Tank", Shape = "CylinderY", Size = v(1.14, 0.2, 1.14), Offset = at(0, 0.8, 0), Color = "Metal" },
		{ Name = "TankBottom", Bone = "Tank", Shape = "CylinderY", Size = v(1.14, 0.2, 1.14), Offset = at(0, -0.8, 0), Color = "Metal" },
		{ Name = "TankValve", Bone = "Tank", Shape = "Ellipsoid", Size = v(0.46, 0.3, 0.46), Offset = at(0, 0.95, 0), Color = "MetalDark", Detail = true },
		{ Name = "TankPlate", Bone = "Tank", Shape = "Box", Size = v(0.72, 1.2, 0.16), Offset = at(0, 0, -0.52), Color = "MetalDark", Detail = true },
	},
	-- stylua: ignore
	Attachments = {
		{ Name = RigContract.Attachments.Back, Bone = "Tank", Part = "TankGlass", Offset = CFrame.identity },
	},
}

local WEAPON: RigSpec = {
	Form = "Kid",
	-- stylua: ignore
	Bones = {
		{ Name = "Weapon", Offset = CFrame.identity },
	},
	-- stylua: ignore
	Parts = {
		{ Name = "WeaponBody", Bone = "Weapon", Shape = "Box", Size = v(0.42, 0.56, 1.45), Offset = at(0, 0.2, -0.36), Color = "MetalDark" },
		{ Name = "WeaponBarrel", Bone = "Weapon", Shape = "CylinderZ", Size = v(0.24, 0.24, 0.85), Offset = at(0, 0.28, -1.45), Color = "Metal" },
		{ Name = "WeaponCanister", Bone = "Weapon", Shape = "CylinderY", Size = v(0.4, 0.55, 0.4), Offset = at(0, 0.72, 0.02), Color = "Ink", Detail = true },
	},
	-- stylua: ignore
	Attachments = {
		{ Name = RigContract.Attachments.WeaponGrip, Bone = "Weapon", Part = "WeaponBody", Offset = CFrame.identity },
		{ Name = RigContract.Attachments.Muzzle, Bone = "Weapon", Part = "WeaponBarrel", Offset = at(0, 0.28, -1.9) },
	},
}

local GearRig = {
	Tank = TANK,
	Weapon = WEAPON,
	TankInkHeight = TANK_INK_HEIGHT, -- rest height of the ink column (TankInk Size.Y)
	TankRadius = TANK_RADIUS,
	-- Tank centre relative to the UpperTorso: this far behind its back face (plus TankRadius) and up.
	TankGap = 0.04,
	TankLift = 0.1,
	-- Grip relative to the RightHand: this fraction of the hand's height below its centre.
	GripDrop = 0.3,
	-- (2026-11-08, R6) an R6 arm is one part: the grip sits this fraction of the arm's length below its centre (near the end).
	GripDropRigid = 0.42,
}

return Immutable.deepFreeze(GearRig)
