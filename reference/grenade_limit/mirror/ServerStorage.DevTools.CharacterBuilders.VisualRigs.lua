--!strict
--[[
	VisualRigs — builds ServerStorage.Characters: reference models of the code-built visual rigs
	(DevTools only; the game builds its puppets on the client from the same Shared code).

	Since Chat 18B the kid form is every player's own Roblox avatar (AvatarService templates), so the
	only code-built character left is the squid, plus the kid's gear:
	  ServerStorage.Characters.Squid  squid rig in its rest pose, team-Alpha ink (lime)
	  ServerStorage.Characters.Gear   ink tank + placeholder weapon (GearRig), same ink
	Build() also removes the retired chibi squidkid (ServerStorage.Characters.Kid).
	The models are made by Shared/Characters/RigBuilder, so they always match the runtime puppets.

	Usage (Edit mode, via execute_luau):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source, "=FreshRequire")()
		return FreshRequire.new():Require(DevTools.CharacterBuilders.VisualRigs).Build()
	Owner: Chat 18 / 18B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local GearRig = require(ReplicatedStorage.Shared.Characters.GearRig)
local RigBuilder = require(ReplicatedStorage.Shared.Characters.RigBuilder)
local SquidRig = require(ReplicatedStorage.Shared.Characters.SquidRig)

local COLORS = CharacterVisualConfig.Colors

local VisualRigs = {}

VisualRigs.FolderName = "Characters"

-- A complete palette for a given ink colour (reference models and pose sheets).
function VisualRigs.palette(ink: Color3): RigBuilder.Palette
	return {
		Ink = ink,
		InkDark = Color3.new(ink.R * COLORS.InkDarkFactor, ink.G * COLORS.InkDarkFactor, ink.B * COLORS.InkDarkFactor),
		InkLight = ink:Lerp(Color3.new(1, 1, 1), COLORS.InkLightMix),
		Dark = COLORS.Dark,
		EyeWhite = COLORS.EyeWhite,
		Pupil = COLORS.Pupil,
		Glass = COLORS.Glass,
		Metal = COLORS.Metal,
		MetalDark = COLORS.MetalDark,
	}
end

-- Builds (or rebuilds) ServerStorage.Characters. Returns a one-line summary.
function VisualRigs.Build(): string
	local folder = ServerStorage:FindFirstChild(VisualRigs.FolderName)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = VisualRigs.FolderName
		created.Parent = ServerStorage
		folder = created
	end
	local target = folder :: Instance
	for _, name in { "Kid", "Squid", "Gear" } do
		local existing = target:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
	local palette = VisualRigs.palette(COLORS.FallbackInks[1])
	local squid = RigBuilder.build(SquidRig.Spec, palette)
	squid.Model.Name = "Squid"
	squid.Model.Parent = target

	local gear = Instance.new("Model")
	gear.Name = "Gear"
	local tank = RigBuilder.build(GearRig.Tank, palette, CFrame.new(0, 3.3, 0))
	tank.Model.Name = "Tank"
	tank.Model.Parent = gear
	local weapon = RigBuilder.build(GearRig.Weapon, palette, CFrame.new(2.5, 3, 0))
	weapon.Model.Name = "Weapon"
	weapon.Model.Parent = gear
	gear.Parent = target
	return string.format(
		"ServerStorage.%s built: Squid (%d parts, %d attachments), Gear (tank %d parts, weapon %d parts); Kid removed",
		VisualRigs.FolderName,
		#squid.Parts,
		#SquidRig.Spec.Attachments,
		#tank.Parts,
		#weapon.Parts
	)
end

return VisualRigs
