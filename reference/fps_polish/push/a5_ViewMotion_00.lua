local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewMotion"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "ViewMotion: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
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
]==]
if #piece ~= 1258 or sum(piece) ~= 3132288944 then return "ViewMotion: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 1258 or sum(src) ~= 3132288944 then return "ViewMotion: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "ViewMotion: compile error: " .. tostring(problem) end
local parent = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local existing = parent:FindFirstChild("ViewMotion")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "ViewMotion: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "ViewMotion"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "ViewMotion: written " .. #existing.Source .. " " .. sum(existing.Source)
