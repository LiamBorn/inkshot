#!/usr/bin/env python3
"""Teammates' health bars (2026-10-10): received/HudPolishSpec.lua -> HudPolish.spec.lua (one new case)."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
src = (HERE / "received" / "HudPolishSpec.lua").read_text()

old = """			bars:Hide()
			t.expect(#bars:Inspect().Bars).toBe(0)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
		end)
	end)
end
"""
if src.count(old) != 1:
    sys.exit(f"expected the EnemyBars case's end once, found {src.count(old)}")

new = """			bars:Hide()
			t.expect(#bars:Inspect().Bars).toBe(0)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
		end)

		-- (2026-10-10, user request: "Make it so that a user can also see their teammates health as well"; answers: over
		-- their heads, only when hurt, hidden behind walls)
		t.it("(2026-10-10) shows a hurt teammate's health in the team's ink until they heal, never behind a wall", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local template = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("EnemyHealthbar") :: GuiObject
			local camera = Workspace.CurrentCamera
			if camera == nil or camera.ViewportSize.Y <= 0 then
				return -- no viewport to project on
			end
			-- teammates 3 and 5 (the viewer 1 is on team 1, odd ids), enemy 2; 20 studs in front of the camera
			local scene = Instance.new("Folder")
			scene.Name = "HudPolishTeamSpec"
			scene.Archivable = false
			local anchors: { [number]: Attachment } = {}
			for id, offset in { [2] = Vector3.new(6, 0, -20), [3] = Vector3.new(-4, 0, -20), [5] = Vector3.new(-8, 0, -20) } do
				local part = Instance.new("Part")
				part.Anchored = true
				part.Transparency = 1
				part.CanCollide = false
				part.CFrame = camera.CFrame * CFrame.new(offset)
				local attachment = Instance.new("Attachment")
				attachment.Parent = part
				part.Parent = scene
				anchors[id] = attachment
			end
			scene.Parent = Workspace
			local store = world()
			local bars = EnemyBars.new({
				Store = store,
				Template = template,
				Parent = host,
				Attachment = function(id: number, _name: string): Attachment?
					return anchors[id]
				end,
			})
			local clock = 1
			local function run(frames: number)
				for _ = 1, frames do
					clock += 1 / 30
					bars:Step({ Now = clock, Dt = 1 / 30, Camera = camera, Aiming = false })
				end
			end
			local function team(): { [number]: any }
				local list = {}
				for _, entry in bars:Inspect().Team do
					list[entry.Id] = entry
				end
				return list
			end
			local function ids(views: { any }): { number }
				local list = {}
				for _, entry in views do
					table.insert(list, entry.Id)
				end
				return list
			end
			-- everyone at full health: no teammate bar
			run(3)
			t.expect(#bars:Inspect().Team).toBe(0)
			-- 3 and 5 get hurt: both show over their heads, in the team's ink, with their names; never as enemy bars
			store:ApplyAttribute(3, ATTR.HP, 60)
			store:ApplyAttribute(5, ATTR.HP, 150)
			run(30)
			local view = team()
			t.expect(ids(bars:Inspect().Team)).toEqual({ 3, 5 })
			t.expect(ids(bars:Inspect().Bars)).toEqual({})
			t.expect(view[3].Fill).toBeCloseTo(0.3, 0.02)
			t.expect(view[5].Fill).toBeCloseTo(0.75, 0.02)
			t.expect(view[3].Name).toBe("P3")
			t.expect(view[3].Shown).toBe(1)
			t.expect(view[3].Tint).toBe(store:TeamColor(1))
			local folder = host:FindFirstChild("EnemyHealthbars") :: Folder
			local teamBars = 0
			for _, billboard in folder:GetChildren() do
				if billboard:IsA("BillboardGui") and billboard.Enabled and string.sub(billboard.Name, 1, 7) == "TeamBar" then
					teamBars += 1
					t.expect(billboard.AlwaysOnTop).toBe(true)
					local gradient = (billboard:FindFirstChild("Fill", true) :: Instance):FindFirstChildOfClass("UIGradient")
					if gradient ~= nil then
						t.expect(gradient.Color.Keypoints[2].Value).toBe(store:TeamColor(1)) -- the ink, not the enemy salmon
					end
				end
			end
			t.expect(teamBars).toBe(2)
			-- 5 heals up: its bar shrinks away; 3 stays
			store:ApplyAttribute(5, ATTR.HP, 200)
			run(30)
			t.expect(ids(bars:Inspect().Team)).toEqual({ 3 })
			-- a wall between the viewer and 3 hides its bar (only with no real map loaded: a spec never touches one)
			if Workspace:FindFirstChild("ActiveMap") == nil then
				local map = Instance.new("Folder")
				map.Name = "ActiveMap"
				map.Archivable = false
				local wall = Instance.new("Part")
				wall.Anchored = true
				wall.Size = Vector3.new(6, 6, 1)
				wall.CFrame = camera.CFrame * CFrame.new(-2, 0, -10)
				wall.Parent = map
				map.Parent = Workspace
				run(30)
				t.expect(#bars:Inspect().Team).toBe(0)
				map:Destroy()
				run(30)
				t.expect(ids(bars:Inspect().Team)).toEqual({ 3 })
			end
			-- Hide drops every bar (the map, a menu, the death screen)
			bars:Hide()
			t.expect(#bars:Inspect().Team).toBe(0)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
		end)
	end)
end
"""
src = src.replace(old, new)
(HERE / "HudPolish.spec.lua").write_text(src)
print("ok", len(src))
