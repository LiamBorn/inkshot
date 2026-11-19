-- t3-spots: checks every spot of every map in ServerStorage.Maps (Edit mode, paste into execute_luau / the command bar).
-- Each map is cloned into a temporary non-Archivable WorldModel under ServerStorage (rays need a WorldRoot), every
-- spot is checked for 3, 2 and 1 players with SecondSide Right and Left, and the copy is removed. Prints one line
-- per spot: map | name | feet | LookVector x, z | orientation Y | end camera | variants passed | notes | weight | enabled.
local FR = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local T = FR.new():Require(game.ReplicatedStorage.Shared.Maps.Top3Spots)
local SS = game.ServerStorage
local world = Instance.new("WorldModel")
world.Name = "Top3SpotsCheck"
world.Archivable = false
world.Parent = SS
local rows, problems = {}, {}
local ok, err = pcall(function()
	for _, template in SS.Maps:GetChildren() do
		local copy = template:Clone()
		copy.Parent = world
		for _, spot in T.list(copy) do
			local part = copy.Showcase.Top3[spot.Name]
			local lv = spot.CFrame.LookVector
			local _, ry = part.CFrame:ToOrientation()
			local passed, total, notes = 0, 0, {}
			for _, side in { "Right", "Left" } do
				for count = 3, 1, -1 do
					local r = T.check(copy, spot, count, { SecondSide = side })
					total += 1
					if r.Ok then
						passed += 1
					else
						table.insert(problems, string.format("%s.%s [%d %s]: %s", template.Name, spot.Name, count, side, table.concat(r.Issues, " | ")))
					end
					for _, n in r.Notes do
						notes[n] = true
					end
				end
			end
			local noteCount = 0
			for _ in notes do
				noteCount += 1
			end
			local cam = T.camera(spot.CFrame).Position
			local p = spot.CFrame.Position
			table.insert(rows, string.format("%s | %s | %.2f, %.3f, %.2f | %.3f, %.3f | %.0f | %.2f, %.2f, %.2f | %d/%d | %d | %s | %s",
				template.Name, spot.Name, p.X, p.Y, p.Z, lv.X, lv.Z, math.deg(ry), cam.X, cam.Y, cam.Z, passed, total, noteCount,
				tostring(part:GetAttribute("Weight")), tostring(part:GetAttribute("Enabled"))))
		end
		copy:Destroy()
	end
end)
world:Destroy()
assert(ok, err)
return table.concat(rows, "\n") .. (if #problems > 0 then "\nPROBLEMS\n" .. table.concat(problems, "\n") else "\nall spots pass")
