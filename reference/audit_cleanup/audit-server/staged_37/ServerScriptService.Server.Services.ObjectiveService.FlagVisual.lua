--!strict
--[[
	FlagVisual — the server-side placeholder look of one flag: a base disc that stays at home and a
	pole + banner in the team's ink colour that stands at home, lies where it was dropped or rides on
	the carrier's back. Every part is anchored and never collides, is never queried (shots, paint and
	ground probes ignore it) and never touches, so it cannot change gameplay. Clients can render a
	nicer flag from ObjectiveUpdated later (HUD / FX chats).
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only

export type FlagVisual = {
	Model: Model,
	SetStanding: (self: FlagVisual, position: Vector3) -> (),
	SetCarried: (self: FlagVisual, rootCFrame: CFrame) -> (),
	Destroy: (self: FlagVisual) -> (),
}

local VISUAL = FlagConfig.Visual

local function inertPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local FlagVisualModule = {}

function FlagVisualModule.new(parent: Instance, objectiveId: string, teamId: number, home: Vector3, color: Color3): FlagVisual
	local model = Instance.new("Model")
	model.Name = objectiveId
	model:SetAttribute("TeamId", teamId)

	local base = inertPart("Base", Vector3.new(VISUAL.BaseHeight, VISUAL.BaseRadius * 2, VISUAL.BaseRadius * 2), color, model)
	base.Shape = Enum.PartType.Cylinder
	base.Transparency = 0.35
	base.CFrame = CFrame.new(home + Vector3.new(0, VISUAL.BaseHeight / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local pole = inertPart("Pole", Vector3.new(VISUAL.PoleWidth, VISUAL.PoleHeight, VISUAL.PoleWidth), Color3.fromRGB(235, 235, 240), model)
	local banner = inertPart("Banner", VISUAL.BannerSize, color, model)
	banner.Material = Enum.Material.Neon
	model.PrimaryPart = pole
	model.Parent = parent

	-- The pole's foot stands on `feet`; the banner hangs from its top.
	local function place(feet: CFrame)
		pole.CFrame = feet * CFrame.new(0, VISUAL.PoleHeight / 2, 0)
		banner.CFrame = feet
			* CFrame.new(VISUAL.BannerSize.X / 2 + VISUAL.PoleWidth / 2, VISUAL.PoleHeight - VISUAL.BannerSize.Y / 2, 0)
	end

	local visual: any = { Model = model }

	function visual.SetStanding(_self: any, position: Vector3)
		place(CFrame.new(position))
	end

	function visual.SetCarried(_self: any, rootCFrame: CFrame)
		place(rootCFrame * CFrame.new(VISUAL.CarriedOffset))
	end

	function visual.Destroy(_self: any)
		model:Destroy()
	end

	visual:SetStanding(home)
	return visual :: FlagVisual
end

return table.freeze(FlagVisualModule)
