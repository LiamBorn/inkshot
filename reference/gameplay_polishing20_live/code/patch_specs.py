#!/usr/bin/env python3
"""GameplayPolishing2.0 live (2026-10-08): spec updates. received/*.spec.lua -> *.spec.lua."""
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


patch(
    "HudScreens.spec.lua",
    [
        (
            '''local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)
''',
            '''local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)
local Catalog = require(Controllers.UIController.Catalog)
local KeyHints = require(MatchHudFolder.KeyHints)
''',
        ),
        (
            '''			t.expect(view.Hints["Actions.ReloadKey"]).toBe("R")
			t.expect(view.Hints["Controls.SettingsKey"]).toBe("K")
''',
            '''			-- (2026-10-08, GameplayPolishing2.0) the key bar replaces the old hint row (Reload R): Grenade G, Leaderboard TAB
			t.expect(view.Hints["Actions.ReloadKey"]).toBe("(hidden)")
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe("G")
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("TAB")
			t.expect(view.Hints["Controls.SettingsKey"]).toBe("K")
''',
        ),
        (
            '''			t.expect(screen:Inspect().Hints["Actions.ReloadKey"]).toBe("(hidden)")
			screen:Destroy()
			host:Destroy()
		end)
''',
            '''			t.expect(screen:Inspect().Hints["Actions.ReloadKey"]).toBe("(hidden)")
			t.expect(screen:Inspect().Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe("(hidden)")
			screen:Destroy()
			host:Destroy()
		end)
''',
        ),
        (
            '''			t.expect(rows).toBe(5)
			screen:Destroy()
			host:Destroy()
		end)
	end)
''',
            '''			t.expect(rows).toBe(5)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-08, user request) Figma GameplayPolishing2.0 is the live feed: the design's pills, the gun drawn as on
		-- the weapon bar (its white sketch), killer and victim in their full team inks, the three centred as one group.
		t.it("(2026-10-08) draws GameplayPolishing2.0 feed pills: names in team ink around the gun's white sketch", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			local template = feedFrame:FindFirstChild("Kill1") :: GuiObject
			t.expect(template:GetAttribute("FeedStyle")).toBe("Polishing2")
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			for index = 1, 2 do
				screen:OnElimination({
					VictimId = 2 * index,
					KillerId = 1,
					AssistIds = {},
					SourceKind = "Weapon",
					WeaponId = "InkAK",
					Position = Vector3.zero,
					ServerTime = index,
					Headshot = false,
				}, 1)
			end
			screen:Step(frame(1.5))
			t.expect(screen:Inspect().Feed).toEqual({ "P1 > InkAK > P2", "P1 > InkAK > P4" })
			local rows: { GuiObject } = {}
			for _, row in feedFrame:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					table.insert(rows, row)
				end
			end
			t.expect(#rows).toBe(2)
			for _, row in rows do
				local any = row :: any
				-- both names in their team's ink (the victim no longer greyed)
				t.expect(any.Killer.Text.TextColor3).toBe(LIME:Lerp(Color3.new(1, 1, 1), 0.25))
				t.expect(any.Victim.Text.TextColor3).toBe(MAGENTA:Lerp(Color3.new(1, 1, 1), 0.25))
				-- the viewer's own splats: outlined yellow
				t.expect(any.Outline:FindFirstChildOfClass("UIStroke").Color).toBe(Color3.fromRGB(255, 226, 64))
				local view = (row:FindFirstChild("Weapon") :: Instance):FindFirstChild("WeaponView") :: ViewportFrame?
				t.expect(view).never.toBeNil()
				if view ~= nil then
					t.expect(view.Ambient).toBe(Color3.new(1, 1, 1)) -- the sketch's flat white
					t.expect(view.LightColor).toBe(Color3.new(0, 0, 0))
				end
				-- killer | gun | victim, left to right, in the pill
				local killer, weapon, victim = any.Killer :: GuiObject, any.Weapon :: GuiObject, any.Victim :: GuiObject
				t.expect(killer.Position.X.Scale + killer.Size.X.Scale / 2 <= weapon.Position.X.Scale - weapon.Size.X.Scale / 2 + 1e-6).toBe(true)
				t.expect(weapon.Position.X.Scale + weapon.Size.X.Scale / 2 <= victim.Position.X.Scale - victim.Size.X.Scale / 2 + 1e-6).toBe(true)
			end
			-- the rows stack down from the template row's own (centre-anchored) place, one Kill1 -> Kill2 step apart
			-- (the older row slides down one step as the new one comes in)
			local step = (feedFrame:FindFirstChild("Kill2") :: GuiObject).Position.Y.Scale - template.Position.Y.Scale
			task.wait(0.4)
			table.sort(rows, function(a, b)
				return a.Position.Y.Scale < b.Position.Y.Scale
			end)
			t.expect(rows[1].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale, 1e-6)
			t.expect(rows[2].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale + step, 1e-6)
			t.expect(rows[1].AnchorPoint).toBe(Vector2.new(0.5, 0.5))
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-08) centres a pill's killer, gun and victim as one group; long names share the room", function()
			-- short names keep their widths; the group stays centred (a wider killer moves it left by half as much)
			local left, killer, victim = GameplayScreen.feedGroup(0.1, 0.3, 0.17)
			t.expect(killer).toBe(0.1)
			t.expect(victim).toBe(0.3)
			local wider = GameplayScreen.feedGroup(0.2, 0.3, 0.17)
			t.expect(wider).toBeCloseTo(left - 0.05, 1e-9)
			-- a long victim: the short killer keeps its width, the victim gets the rest, inside the pill's straight part
			local left2, killer2, victim2 = GameplayScreen.feedGroup(0.1, 0.9, 0.17)
			t.expect(killer2).toBe(0.1)
			t.expect(victim2 < 0.9).toBe(true)
			t.expect(1 - 2 * left2 <= 0.92 + 1e-9).toBe(true) -- the group's width, clear of the pill's round ends
			-- two long names: half each, the same room
			local left3, killer3, victim3 = GameplayScreen.feedGroup(0.6, 0.7, 0.17)
			t.expect(killer3).toBeCloseTo(victim3, 1e-9)
			t.expect(killer3 + victim3).toBeCloseTo(killer2 + victim2, 1e-9)
			t.expect(left3).toBeCloseTo(left2, 1e-9)
		end)

		-- (2026-10-08, user request) GameplayPolishing2.0: the gun in hand on the dark plate, its name underneath in the
		-- game's font; the Grenade / Leaderboard bar under it. PC / console; touch keeps the tappable slot row.
		t.it("(2026-10-08) shows the gun in hand and its name on the plate (PC / pad); the slot row on touch", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local store = world(3) -- slot 2 (InkPistol) in hand
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			local panel = view.Panel
			t.expect(panel).never.toBeNil()
			if panel == nil then
				return
			end
			t.expect(panel.Weapon).toBe("InkPistol")
			t.expect(panel.Name).toBe(Catalog.weapon("InkPistol").Name)
			t.expect(panel.Name ~= "").toBe(true)
			t.expect(panel.Shown).toBe(true)
			t.expect(view.LoadoutShown).toBe(false) -- the plate replaces the slot column
			t.expect(root.WeaponPanel.GunName.Text.FontFace.Family).toBe("rbxasset://fonts/families/FredokaOne.json")
			t.expect(root.WeaponPanel.GunName.Shadow.Text).toBe(panel.Name)
			if WeaponIcon.HasModel("InkPistol") then
				local gun = root.WeaponPanel.Gun:FindFirstChild("WeaponView") :: ViewportFrame?
				t.expect(gun).never.toBeNil()
				if gun ~= nil then
					t.expect(gun.Ambient).toBe(Color3.new(1, 1, 1))
					t.expect(gun.LightColor).toBe(Color3.new(0, 0, 0))
					t.expect(gun.ImageTransparency).toBe(0)
				end
			end
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "KeyboardMouse"))
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("TAB")
			-- another gun in hand: the plate follows and pops
			store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
			screen:Step(frame(2))
			t.expect((screen:Inspect().Panel :: any).Weapon).toBe("InkAK")
			t.expect((screen:Inspect().Panel :: any).Name).toBe(Catalog.weapon("InkAK").Name)
			if not UiFx.IsReducedMotion() then
				t.expect(root.WeaponPanel.Gun.PanelPop.Scale < 1).toBe(true)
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
			-- a pad: the pad's keys
			local pad = frame(4)
			pad.Device = "Gamepad"
			screen:Step(pad)
			view = screen:Inspect()
			t.expect(view.LoadoutShown).toBe(false)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("VIEW")
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "Gamepad"))
			screen:Destroy()
			host:Destroy()
		end)
	end)
''',
        ),
    ],
)

patch(
    "HudPolish.spec.lua",
    [
        (
            '''				"Top.TopBar", "Top.Roster", "Top.GoalLabel", "Controls", "Actions.ReloadKey", "Actions.MapKey",
			}''',
            '''				"Top.TopBar", "Top.Roster", "Top.GoalLabel", "Controls", "WeaponPanel", "KeyBar",
			}''',
        ),
        (
            '''			-- (user requests) Reload sits in the bottom-right corner, and the Settings, 1, 2, 3 and Reload key caps
			-- share one right edge (one column of keys on the right)
			local reload = rectOf("Actions.ReloadKey") :: Rect
			t.expect(reload.Width).toBeCloseTo(151, 0.5)
			local column = (rectOf("Controls.SettingsKey.Keycap") :: Rect).Max.X
			for _, path in { "Loadout.Item1Btn.Keycap", "Loadout.Item2Btn.Keycap", "Loadout.Item3Btn.Keycap", "Actions.ReloadKey.Keycap" } do
				t.expect((rectOf(path) :: Rect).Max.X).toBeCloseTo(column, 0.5)
			end
			t.expect(reload.Max.X > 1880).toBe(true) -- still the bottom-right corner
''',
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
			t.expect(keyBar.Max.Y < 1080).toBe(true)
			t.expect((screen:FindFirstChild("Actions") :: GuiObject).Visible).toBe(false)
			t.expect(rectOf("Actions.ReloadKey.Keycap") ~= nil).toBe(true)
			local column = (rectOf("Controls.SettingsKey.Keycap") :: Rect).Max.X
			for _, path in { "Loadout.Item1Btn.Keycap", "Loadout.Item2Btn.Keycap", "Loadout.Item3Btn.Keycap" } do
				t.expect((rectOf(path) :: Rect).Max.X).toBeCloseTo(column, 0.5)
			end
			-- a full feed (5 pills, the Kill1 -> Kill2 step apart) stays clear of the Settings hint and of the plate
			local first = rectOf("KillFeed.Kill1") :: Rect
			local second = rectOf("KillFeed.Kill2") :: Rect
			local fifth = first.Max.Y + 4 * (second.Min.Y - first.Min.Y)
			t.expect(first.Width).toBeCloseTo(380, 0.5)
			t.expect(first.Height).toBeCloseTo(48, 0.5)
			t.expect(fifth < (rectOf("Controls.SettingsKey") :: Rect).Min.Y).toBe(true)
			t.expect(fifth < plate.Min.Y).toBe(true)
''',
        ),
        (
            '''			for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "Minimap", "EnemyHealthbar", "IncomingShot" } do''',
            '''			for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "Minimap", "EnemyHealthbar", "IncomingShot", "KillFeed", "WeaponPanel", "KeyBar" } do''',
        ),
    ],
)
