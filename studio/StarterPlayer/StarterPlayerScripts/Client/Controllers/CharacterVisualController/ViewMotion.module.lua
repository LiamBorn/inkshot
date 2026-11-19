--!strict
--[[
	ViewMotion — the VIEW MOTION setting's factor on the first-person feel and the recoil (2026-11-11, first-person
	polish; reference/fps_polish/CHANGES.md). One number for everything that only adds life to the view: 1 = "Full",
	RecoilConfig.Motion.Reduced = "Reduced" (Shared/Weapons/Recoil.motionScale). Read through SettingsController a
	couple of times a second; while the setting does not exist (SettingsConfig has no ViewMotion field) the factor is 1.
	The third-person camera's extras read the same setting, so the player has one switch for both views.
	Owner: first-person polish build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Recoil = require(ReplicatedStorage.Shared.Weapons.Recoil)
local SettingsController = require(script.Parent.Parent.SettingsController)

local REFRESH = 0.5

local ViewMotion = {}

local cached = 1
local cachedAt = -math.huge

function ViewMotion.scale(): number
	local now = os.clock()
	if now - cachedAt > REFRESH then
		cachedAt = now
		local ok, value = pcall(function(): any
			return (SettingsController :: any):GetValue("ViewMotion")
		end)
		cached = Recoil.motionScale(if ok then value else nil)
	end
	return cached
end

return table.freeze(ViewMotion)
