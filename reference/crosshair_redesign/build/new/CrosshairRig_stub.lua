--!strict
--[[
	CrosshairRig (STUB, 2026-10-12): the API the crosshair redesign builds on. The real module replaces this file;
	every method here is safe and does nothing visible.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type StepInput = {
	WeaponId: string?,
	Spread: number?,
	Charge: number?,
	Zoom: number?,
	Hostile: boolean?,
	Squid: boolean?,
	Swim: number?,
	Lateral: number?,
	YawRate: number?,
	Reloading: boolean?,
	Ammo: number?,
	Reduced: boolean?,
}

local CrosshairRig = {}
CrosshairRig.__index = CrosshairRig

export type Rig = typeof(setmetatable({} :: { _root: Frame }, CrosshairRig))

function CrosshairRig.styleFor(weaponId: string?): string
	if weaponId ~= nil and weaponId ~= "" then
		local mapped = (CrosshairConfig.Weapons :: any)[weaponId]
		if mapped ~= nil then
			return mapped
		end
		local def = (WeaponConfig.Weapons :: any)[weaponId]
		if def ~= nil and type(def.Reticle) == "string" then
			local byKind = (CrosshairConfig.ByReticle :: any)[def.Reticle]
			if byKind ~= nil then
				return byKind
			end
		end
	end
	return CrosshairConfig.Default
end

function CrosshairRig.minSpread(weaponId: string?): number
	local def = if weaponId ~= nil then (WeaponConfig.Weapons :: any)[weaponId] else nil
	local spread = if def ~= nil then def.Spread else nil
	if type(spread) ~= "table" or type(spread.Ground) ~= "number" then
		return 0
	end
	return spread.Ground * (if type(spread.FirstShotScale) == "number" then spread.FirstShotScale else 1)
end

function CrosshairRig.new(crosshair: GuiObject): Rig
	local root = Instance.new("Frame")
	root.Name = "CrosshairRig"
	root.Archivable = false
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(200, 200)
	root.Parent = crosshair
	return setmetatable({ _root = root }, CrosshairRig) :: any
end

function CrosshairRig.Step(_self: Rig, _now: number, _dt: number, _input: StepInput) end
function CrosshairRig.Shot(_self: Rig, _now: number) end
function CrosshairRig.Hit(_self: Rig, _now: number, _kind: string) end
function CrosshairRig.SetGauge(_self: Rig, _fraction: number, _low: boolean) end
function CrosshairRig.SetGaugeAlpha(_self: Rig, _show: number) end
function CrosshairRig.SetPose(_self: Rig, _scale: number, _shown: boolean, _kick: number, _red: number) end
function CrosshairRig.Render(_self: Rig, _now: number, _still: boolean) end
function CrosshairRig.Reset(_self: Rig) end

function CrosshairRig.Inspect(self: Rig): { [string]: any }
	return {
		Style = CrosshairConfig.Default,
		Tilt = 0,
		Side = 1,
		Squid = false,
		Arms = 0,
		Visible = true,
		Gauge = { Fraction = 1, Alpha = 0, Low = false, Shown = false },
		Root = self._root,
	}
end

function CrosshairRig.Destroy(self: Rig)
	self._root:Destroy()
end

return CrosshairRig
