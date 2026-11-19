#!/usr/bin/env python3
"""Points feed entrance + layout (2026-10-08): received/HudScreens.spec.lua -> HudScreens.spec.lua."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
src = (HERE / "received" / "HudScreens.spec.lua").read_text()


def sub(old: str, new: str, count: int = 1):
    global src
    found = src.count(old)
    if found != count:
        sys.exit(f"expected {count} x {old[:70]!r}, found {found}")
    src = src.replace(old, new)


sub(
    '''			screen:OnKill(7, "P7", KillRewards.forSplat(false, 1, nil), 7)
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated P7")
			host:Destroy()
		end)
	end)
''',
    '''			screen:OnKill(7, "P7", KillRewards.forSplat(false, 1, nil), 7)
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated P7")
			host:Destroy()
		end)

		-- (2026-10-08, the user's reference video 3) the line decodes left to right (no slam), the number flashes
		-- yellow, the bonus rows pop in one after another, the number counts up from the start
		t.it("(2026-10-08) brings the points feed in like the reference: decoding line, yellow flash, rows one by one", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local label = feed.KillRow.Line.Label
			local streak = ProgressionConfig.KillBonuses.DominatingStreak
			local reward = KillRewards.forSplat(true, streak, nil) -- two bonus rows
			local name = "Eliminated P4"
			screen:OnKill(4, "P4", reward, 1)
			local function at(time: number)
				screen:Step({ Dt = 1 / 60, Now = 1 + time, Camera = camera })
			end
			-- no slam: the line stays its own size
			t.expect(feed.KillRow.Line:FindFirstChild("FeedSlam")).toBeNil()
			-- halfway through the decode: some letters white, a few dark ones ahead, the rest not drawn; the whole
			-- text is laid out (the label's text is the full line)
			at(CombatTextScreen.FeedReveal / 2)
			local shown = screen:Inspect().FeedReveal
			t.expect(shown > 0 and shown < utf8.len(name)).toBe(true)
			t.expect(label.Text.RichText).toBe(true)
			t.expect(string.find(label.Text.Text, '<font color="#', 1, true) ~= nil).toBe(true)
			t.expect(label.Shadow.Text).toBe(name)
			t.expect(label.Shadow.MaxVisibleGraphemes).toBe(shown)
			-- the number flashes yellow first, then goes back to its colour
			at(0.01)
			local flash = feed.KillRow.Line.Points.Text.TextColor3
			t.expect(flash.R > 0.9 and flash.G > 0.8 and flash.B < 0.5).toBe(true)
			-- the first bonus row pops in at FeedRowStart, the second FeedRowGap later
			local rows = { feed.BonusRow1, feed.BonusRow2 }
			at(CombatTextScreen.FeedRowStart - 0.01)
			t.expect(rows[1].Label.Text.TextTransparency).toBeCloseTo(1, 1e-3)
			at(CombatTextScreen.FeedRowStart + 0.05)
			t.expect(rows[1].Label.Text.TextTransparency < 0.5).toBe(true)
			at(CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap + 0.002)
			t.expect(rows[2].Label.Text.TextTransparency > 0.5).toBe(true)
			-- the number counts up from the start: past the splat's coins before the decode ends
			at(CombatTextScreen.FeedReveal)
			local partly = tonumber(string.match(screen:Inspect().FeedPoints, "%d+")) :: number
			t.expect(partly > reward.Splat).toBe(true)
			-- all decoded and counted
			at(CombatTextScreen.FeedCount + 0.1)
			local view = screen:Inspect()
			t.expect(view.FeedReveal).toBe(-1)
			t.expect(label.Text.Text).toBe(name)
			t.expect(view.FeedPoints).toBe("+" .. reward.Total .. "p")
			t.expect(feed.KillRow.Line.Points.Text.TextColor3).toBe(Color3.new(1, 1, 1))
			for _, row in rows do
				t.expect(row.Label.Text.MaxVisibleGraphemes).toBe(-1)
				t.expect(row.Label.Text.TextTransparency).toBeCloseTo(0, 1e-3)
			end
			-- reduced motion: everything at once
			UiFx.Configure({ ReducedMotion = true })
			screen:OnKill(5, "P5", reward, 10)
			screen:Step({ Dt = 1 / 60, Now = 10, Camera = camera })
			t.expect(screen:Inspect().FeedReveal).toBe(-1)
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. reward.Total .. "p")
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-08, user request: the "+Np" bar must not clip any other frame or button)
		t.it("(2026-10-08) keeps the points feed clear of the HUD's parts, even with a long name", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local combat = if folder ~= nil then folder:FindFirstChild("CombatTextScreen") else nil
			local hud = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
			if combat == nil or hud == nil then
				t.fail("no CombatTextScreen / GameplayHUDScreen template")
				return
			end
			-- a part's rect in design pixels (both screens are 1920 x 1080 designs)
			local function rectOf(screen: Instance, path: string): Rect?
				local node: Instance? = screen:FindFirstChild("Screen")
				local min, size = Vector2.zero, Vector2.new(1920, 1080)
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
					if node == nil or not node:IsA("GuiObject") then
						return nil
					end
					local g = node :: GuiObject
					local s = Vector2.new(g.Size.X.Scale * size.X + g.Size.X.Offset, g.Size.Y.Scale * size.Y + g.Size.Y.Offset)
					local c = min + Vector2.new(g.Position.X.Scale * size.X + g.Position.X.Offset, g.Position.Y.Scale * size.Y + g.Position.Y.Offset)
					min = c - s * g.AnchorPoint
					size = s
				end
				return Rect.new(min, min + size)
			end
			local feedRect = rectOf(combat, "PointsFeed") :: Rect
			local feedNode = (combat:FindFirstChild("Screen") :: Instance):FindFirstChild("PointsFeed") :: Instance
			local function limitOf(row: string): number
				local node = feedNode:FindFirstChild(row)
				local own = if node ~= nil then node:GetAttribute("MaxRight") else nil
				return own or feedNode:GetAttribute("MaxRight") or CombatTextScreen.FeedMaxRight
			end
			local maxRight = limitOf("KillRow")
			-- a full kill feed (5 pills, the Kill1 -> Kill2 step apart)
			local kill1 = rectOf(hud, "KillFeed.Kill1") :: Rect
			local kill2 = rectOf(hud, "KillFeed.Kill2") :: Rect
			local feed5 = Rect.new(kill1.Min, Vector2.new(kill1.Max.X, kill1.Max.Y + 4 * (kill2.Min.Y - kill1.Min.Y)))
			local others: { [string]: Rect? } = {
				KillFeed = feed5,
				Settings = rectOf(hud, "Controls.SettingsKey"),
				Crosshair = rectOf(hud, "Crosshair"),
				WeaponPanel = rectOf(hud, "WeaponPanel"),
				KeyBar = rectOf(hud, "KeyBar"),
				Abilities = rectOf(hud, "Abilities"),
				TopBar = rectOf(hud, "Top.TopBar"),
				Roster = rectOf(hud, "Top.Roster"),
				Minimap = rectOf(hud, "Minimap"),
			}
			-- each row as far right as its label may grow (MaxRight feed widths from the feed's left edge)
			for _, row in { "KillRow", "BonusRow1", "BonusRow2" } do
				local rect = rectOf(combat, "PointsFeed." .. row)
				if rect == nil then
					continue
				end
				local r = rect :: Rect
				local reach = Rect.new(Vector2.new(math.min(r.Min.X, feedRect.Min.X), r.Min.Y), Vector2.new(feedRect.Min.X + feedRect.Width * limitOf(row), r.Max.Y))
				t.expect(reach.Max.X < 1920).toBe(true)
				for name, other in others do
					if other ~= nil then
						local o = other :: Rect
						local overlap = reach.Min.X < o.Max.X and o.Min.X < reach.Max.X and reach.Min.Y < o.Max.Y and o.Min.Y < reach.Max.Y
						t.expect(if overlap then row .. " x " .. name else "clear").toBe("clear")
					end
				end
			end
			-- a very long name: the label stops at MaxRight (its text scales down)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui ~= nil then
				local screen = CombatTextScreen.new(gui)
				screen:OnKill(4, string.rep("W", 40), KillRewards.forSplat(false, 1, nil), 1)
				screen:Step({ Dt = 1 / 60, Now = 2, Camera = Workspace.CurrentCamera })
				local copyRect = rectOf(gui, "PointsFeed.KillRow.Line.Label") :: Rect
				t.expect(copyRect.Max.X <= feedRect.Min.X + feedRect.Width * maxRight + 0.5).toBe(true)
				host:Destroy()
			end
		end)
	end)
''',
)

(HERE / "HudScreens.spec.lua").write_text(src)
print("ok", len(src))
