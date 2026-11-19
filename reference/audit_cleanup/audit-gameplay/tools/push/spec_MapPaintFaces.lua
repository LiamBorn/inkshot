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
    Audit/Gameplay/MapPaintFaces (audit 2026-11-12, shared#15; reference/audit_cleanup/audit-gameplay/CHANGES.md)
    MapPaint read PaintFaces case-sensitively and dropped the whole part on one unknown name, while the runtime
    (Paint.SurfaceMapping) takes any case and skips only the unknown name: a "top,front" wall was paintable in the match
    but had no faces for the bots' navigation (Bots.NavBuilder reads MapPaint). Pins:
      * parseFaceList: any case, canonical names out, an unknown name skipped and returned as the bad token
      * getPaintFaces: "top" registers the Top face like the runtime; "Top,Bogus" keeps Top and reports "Bogus";
      a non-string PaintFaces is ignored (every face) and reported
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) :: any

local function block(faces: any): Part
    local part = Instance.new("Part")
    part.Anchored = true
    part.Size = Vector3.new(8, 4, 8)
    part.CFrame = CFrame.new(0, 2, 0)
    part:AddTag(Keys.Tags.PaintSurface)
    if faces ~= nil then
        part:SetAttribute(Keys.PaintAttributes.PaintFaces, faces)
    end
    return part
end

local function names(faces: { any }): string
    local list = {}
    for _, face in faces do
        table.insert(list, face.Face.Name)
    end
    table.sort(list)
    return table.concat(list, ",")
end

return function(t: TestKit.Context)
    t.describe("Audit: MapPaint reads PaintFaces like the runtime (shared#15)", function()
        t.it("parseFaceList takes any case and skips an unknown name", function()
            local set, bad = MapPaint.parseFaceList(" top, FRONT ,Back")
            t.expect(bad).toBe(nil)
            t.expect(set.Top == true and set.Front == true and set.Back == true).toBe(true)
            t.expect(set.top).toBe(nil)
            local set2, bad2 = MapPaint.parseFaceList("Top,Bogus,left")
            t.expect(bad2).toBe("Bogus")
            t.expect(set2.Top == true and set2.Left == true).toBe(true)
            local empty, none = MapPaint.parseFaceList("")
            t.expect(next(empty)).toBe(nil)
            t.expect(none).toBe(nil)
        end)

        t.it("getPaintFaces registers what the runtime registers", function()
            local lower = block("top")
            local faces, bad = MapPaint.getPaintFaces(lower)
            t.expect(bad).toBe(nil)
            t.expect(names(faces)).toBe("Top")

            local mixed = block("Top,Bogus")
            local faces2, bad2 = MapPaint.getPaintFaces(mixed)
            t.expect(bad2).toBe("Bogus")
            t.expect(names(faces2)).toBe("Top")

            local wrongType = block(5)
            local faces3, bad3 = MapPaint.getPaintFaces(wrongType)
            t.expect(bad3).toBe("5")
            t.expect(#faces3 > 1).toBe(true) -- every face (ceilings never)

            local untouched = block(nil)
            local faces4, bad4 = MapPaint.getPaintFaces(untouched)
            t.expect(bad4).toBe(nil)
            t.expect(#faces4).toBe(#faces3)
            for _, part in { lower, mixed, wrongType, untouched } do
                part:Destroy()
            end
        end)
    end)
end
]==])
if sum(src) ~= 2306663682 then return "MISMATCH " .. sum(src) .. " " .. #src end
assert(loadstring(src), "does not compile")
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local name = "MapPaintFaces.spec"
assert(gameplay:FindFirstChild(name) == nil, "exists already")
local m = Instance.new("ModuleScript")
m.Name = name
m.Archivable = true
m.Source = src
m.Parent = gameplay
return "OK " .. m:GetFullName() .. " " .. sum(m.Source) .. " (" .. #m.Source .. " B)"
