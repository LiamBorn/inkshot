#!/usr/bin/env python3
"""Weapon list on the plate (2026-10-08): spec updates. received/*.spec.lua -> *.spec.lua."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent


def patch(name: str, edits):
    src = (HERE / "received" / name).read_text()
    for old, new in edits:
        found = src.count(old)
        if found != 1:
            sys.exit(f"{name}: expected 1 x {old[:70]!r}, found {found}")
        src = src.replace(old, new)
    (HERE / name).write_text(src)
    print("ok", name, len(src))


def between(src_name: str, start: str, end: str) -> str:
    src = (HERE / "received" / src_name).read_text()
    a = src.index(start)
    b = src.index(end, a)
    return src[a:b]


old_panel_test = between(
    "HudScreens.spec.lua",
    '''		-- (2026-10-08, user request) GameplayPolishing2.0: the gun in hand on the dark plate''',
    '''	t.describe("CombatTextScreen", function()''',
)

new_panel_test = '''		-- (2026-10-08, user requests) GameplayPolishing2.0's dark plate lists every gun, as the user's reference image:
		-- each slot's sketch with its key on the right; the gun in hand white at full size, the plate behind it and its
		-- name underneath (the game's font); the others faded and smaller. The Grenade / Leaderboard bar under it.
		-- PC / console; touch keeps the tappable slot row.
		t.it("(2026-10-08) lists every gun on the plate: the one in hand white with the plate and its name, the others faded", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			-- the slide needs TweenService running: Studio's Edit mode pauses it while its view is not drawn
			local probe = Instance.new("NumberValue")
			TweenService:Create(probe, TweenInfo.new(0.03, Enum.EasingStyle.Linear), { Value = 1 }):Play()
			task.wait(0.12)
			local tweensRun = probe.Value > 0.5
			probe:Destroy()
			local root = gui:FindFirstChild("Screen") :: any
			local list = root.WeaponPanel
			local store = world(3) -- InkAK / InkPistol / InkGrenade, slot 2 (InkPistol) in hand
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			local panel = view.Panel
			t.expect(panel).never.toBeNil()
			if panel == nil then
				return
			end
			t.expect(panel.Slots).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(panel.Keys).toEqual({ "1", "2", "3" })
			t.expect(panel.Active).toBe(2)
			t.expect(panel.Weapon).toBe("InkPistol")
			t.expect(panel.Name).toBe(Catalog.weapon("InkPistol").Name)
			t.expect(panel.Name ~= "").toBe(true)
			t.expect(panel.Shown).toBe(true)
			t.expect(view.LoadoutShown).toBe(false) -- the plate's list replaces the slot column
			-- the plate and the name sit on the gun in hand; the name in the game's font
			t.expect(list.Highlight.Position).toBe(list.Slot2.Position)
			t.expect(list.Highlight.GunName.Text.FontFace.Family).toBe("rbxasset://fonts/families/FredokaOne.json")
			t.expect(list.Highlight.GunName.Shadow.Text).toBe(panel.Name)
			-- the gun in hand white at full size, the others faded (the weapon bar's idle look) and smaller
			local function look(index: number): (ViewportFrame?, number)
				local slot = list["Slot" .. index]
				return slot.Gun:FindFirstChild("WeaponView") :: ViewportFrame?, slot.Gun.SlotScale.Scale
			end
			for index, weaponId in { "InkAK", "InkPistol", "InkGrenade" } do
				if not WeaponIcon.HasModel(weaponId) then
					continue
				end
				local gun, scale = look(index)
				t.expect(gun).never.toBeNil()
				if gun ~= nil then
					t.expect(gun.Ambient).toBe(Color3.new(1, 1, 1)) -- the sketch
					t.expect(gun.LightColor).toBe(Color3.new(0, 0, 0))
					if index == 2 then
						t.expect(gun.ImageColor3).toBe(Color3.new(1, 1, 1))
						t.expect(gun.ImageTransparency).toBe(0)
						t.expect(scale).toBe(1)
					else
						t.expect(gun.ImageTransparency > 0.2).toBe(true)
						t.expect(gun.ImageColor3 ~= Color3.new(1, 1, 1)).toBe(true)
						t.expect(scale < 1).toBe(true)
					end
				end
			end
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "KeyboardMouse"))
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("TAB")
			-- another gun in hand: the plate slides to it, the name pops, the guns swap looks
			store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
			screen:Step(frame(2))
			view = screen:Inspect()
			t.expect((view.Panel :: any).Active).toBe(1)
			t.expect((view.Panel :: any).Weapon).toBe("InkAK")
			t.expect((view.Panel :: any).Name).toBe(Catalog.weapon("InkAK").Name)
			if WeaponIcon.HasModel("InkAK") then
				t.expect((look(1) :: ViewportFrame).ImageTransparency).toBe(0)
			end
			if WeaponIcon.HasModel("InkPistol") then
				t.expect((look(2) :: ViewportFrame).ImageTransparency > 0.2).toBe(true)
			end
			t.expect(list.Highlight.GunName.PanelPop.Scale < 1).toBe(true)
			if tweensRun then
				task.wait(0.4)
				t.expect(list.Highlight.Position.Y.Scale).toBeCloseTo(list.Slot1.Position.Y.Scale, 1e-3)
				local _, inHand = look(1)
				local _, idle = look(2)
				t.expect(inHand).toBeCloseTo(1, 1e-3)
				t.expect(idle < 1).toBe(true)
			end
			-- the map open on PC: the bar steps aside, the plate stays (as the slot column did)
			screen:SetMapOpen(true)
			t.expect(root.KeyBar.Visible).toBe(false)
			t.expect(root.WeaponPanel.Visible).toBe(true)
			screen:SetMapOpen(false)
			t.expect(root.KeyBar.Visible).toBe(true)
			-- touch: the tappable slot row, no plate, no bar
			local touch = frame(3)
			touch.Device = "Touch"
			screen:Step(touch)
			view = screen:Inspect()
			t.expect((view.Panel :: any).Shown).toBe(false)
			t.expect(view.LoadoutShown).toBe(true)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("(hidden)")
			-- a pad: the pad's keys (a slot without a pad key shows none)
			local pad = frame(4)
			pad.Device = "Gamepad"
			screen:Step(pad)
			view = screen:Inspect()
			t.expect(view.LoadoutShown).toBe(false)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("VIEW")
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "Gamepad"))
			for index = 1, 3 do
				local key = KeyHints.text("Slot" .. index, "Gamepad")
				t.expect((view.Panel :: any).Keys[index]).toBe(if key ~= "" then key else "(hidden)")
			end
			-- an empty slot is left out
			store:ApplyAttribute(1, ATTR.WeaponUtility, "")
			screen:Step(frame(5))
			t.expect((screen:Inspect().Panel :: any).Slots[3]).toBe("(hidden)")
			UiFx.ResetConfiguration()
			screen:Destroy()
			host:Destroy()
		end)
	end)

'''

patch(
    "HudScreens.spec.lua",
    [
        (
            '''			-- the rows stack down from the template row's own (centre-anchored) place, one Kill1 -> Kill2 step apart
			-- (the older row slides down one step as the new one comes in)
			local step = (feedFrame:FindFirstChild("Kill2") :: GuiObject).Position.Y.Scale - template.Position.Y.Scale
			task.wait(0.4)
			table.sort(rows, function(a, b)
				return a.Position.Y.Scale < b.Position.Y.Scale
			end)
			t.expect(rows[1].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale, 1e-6)
			t.expect(rows[2].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale + step, 1e-6)
			t.expect(rows[1].AnchorPoint).toBe(Vector2.new(0.5, 0.5))''',
            '''			-- the rows stack down from the template row's own (centre-anchored) place, one Kill1 -> Kill2 step apart
			-- (the older row slides down one step as the new one comes in: only checked while Studio draws, as
			-- Edit mode pauses TweenService when its view is not drawn)
			local step = (feedFrame:FindFirstChild("Kill2") :: GuiObject).Position.Y.Scale - template.Position.Y.Scale
			local probe = Instance.new("NumberValue")
			TweenService:Create(probe, TweenInfo.new(0.03, Enum.EasingStyle.Linear), { Value = 1 }):Play()
			task.wait(0.4)
			local tweensRun = probe.Value > 0.5
			probe:Destroy()
			table.sort(rows, function(a, b)
				return a.Position.Y.Scale < b.Position.Y.Scale
			end)
			t.expect(rows[1].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale, 1e-6)
			if tweensRun then
				t.expect(rows[2].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale + step, 1e-6)
			end
			t.expect(rows[1].AnchorPoint).toBe(Vector2.new(0.5, 0.5))''',
        ),
        (old_panel_test, new_panel_test),
    ],
)

patch(
    "HudPolish.spec.lua",
    [
        (
            '''			-- (2026-10-08, user request, GameplayPolishing2.0) the bottom-right corner: the gun-in-hand plate (Figma's
			-- 320 x 102 at (1564, 722)) and under it the Grenade / Leaderboard bar, its right end on the plate's; the
			-- old hint row (Reload) is hidden (InkWarning still copies its key cap); the slot column's caps keep
			-- Settings' right edge (the column shows on touch only, as a row)
			local plate = rectOf("WeaponPanel") :: Rect
			t.expect(plate.Width).toBeCloseTo(320, 0.5)
			t.expect(plate.Height).toBeCloseTo(102, 0.5)
			t.expect(plate.Min.X).toBeCloseTo(1564, 0.5)
			local keyBar = rectOf("KeyBar") :: Rect
			t.expect(keyBar.Max.X).toBeCloseTo(plate.Max.X, 1.5)
			t.expect(keyBar.Height).toBeCloseTo(50, 0.5)
			t.expect(keyBar.Min.Y > plate.Max.Y).toBe(true)
			t.expect(keyBar.Max.Y < 1080).toBe(true)''',
            '''			-- (2026-10-08, user requests, GameplayPolishing2.0) the bottom-right corner: the plate's list of guns (three
			-- 320 x 102 slots, the plate - Figma's 320 x 102 - on the one in hand) and under it the Grenade / Leaderboard
			-- bar, its right end on the list's; the old hint row (Reload) is hidden (InkWarning still copies its key
			-- cap); the slot column's caps keep Settings' right edge (the column shows on touch only, as a row)
			local plate = rectOf("WeaponPanel") :: Rect
			t.expect(plate.Width).toBeCloseTo(320, 0.5)
			t.expect(plate.Max.X).toBeCloseTo(1884, 0.5)
			local highlight = rectOf("WeaponPanel.Highlight") :: Rect
			t.expect(highlight.Width).toBeCloseTo(320, 0.5)
			t.expect(highlight.Height).toBeCloseTo(102, 0.5)
			local previous: Rect? = nil
			for index = 1, 3 do
				local slot = rectOf("WeaponPanel.Slot" .. index) :: Rect
				t.expect(slot.Height).toBeCloseTo(102, 0.5)
				if previous ~= nil then
					t.expect(slot.Min.Y >= (previous :: Rect).Max.Y - 0.5).toBe(true) -- stacked, not overlapping
				end
				local gun = rectOf("WeaponPanel.Slot" .. index .. ".Gun") :: Rect
				local key = rectOf("WeaponPanel.Slot" .. index .. ".Key") :: Rect
				t.expect(key.Min.X >= gun.Max.X).toBe(true) -- the key right of the gun
				previous = slot
			end
			local keyBar = rectOf("KeyBar") :: Rect
			t.expect(keyBar.Max.X).toBeCloseTo(plate.Max.X, 1.5)
			t.expect(keyBar.Height).toBeCloseTo(50, 0.5)
			t.expect(keyBar.Min.Y > plate.Max.Y).toBe(true)
			t.expect(keyBar.Max.Y < 1080).toBe(true)''',
        ),
    ],
)
