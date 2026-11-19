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
    Audit/Gameplay/MinimapCardDots (audit 2026-11-12, client_gameplay#31; reference/audit_cleanup/audit-gameplay/
    CHANGES.md) The card-mode minimap had 12 dots for allies and enemies together: in 10 v 10 up to 7 players were
    missing. Pins: every ally and enemy gets a dot (19 for 10 v 10), allies take the first dots (white outline), and
    dots not needed any more hide.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MapController = StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MinimapView = require(MapController.MinimapView) :: any
local MapProjection = require(MapController.MapProjection) :: any

local RED = Color3.fromRGB(230, 40, 60)
local WHITE = Color3.new(1, 1, 1)

local function frameWith(dots: { any }): any
    return {
        Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -100, MaxZ = 100 }, Vector3.zAxis, 1),
        SelfWorld = nil,
        SelfFacing = nil,
        TeamColor = RED,
        Dots = dots,
        Pads = {},
        Marks = {},
        ServerNow = 0,
        Now = 0,
    }
end

-- 10 v 10 from one player's view: 9 teammates and 10 enemies, enemies listed first
local function crowd(): { any }
    local dots = {}
    for i = 1, 19 do
        local ally = i > 10
        table.insert(dots, { Position = Vector3.new(-90 + i * 9, 0, (i % 3) * 10), Color = RED, Ally = ally, Id = i })
    end
    return dots
end

local function shownDots(root: Instance): { Frame }
    local list: { Frame } = {}
    for _, d in root:GetDescendants() do
        if d:IsA("Frame") and string.match(d.Name, "^Dot%d+$") ~= nil and d.Visible then
            table.insert(list, d)
        end
    end
    table.sort(list, function(a: Frame, b: Frame): boolean
        return tonumber(string.match(a.Name, "%d+")) :: number < tonumber(string.match(b.Name, "%d+")) :: number
    end)
    return list
end

return function(t: TestKit.Context)
    t.describe("Audit: the card minimap draws every ally and enemy (client_gameplay#31)", function()
        t.it("19 others in 10 v 10 get 19 dots, allies first; fewer later hide the rest", function()
            local view = MinimapView.new()
            local ok, problem = pcall(function()
                view:Update(frameWith(crowd()))
                local shown = shownDots(view.Root)
                t.expect(#shown).toBe(19)
                for index, dot in shown do
                    local stroke = dot:FindFirstChildOfClass("UIStroke") :: UIStroke
                    t.expect(stroke.Color == WHITE).toBe(index <= 9)
                end
                local few = { crowd()[1], crowd()[15] }
                view:Update(frameWith(few))
                t.expect(#shownDots(view.Root)).toBe(2)
            end)
            view:Destroy()
            if not ok then
                error(problem, 0)
            end
        end)
    end)
end
]==])
if sum(src) ~= 3709468830 then return "MISMATCH " .. sum(src) .. " " .. #src end
assert(loadstring(src), "does not compile")
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local name = "MinimapCardDots.spec"
assert(gameplay:FindFirstChild(name) == nil, "exists already")
local m = Instance.new("ModuleScript")
m.Name = name
m.Archivable = true
m.Source = src
m.Parent = gameplay
return "OK " .. m:GetFullName() .. " " .. sum(m.Source) .. " (" .. #m.Source .. " B)"
