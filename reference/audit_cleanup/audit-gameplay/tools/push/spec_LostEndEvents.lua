local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function tabs(block)
	local out = {}
	for _, line in string.split(block, "\n") do
		local stripped = string.gsub(line, "^ +", "")
		local spaces = #line - #stripped
		table.insert(out, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
	end
	return table.concat(out, "\n")
end
local src = tabs([==[--!strict
--[[
    Audit/Gameplay/LostEndEvents (audit 2026-11-12, client_gameplay#20; reference/audit_cleanup/audit-gameplay/CHANGES.md)
    Effects that ended only on a server event stayed for the session when that event was lost. Pins:
      * SpecialVisuals: an Ink Tempest canister goes CANISTER_MAX_AGE (10) s after its throw without a Cloud; a cloud goes
      CLOUD_LINGER (2) s after its storm's Duration without a CloudEnd (and not before its Duration)
      * JumpMarkers: a Super Jump Charge mark goes 5 s after its charge time without a Launch / Cancel (and not before)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
local JumpMarkers = require(Controllers.MapController.JumpMarkers) :: any

local STORM = (SpecialConfig.Specials :: any).InkTempest
local RED = Color3.fromRGB(230, 40, 60)

local function noWorld(): any
    return {
        Raycast = function(_origin: Vector3, _displacement: Vector3): any
            return nil
        end,
    }
end

return function(t: TestKit.Context)
    t.describe("Audit: effects whose ending event was lost end by themselves (client_gameplay#20)", function()
        t.it("an Ink Tempest canister goes 10 s after its throw, a cloud 2 s after its storm's end", function()
            local folder = Instance.new("Folder")
            local visuals = SpecialVisuals.new(folder, noWorld(), nil)
            local ok, problem = pcall(function()
                local now = 5000
                visuals:OnEvent({
                    CombatantId = 1,
                    SpecialId = "InkTempest",
                    Phase = "Throw",
                    Position = Vector3.new(0, 500, 0),
                    Data = { StormId = 1, Velocity = Vector3.new(0, 0, 10) },
                    ServerTime = now,
                }, RED, now)
                t.expect(visuals:GetStats().Canisters).toBe(1)
                visuals:Step(now + 5, 1 / 60)
                t.expect(visuals:GetStats().Canisters).toBe(1)
                visuals:Step(now + 10.5, 1 / 60)
                t.expect(visuals:GetStats().Canisters).toBe(0)

                visuals:OnEvent({
                    CombatantId = 1,
                    SpecialId = "InkTempest",
                    Phase = "Cloud",
                    Position = Vector3.new(0, 500, 0),
                    Data = { StormId = 2, Direction = Vector3.zero, Elapsed = 0 },
                    ServerTime = now,
                }, RED, now)
                t.expect(visuals:GetStats().Clouds).toBe(1)
                visuals:Step(now + STORM.Cloud.Duration + 1, 1 / 60)
                t.expect(visuals:GetStats().Clouds).toBe(1)
                visuals:Step(now + STORM.Cloud.Duration + 2.5, 1 / 60)
                t.expect(visuals:GetStats().Clouds).toBe(0)
            end)
            visuals:Destroy()
            folder:Destroy()
            if not ok then
                error(problem, 0)
            end
        end)

        t.it("a Super Jump Charge mark goes 5 s after its charge time without a Launch / Cancel", function()
            local markers = JumpMarkers.new(nil, nil, nil)
            local ok, problem = pcall(function()
                local now = 7000
                local charge = PlayerConfig.SuperJump.ChargeTime
                markers:OnEvent({
                    CombatantId = 7,
                    Phase = "Charge",
                    From = Vector3.new(10, 0, 0),
                    To = Vector3.new(0, 0, 0),
                    StartTime = now,
                }, RED)
                markers:Step(now + charge + 4)
                t.expect(markers:GetMark(7) ~= nil and markers:GetMark(7).Phase == "Charge").toBe(true)
                markers:Step(now + charge + 5.5)
                markers:Step(now + charge + 5.6)
                t.expect(markers:GetMark(7)).toBe(nil)
            end)
            markers:Destroy()
            if not ok then
                error(problem, 0)
            end
        end)
    end)
end
]==])
if sum(src) ~= 3121144299 then return "MISMATCH " .. sum(src) .. " " .. #src end
assert(loadstring(src), "does not compile")
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local name = "LostEndEvents.spec"
assert(gameplay:FindFirstChild(name) == nil, "exists already")
local m = Instance.new("ModuleScript")
m.Name = name
m.Archivable = true
m.Source = src
m.Parent = gameplay
return "OK " .. m:GetFullName() .. " " .. sum(m.Source) .. " (" .. #m.Source .. " B)"
