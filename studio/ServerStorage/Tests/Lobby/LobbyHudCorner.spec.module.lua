--!strict
-- Lobby/LobbyHudCorner (2026-11-02, LobbyHUDNewPolished build: reference/lobby_hud_polished/build/CONTRACT.md §3.2,
-- build/corner/CHANGES.md): LobbyScreen.HudCorner on its own (no HudPolished), on a script-free copy of
-- Drafts.LobbyScreen_Polished (or the live LobbyScreen once it carries Version "LobbyHUDNewPolished"), else on a fake tree
-- built from the contract's design numbers. Its clock only moves with Step(now, dt) (60 fps here), Players = false: the
-- roster and stats come from SetRoster / SetStats. Cases: the API and lifecycle, top 4 + you and the roster motion,
-- the status thresholds / texts / reflow, the top bar (rest, hover, open, names, Soon!, Settings, close, touch taps,
-- stays open), both layout links and the touch targets at PC / phone / tablet / TV, the ▶ slide and its session memory,
-- the opening / quick pop / exit / focus timings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local HudCorner = require(Controllers.LobbyController.Screens.LobbyScreen.HudCorner)

local KEYS = { "Close", "Settings", "News", "DailyRewards", "Codes", "PlaytimeRewards" }
local GREY = Color3.fromRGB(201, 203, 207)
local GREEN = Color3.fromRGB(31, 178, 74)
local YELLOW = Color3.fromRGB(255, 196, 40)
local RED = Color3.fromRGB(255, 90, 72)

-- ------------------------------------------------------------------ the screen
-- the live LobbyScreen once it is this design (after the swap), else the draft (before it)
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LobbyHUDNewPolished" then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Polished") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
end

-- the contract's tree (CONTRACT §2) at the Figma / preview positions (design px)
local function fakeTree(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyScreen"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Version", "LobbyHUDNewPolished")
	gui:SetAttribute("StatusStyle", "Figma")
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.BackgroundTransparency = 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.Parent = gui
	local SCREEN = { 960, 540, 1920, 1080 }
	local fred = Font.fromEnum(Enum.Font.FredokaOne)
	local mont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
	local function add(parent: Instance, pr: { number }, class: string, name: string, cx: number, cy: number, w: number, h: number): (any, { number })
		local inst: any = Instance.new(class)
		inst.Name = name
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.Position = UDim2.fromScale((cx - (pr[1] - pr[3] / 2)) / pr[3], (cy - (pr[2] - pr[4] / 2)) / pr[4])
		inst.Size = UDim2.fromScale(w / pr[3], h / pr[4])
		inst.BackgroundTransparency = 1
		inst.Parent = parent
		return inst, { cx, cy, w, h }
	end
	local function text(parent: Instance, pr: { number }, name: string, s: string, left: number, cy: number, w: number, h: number, color: Color3, transparency: number, font: Font): any
		local label = add(parent, pr, "TextLabel", name, left + w / 2, cy, w, h)
		label.Text = s
		label.TextScaled = true
		label.FontFace = font
		label.TextColor3 = color
		label.TextTransparency = transparency
		return label
	end
	local function corner(inst: Instance, radius: number)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = inst
	end
	local white = Color3.new(1, 1, 1)
	-- Status (Server Status 1456:210)
	local status, sr = add(screen, SCREEN, "Frame", "Status", 1676.5, 39, 419, 26)
	text(status, sr, "Region", "Los Angeles", 1468.14, 39.6, 106, 19.9, GREY, 0.45, mont)
	local pin = add(status, sr, "ImageLabel", "Pin", 1590.36, 40.52, 15, 21)
	pin.ImageTransparency = 0.45
	text(status, sr, "Ping", "62ms", 1621.74, 39.6, 60, 25.7, GREY, 0.45, mont)
	text(status, sr, "Fps", "60 FPS", 1687.02, 39.6, 77, 25.7, GREEN, 0.25, mont)
	text(status, sr, "Version", "Version 0.41", 1765.48, 39.6, 118.28, 22.9, GREY, 0.45, mont)
	-- Players (Leaderboard 1443:69)
	local players, pr = add(screen, SCREEN, "Frame", "Players", 1713, 198.5, 348, 249)
	add(players, pr, "ImageButton", "Arrow", 1556.8, 97.7, 35, 42)
	local header, hr = add(players, pr, "Frame", "Header", 1713.16, 96.08, 264, 42)
	add(header, hr, "ImageLabel", "Bar", 1713.16, 96.08, 264, 42)
	text(header, hr, "Title", "PLAYERS [25 / 25]", 1596.52, 94.5, 124, 17.3, white, 0, fred)
	add(header, hr, "ImageLabel", "Trophy", 1801.14, 94, 34, 34)
	local slots = {
		{ 1581.16, 117.08, 264, 42, 136 },
		{ 1576.16, 160.08, 269, 42, 179 },
		{ 1576.16, 203.08, 269, 42, 222 },
		{ 1576.16, 246.08, 269, 42, 265 },
		{ 1578.16, 287.08, 267, 42, 306 },
	}
	for i, s in slots do
		local slot, slr = add(players, pr, "Frame", "Slot" .. i, s[1] + s[3] / 2, s[2] + s[4] / 2, s[3], s[4])
		slot.ZIndex = 2
		add(slot, slr, "ImageLabel", "Bar", s[1] + s[3] / 2, s[2] + s[4] / 2, s[3], s[4])
		text(slot, slr, "PlayerName", "LiamBorn", 1596.75, s[5], 64, 17.3, white, 0, fred)
		text(slot, slr, "Wins", "10", 1794.15, s[5], 14, 17.3, white, 0, fred)
	end
	local you = add(players, pr, "ImageLabel", "YouBar", 1719.16, 224.08, 342, 44)
	you.ZIndex = 3
	-- TopBar (1522:1791)
	local top, tr = add(screen, SCREEN, "Frame", "TopBar", 1744, 61, 194, 64)
	local pill = add(top, tr, "Frame", "Pill", 1744, 46, 194, 34)
	pill.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
	pill.BackgroundTransparency = 0.05
	corner(pill, 17)
	local close = add(top, tr, "TextButton", "CloseBtn", 1824, 46, 30, 30)
	close.Text = "X"
	close.FontFace = fred
	close.TextColor3 = white
	close.TextScaled = true
	for i, key in { "Settings", "News", "DailyRewards", "Codes", "PlaytimeRewards" } do
		local x = 1824 - 32 * i
		local button, br = add(top, tr, "ImageButton", key .. "Btn", x, 46, 30, 30)
		local hover = add(button, br, "Frame", "Hover", x, 46, 30, 30)
		hover.BackgroundColor3 = Color3.fromRGB(201, 201, 201)
		hover.BackgroundTransparency = 0.25
		corner(hover, 15)
		local size = if key == "Codes" then 24 elseif key == "PlaytimeRewards" then 28 else 30
		add(button, br, "ImageLabel", "Icon", x, 46, size, size)
	end
	local tip, tipR = add(top, tr, "Frame", "Tip", 1792, 77, 100, 32)
	add(tip, tipR, "ImageLabel", "Pointer", 1792, 65, 15, 8)
	local tipPill = add(tip, tipR, "Frame", "Pill", 1792, 80.9, 100, 24.2)
	tipPill.BackgroundColor3 = white
	tipPill.BackgroundTransparency = 0
	corner(tipPill, 15)
	text(tip, tipR, "Label", "Settings", 1752, 80.9, 80, 17.3, Color3.new(0, 0, 0), 0, fred)
	return gui
end

-- (2026-11-03 size pass, build/size/CHANGES.md) the live template's size switches (PlayersSize 1.3, TopBarSize 1.25)
-- are cleared on the working copy, so these cases test the Figma-size layout; "size switches" sets them itself
local SIZE_KEYS = { "HotbarSize", "SpawnSize", "PartySize", "PlayersSize", "TopBarSize", "StatusSize", "PlayersTextSize" }
local function source(): (ScreenGui, string)
	local found = template()
	if found ~= nil then
		local copy = ScreenCloner.CloneScreen(found, nil, 40)
		for _, key in SIZE_KEYS do
			copy:SetAttribute(key, nil)
		end
		copy:SetAttribute("TopBarAlign", nil) -- (2026-11-03) the corner layout; "TopBarAlign Leaderboard" sets it itself
		return copy, "template"
	end
	return fakeTree(), "fake"
end

-- CONTRACT §3.1 LayoutInfo
local function info(device: string, w: number, h: number): any
	return {
		Device = device,
		ViewSize = Vector2.new(w, h),
		Unit = h / 1080,
		Safe = if device == "TV" then 0.05 else 0,
		Factor = if device == "TV" then 1.12 else 1,
	}
end

type Calls = { Settings: number, Soon: { string } }

local function rosterOf(rows: { { any } }): { any }
	local list = {}
	for i, r in rows do
		table.insert(list, { Key = tostring(i), Name = r[1], Wins = r[2], You = r[3] == true })
	end
	return list
end

local ROSTER = { { "InkDasher", 14 }, { "SquidKid_7", 12 }, { "TurfLord", 9 }, { "SplatQueen", 8 }, { "NeonNarwhal", 7 }, { "GooGoblin", 6 }, { "LiamBorn", 3, true } }

-- a corner on a fresh copy, laid out for a device, its roster set before the first step (rows land at rest)
local function make(
	device: string?,
	w: number?,
	h: number?,
	setup: ((ScreenGui) -> ())?,
	extra: { [string]: any }? -- (2026-11-11, Update List D1) more lobby actions (News' Has / Open)
): (ScreenGui, any, Calls)
	local gui = source()
	if setup ~= nil then
		setup(gui)
	end
	local calls: Calls = { Settings = 0, Soon = {} }
	local actions = {
		Settings = function()
			calls.Settings += 1
		end,
		Soon = function(_button: GuiObject, what: string)
			table.insert(calls.Soon, what)
		end,
		Open = function() end,
		Deploy = function() end,
	}
	for key, value in extra or {} do
		(actions :: any)[key] = value
	end
	local corner = HudCorner.new(gui:FindFirstChild("Screen") :: GuiObject, { Actions = actions, Players = false })
	corner:Layout(info(device or "PC", w or 1920, h or 1080))
	corner:SetRoster(rosterOf(ROSTER))
	return gui, corner, calls
end

local function run(corner: any, from: number, seconds: number): number
	local t = from
	local frames = math.max(1, math.ceil(seconds * 60))
	for _ = 1, frames do
		t += seconds / frames
		corner:Step(t, seconds / frames)
	end
	return t
end

local function done(gui: ScreenGui, corner: any)
	corner:Destroy()
	gui:Destroy()
end

local function rowByName(i: any, name: string): any
	for _, r in i.Players.Rows do
		if r.Name == name and not r.Leaving then
			return r
		end
	end
	return nil
end

return function(t: TestKit.Context)
	local savedSession = HudCorner.Session.ListOut
	t.beforeEach(function()
		HudCorner.Session.ListOut = nil
	end)
	t.afterEach(function()
		HudCorner.Session.ListOut = savedSession
	end)

	t.describe("LobbyHudCorner API", function()
		t.it("has the contract's methods, reports itself and its pad stops, and leaves nothing behind", function()
			local gui, corner = make()
			for _, name in { "Layout", "Step", "PlayIntro", "QuickPop", "PlayExit", "SetFocus", "SetRoster", "SetStats", "GetPad", "Inspect", "Destroy" } do
				t.expect(type(corner[name])).toBe("function")
			end
			run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Design).toBe("Corner")
			t.expect(i.Device).toBe("PC")
			local screen = gui:FindFirstChild("Screen") :: Instance
			local pad = corner:GetPad()
			t.expect(pad.Gear).toBe(screen:FindFirstChild("TopBar"):FindFirstChild("SettingsBtn"))
			t.expect(#pad.Buttons).toBe(6)
			t.expect(pad.Arrow).toBe(screen:FindFirstChild("Players"):FindFirstChild("Arrow"))
			-- the template's slot texts hide (runtime rows glide between slots)
			t.expect((screen:FindFirstChild("Players"):FindFirstChild("Slot1") :: any).PlayerName.Visible).toBe(false)
			local runtime = 0
			for _, d in gui:GetDescendants() do
				if d:GetAttribute(HudCorner.Attribute) == true then
					runtime += 1
				end
			end
			t.expect(runtime).toBeGreaterThan(4) -- 5 rows + the arrow's hit button + the X's glyph / circle
			local players = screen:FindFirstChild("Players") :: any
			local slot3Bar = players.Slot3.Bar.Visible -- every bar shows while bound (the template hides its sample row's)
			t.expect(slot3Bar).toBe(true)
			corner:Destroy()
			corner:Destroy() -- twice is fine
			local left = 0
			for _, d in gui:GetDescendants() do
				if d:GetAttribute(HudCorner.Attribute) == true then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			-- the template's own look is back
			t.expect(players.Slot1.PlayerName.Visible).toBe(true)
			local original = template()
			if original ~= nil then
				local sample = (original:FindFirstChild("Screen") :: any).Players.Slot3.Bar.Visible
				t.expect(players.Slot3.Bar.Visible).toBe(sample)
			end
			gui:Destroy()
		end)

		t.it("the pure helpers: thresholds, texts, widths", function()
			t.expect(HudCorner.fpsLevel(50)).toBe("Good")
			t.expect(HudCorner.fpsLevel(49.9)).toBe("Warn")
			t.expect(HudCorner.fpsLevel(30)).toBe("Warn")
			t.expect(HudCorner.fpsLevel(29.9)).toBe("Bad")
			t.expect(HudCorner.pingLevel(149)).toBe("Good")
			t.expect(HudCorner.pingLevel(150)).toBe("Warn")
			t.expect(HudCorner.pingLevel(249)).toBe("Warn")
			t.expect(HudCorner.pingLevel(250)).toBe("Bad")
			t.expect(HudCorner.pingText(62.4)).toBe("62ms")
			t.expect(HudCorner.pingText(nil)).toBe("--ms")
			t.expect(HudCorner.fpsText(59.6)).toBe("60 FPS")
			t.expect(HudCorner.versionText(0)).toBe("Version 0")
			t.expect(HudCorner.versionText(1234)).toBe("Version 1234")
			t.expect(HudCorner.versionText("0.41")).toBe("Version 0.41")
			t.expect(HudCorner.regionText("us")).toBe("United States")
			t.expect(HudCorner.regionText(" Los Angeles ")).toBe("Los Angeles")
			-- Roblox's own metrics (measured): "62ms" 234 and "Playtime Rewards" 709.5 at TextSize 100 (kerning, left out
			-- here, is under 2 %)
			t.expect(HudCorner.textWidth("62ms", 100)).toBeCloseTo(234, 0.01)
			t.expect(HudCorner.textWidth("Playtime Rewards", 100, "Fredoka")).toBeCloseTo(709.5, 709.5 * 0.02)
			t.expect(HudCorner.textWidth("162ms", 21)).toBeGreaterThan(HudCorner.textWidth("62ms", 21))
		end)
	end)

	t.describe("players list (M12, D7, D8)", function()
		t.it("shows most wins first, top 4 + you (your row replaces the 5th, always there)", function()
			local shown = HudCorner.shown(rosterOf(ROSTER))
			local names = {}
			for _, e in shown do
				table.insert(names, e.Name)
			end
			t.expect(names).toEqual({ "InkDasher", "SquidKid_7", "TurfLord", "SplatQueen", "LiamBorn" })
			-- you inside the top 5: the plain top 5
			local inside = HudCorner.shown(rosterOf({ { "A", 3 }, { "B", 9, true }, { "C", 1 }, { "D", 5 }, { "E", 7 }, { "F", 2 } }))
			local names2 = {}
			for _, e in inside do
				table.insert(names2, e.Name)
			end
			t.expect(names2).toEqual({ "B", "E", "D", "A", "F" })
			-- ties keep who came first; fewer than 5 shows them all
			local few = HudCorner.shown(rosterOf({ { "A", 2 }, { "B", 2, true }, { "C", 4 } }))
			t.expect(few[1].Name).toBe("C")
			t.expect(few[2].Name).toBe("A")
			t.expect(#few).toBe(3)
			local gui, corner = make()
			run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Players.Order).toEqual({ "InkDasher", "SquidKid_7", "TurfLord", "SplatQueen", "LiamBorn" })
			t.expect(i.Players.YouSlot).toBe(4)
			local max = math.max(Players.MaxPlayers, 7)
			t.expect(i.Players.Title).toBe(if Players.MaxPlayers > 0 then string.format("PLAYERS [7 / %d]", max) else "PLAYERS [7]")
			done(gui, corner)
		end)

		t.it("a wins change stamps in lime and your white bar glides with your row", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			local list = rosterOf(ROSTER)
			list[7].Wins = 15 -- LiamBorn now leads
			corner:SetRoster(list)
			local t1 = run(corner, t0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Players.Order[1]).toBe("LiamBorn")
			t.expect(i.Players.YouSlot).toBeGreaterThan(0)
			t.expect(i.Players.YouSlot).toBeLessThan(4)
			local screen = gui:FindFirstChild("Screen") :: Instance
			local row = screen:FindFirstChild("Players"):FindFirstChild("Row_7") :: any
			t.expect(row.Wins.Text).toBe("15")
			run(corner, t1, 0.5)
			i = corner:Inspect()
			t.expect(i.Players.YouSlot).toBe(0)
			t.expect(rowByName(i, "LiamBorn").At).toBe(0)
			t.expect(rowByName(i, "InkDasher").At).toBe(1)
			t.expect(row.Wins.TextColor3:ToHex()).toBe(Color3.fromRGB(20, 20, 24):ToHex()) -- your row: dark text
			done(gui, corner)
		end)

		t.it("a join slides in, a leave slides out, the rest close up and the count follows", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			local list = rosterOf(ROSTER)
			table.insert(list, { Key = "8", Name = "PixelPrawn", Wins = 11, You = false })
			corner:SetRoster(list)
			local t1 = run(corner, t0, 0.05)
			local i = corner:Inspect()
			t.expect(i.Players.Order).toEqual({ "InkDasher", "SquidKid_7", "PixelPrawn", "TurfLord", "LiamBorn" })
			t.expect(i.Players.Count).toBe(8)
			local leaving = false
			for _, r in i.Players.Rows do
				if r.Name == "SplatQueen" then
					leaving = r.Leaving
				end
			end
			t.expect(leaving).toBe(true) -- pushed out of the top 4 + you
			local t2 = run(corner, t1, 0.4)
			i = corner:Inspect()
			for _, r in i.Players.Rows do
				t.expect(r.Name == "SplatQueen").toBe(false) -- gone after its 0.28 s slide
			end
			-- SquidKid_7 leaves: everyone below moves up one slot
			table.remove(list, 2)
			corner:SetRoster(list)
			local t3 = run(corner, t2, 0.15)
			i = corner:Inspect()
			t.expect(i.Players.Count).toBe(7)
			local prawn = rowByName(i, "PixelPrawn")
			t.expect(prawn.Slot).toBe(1)
			t.expect(prawn.At).toBeGreaterThan(1) -- mid-glide (0.38 s)
			t.expect(prawn.At).toBeLessThan(2)
			run(corner, t3, 0.5)
			i = corner:Inspect()
			t.expect(i.Players.Order).toEqual({ "InkDasher", "PixelPrawn", "TurfLord", "SplatQueen", "LiamBorn" })
			done(gui, corner)
		end)

		t.it("the ▶ arrow slides the list off the right edge and back; the choice lasts the session; phones start tucked", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Players.OutTarget).toBe(0)
			local rot0 = i.Players.ArrowRotation
			t.expect(corner:_toggle()).toBe("Arrow:out")
			local t1 = run(corner, t0, 0.5)
			i = corner:Inspect()
			t.expect(i.Players.Out).toBe(1)
			t.expect(i.Players.ArrowRotation - rot0).toBeCloseTo(180, 0.01) -- ▶ became ◀
			t.expect(HudCorner.Session.ListOut).toBe(true)
			-- a new corner this session starts tucked away
			local gui2, corner2 = make()
			run(corner2, 0, 0.1)
			t.expect(corner2:Inspect().Players.OutTarget).toBe(1)
			done(gui2, corner2)
			-- the pad's View button brings it back (through its bound action, the lobby screen showing)
			gui.Enabled = true -- a detached copy: nothing draws
			local t2 = run(corner, t1, 0.05)
			t.expect(corner:_viewAction()).toBe("Sink")
			run(corner, t2, 0.5)
			t.expect(corner:Inspect().Players.Out).toBe(0)
			done(gui, corner)
			-- no choice yet: a phone starts tucked, a PC doesn't
			HudCorner.Session.ListOut = nil
			local gui3, corner3 = make("Phone", 844, 390)
			run(corner3, 0, 0.1)
			t.expect(corner3:Inspect().Players.OutTarget).toBe(1)
			done(gui3, corner3)
		end)
		t.it("the pad's View button slides the list only while the lobby screen shows; anywhere else it passes on", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			t.expect(corner:Inspect().TopBar.ViewBound).toBe(false) -- bound live only (Players = false here)
			t.expect(corner:_viewAction()).toBe("Pass") -- the copy's gui is off
			t.expect(corner:Inspect().Players.OutTarget).toBe(0)
			gui.Enabled = true
			t0 = run(corner, t0, 0.05)
			t.expect(corner:_viewAction()).toBe("Sink")
			t.expect(corner:Inspect().Players.OutTarget).toBe(1)
			t.expect(HudCorner.Session.ListOut).toBe(true)
			corner:SetFocus(true, t0) -- the Equip frame over the lobby
			t0 = run(corner, t0, 0.05)
			t.expect(corner:_viewAction()).toBe("Pass")
			corner:SetFocus(false, t0)
			t0 = run(corner, t0, 0.3)
			t.expect(corner:_viewAction()).toBe("Sink")
			t.expect(corner:Inspect().Players.OutTarget).toBe(0)
			task.wait(0.3) -- no steps: the screen is hidden (HudPolished's loop stopped)
			t.expect(corner:_viewAction()).toBe("Pass")
			t0 = run(corner, t0, 0.05)
			corner:PlayExit(t0) -- a deploy
			t.expect(corner:_viewAction()).toBe("Pass")
			t.expect(corner:Inspect().Players.OutTarget).toBe(0)
			done(gui, corner)
		end)
	end)

	t.describe("status line (M13, D9–D12)", function()
		t.it("shows region · ping · FPS · version with the threshold colours at the frame's transparency", function()
			local gui, corner = make()
			corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
			local t0 = run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Status.Items.Region.Text).toBe("Los Angeles")
			t.expect(i.Status.Items.Ping.Text).toBe("62ms")
			t.expect(i.Status.Items.Fps.Text).toBe("60 FPS")
			t.expect(i.Status.Items.Version.Text).toBe("Version 41")
			t.expect(i.Status.Items.Fps.Color:ToHex()).toBe(GREEN:ToHex())
			t.expect(i.Status.Items.Ping.Color:ToHex()).toBe(GREY:ToHex())
			local status = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("Status") :: any
			t.expect(status.Fps.TextTransparency).toBeCloseTo(0.25, 0.003) -- FPS 75 %
			t.expect(status.Ping.TextTransparency).toBeCloseTo(0.45, 0.003) -- the rest 55 %
			t.expect(status.Region.TextTransparency).toBeCloseTo(0.45, 0.003)
			corner:SetStats({ PingMs = 188, Fps = 41 })
			local t1 = run(corner, t0, 0.05)
			i = corner:Inspect()
			t.expect(i.Status.Items.Fps.Color:ToHex()).toBe(YELLOW:ToHex())
			t.expect(i.Status.Items.Ping.Color:ToHex()).toBe(YELLOW:ToHex())
			t.expect(status.Ping.TextTransparency).toBeCloseTo(0.45, 0.003) -- same transparency (D11)
			corner:SetStats({ PingMs = 271, Fps = 24, Region = "US" })
			run(corner, t1, 0.05)
			i = corner:Inspect()
			t.expect(i.Status.Items.Fps.Color:ToHex()).toBe(RED:ToHex())
			t.expect(i.Status.Items.Ping.Color:ToHex()).toBe(RED:ToHex())
			t.expect(i.Status.Items.Region.Text).toBe("United States")
			done(gui, corner)
		end)

		t.it("is a right-aligned row with even gaps: a 3-digit ping never overlaps", function()
			local gui, corner = make()
			corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
			local t0 = run(corner, 0, 0.1)
			local function check(): { [string]: any }
				local i = corner:Inspect()
				local at: { [string]: any } = {}
				for _, p in i.Status.Placed do
					at[p.Name] = p
				end
				t.expect(at.Version.Right).toBeCloseTo(i.Status.Right, 0.001)
				t.expect(at.Version.Left - at.Fps.Right).toBeCloseTo(14, 0.001)
				t.expect(at.Fps.Left - at.Ping.Right).toBeCloseTo(10, 0.001)
				t.expect(at.Ping.Left - at.Pin.Right).toBeCloseTo(22, 0.001)
				t.expect(at.Pin.Left - at.Region.Right).toBeCloseTo(11, 0.001)
				return at
			end
			local before = check()
			corner:SetStats({ PingMs = 999 })
			run(corner, t0, 0.05)
			local after = check()
			t.expect(after.Ping.Right - after.Ping.Left).toBeGreaterThan(before.Ping.Right - before.Ping.Left)
			t.expect(after.Region.Right).toBeLessThan(before.Region.Right) -- the row grew to the left
			t.expect(after.Fps.Right).toBeCloseTo(before.Fps.Right, 0.001) -- the right end stays
			done(gui, corner)
		end)

		t.it("phones show ping + FPS only; StatusStyle Solid gives solid colours and a shadow", function()
			local gui, corner = make("Phone", 844, 390)
			corner:SetStats({ PingMs = 62, Fps = 60 })
			run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Compact).toBe(true)
			t.expect(i.Status.Items.Region.Visible).toBe(false)
			t.expect(i.Status.Items.Version.Visible).toBe(false)
			t.expect(i.Status.Items.Ping.Visible).toBe(true)
			t.expect(i.Status.Items.Fps.Visible).toBe(true)
			t.expect(#i.Status.Placed).toBe(2)
			done(gui, corner)
			local gui2, corner2 = make("PC", 1920, 1080, function(g: ScreenGui)
				g:SetAttribute("StatusStyle", "Solid")
			end)
			run(corner2, 0, 0.1)
			local status = (gui2:FindFirstChild("Screen") :: Instance):FindFirstChild("Status") :: any
			t.expect(corner2:Inspect().Status.Style).toBe("Solid")
			t.expect(status.Fps.TextTransparency).toBeCloseTo(0, 0.003)
			t.expect(status:FindFirstChild("FpsShadow") ~= nil).toBe(true)
			corner2:Destroy()
			t.expect(status:FindFirstChild("FpsShadow")).toBeNil()
			gui2:Destroy()
		end)
	end)

	t.describe("top bar (T1–T5, D20–D24)", function()
		t.it("rests as the gear alone in a 34 px dark circle; hover says See more and the list drops 24 px", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.TopBar.Open).toBe(false)
			t.expect(i.TopBar.Buttons.Settings.Shown).toBe(true)
			t.expect(i.TopBar.Buttons.Settings.X).toBe(1824)
			for _, key in KEYS do
				if key ~= "Settings" then
					t.expect(i.TopBar.Buttons[key].Shown).toBe(false)
				end
			end
			t.expect(i.TopBar.PillLeft).toBeCloseTo(1807, 0.001)
			t.expect(i.TopBar.PillRight).toBeCloseTo(1841, 0.001)
			t.expect(i.TopBar.Tip.Alpha).toBe(0)
			corner:_hover("Settings")
			run(corner, t0, 0.2)
			i = corner:Inspect()
			t.expect(i.TopBar.Tip.Key).toBe("Settings")
			t.expect(i.TopBar.Tip.Text).toBe("See more")
			t.expect(i.TopBar.Tip.Alpha).toBeCloseTo(1, 0.001)
			t.expect(i.TopBar.Buttons.Settings.Hover).toBeCloseTo(1, 0.001)
			t.expect(i.Players.DropTarget).toBeCloseTo(24, 0.001)
			t.expect(i.Players.Drop).toBeCloseTo(24, 0.001)
			done(gui, corner)
		end)

		t.it("opens on the gear: the pill grows left, the gear slides to Settings, the X and the rest pop in", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			corner:_hover("Settings")
			t0 = run(corner, t0, 0.1)
			t.expect(corner:_press("Settings")).toBe("open")
			local t1 = run(corner, t0, 0.08)
			local i = corner:Inspect()
			t.expect(i.TopBar.Open).toBe(true)
			t.expect(i.TopBar.Progress).toBeGreaterThan(0)
			t.expect(i.TopBar.Progress).toBeLessThan(1)
			t.expect(i.TopBar.Tip.Key).toBeNil() -- the pointer is over the X now: the gear's name goes
			local t2 = run(corner, t1, 0.3)
			i = corner:Inspect()
			t.expect(i.TopBar.Progress).toBe(1)
			t.expect(i.TopBar.PillLeft).toBeCloseTo(1647, 0.001)
			t.expect(i.TopBar.Buttons.Settings.X).toBeCloseTo(1792, 0.001)
			t.expect(i.TopBar.Buttons.Close.X).toBe(1824)
			for slot, key in KEYS do
				t.expect(i.TopBar.Buttons[key].Shown).toBe(true)
				t.expect(i.TopBar.Buttons[key].X).toBeCloseTo(1824 - 32 * (slot - 1), 0.001)
				t.expect(i.TopBar.Buttons[key].Scale).toBeCloseTo(1, 0.001)
			end
			-- names: See less on the X, each button's own name; the pill glides between buttons
			corner:_hover("Close")
			local t3 = run(corner, t2, 0.2)
			t.expect(corner:Inspect().TopBar.Tip.Text).toBe("See less")
			corner:_hover("DailyRewards")
			run(corner, t3, 0.04)
			i = corner:Inspect()
			t.expect(i.TopBar.Tip.Text).toBe("Daily Rewards")
			t.expect(i.TopBar.Tip.X).toBeLessThan(1824)
			t.expect(i.TopBar.Tip.X).toBeGreaterThan(1728) -- mid-glide (0.10 s)
			local t4 = run(corner, t3 + 0.04, 0.2)
			t.expect(corner:Inspect().TopBar.Tip.X).toBeCloseTo(1728, 0.01)
			-- off the bar: the name fades, the list comes back after 0.08 s
			corner:_hover(nil)
			local t5 = run(corner, t4, 0.06)
			i = corner:Inspect()
			t.expect(i.TopBar.Tip.Key).toBeNil()
			t.expect(i.Players.Drop).toBeCloseTo(24, 0.001)
			run(corner, t5, 0.3)
			i = corner:Inspect()
			t.expect(i.TopBar.Tip.Alpha).toBe(0)
			t.expect(i.Players.Drop).toBeCloseTo(0, 0.001)
			t.expect(i.TopBar.Open).toBe(true) -- leaving the bar never closes it
			done(gui, corner)
		end)

		-- (2026-11-11, Update List D1) a lobby without the "UpdateList" route (no Has here): News says Soon! as the rest
		t.it("Settings opens Settings; the four without a route say Soon! in their pill and shake; X closes", function()
			local gui, corner, calls = make()
			local t0 = run(corner, 0, 0.1)
			corner:_press("Settings")
			t0 = run(corner, t0, 0.3)
			for _, key in { "News", "DailyRewards", "Codes", "PlaytimeRewards" } do
				corner:_hover(key)
				local ta = run(corner, t0, 0.1)
				t.expect(corner:_press(key)).toBe("soon")
				local tb = run(corner, ta, 0.1)
				local i = corner:Inspect()
				t.expect(i.TopBar.Tip.Text).toBe("Soon!")
				t.expect(math.abs(i.TopBar.Buttons[key].Rotation)).toBeGreaterThan(1) -- the shake (+-10 degrees, 0.45 s)
				t0 = run(corner, tb, 1.4)
				i = corner:Inspect()
				t.expect(i.TopBar.Tip.Text).toBe(HudCorner.Labels[key]) -- back to its name after 1.35 s
				t.expect(i.TopBar.Buttons[key].Rotation).toBe(0)
			end
			t.expect(#calls.Soon).toBe(0) -- the pill says it: no bubble / notice
			corner:_hover("Settings")
			t0 = run(corner, t0, 0.1)
			t.expect(corner:_press("Settings")).toBe("settings")
			t.expect(calls.Settings).toBe(1)
			t.expect(corner:Inspect().TopBar.Open).toBe(true)
			t.expect(corner:_press("Close")).toBe("close")
			local t1 = run(corner, t0, 0.05)
			t.expect(corner:Inspect().TopBar.Progress).toBeGreaterThan(0) -- shrinking (0.14 s after 0.04 s)
			run(corner, t1, 0.3)
			local i = corner:Inspect()
			t.expect(i.TopBar.Open).toBe(false)
			t.expect(i.TopBar.Progress).toBe(0)
			t.expect(i.TopBar.PillLeft).toBeCloseTo(1807, 0.001)
			t.expect(i.TopBar.Buttons.Close.Shown).toBe(false)
			t.expect(corner:_press("Close")).toBeNil() -- hidden buttons can't be pressed
			t.expect(corner:_press("News")).toBeNil()
			done(gui, corner)
		end)

		t.it("stays open through menus, the opening and a deploy; only X / pad B close it", function()
			local gui, corner = make()
			local t0 = run(corner, 0, 0.1)
			corner:_press("Settings")
			t0 = run(corner, t0, 0.3)
			corner:QuickPop(t0)
			corner:SetFocus(true, t0)
			t0 = run(corner, t0, 0.4)
			corner:SetFocus(false, t0)
			corner:PlayExit(t0)
			t0 = run(corner, t0, 0.6)
			corner:PlayIntro(t0)
			t0 = run(corner, t0, 1.5)
			t.expect(corner:Inspect().TopBar.Open).toBe(true)
			-- pad B with the selection elsewhere (a menu over the lobby) passes on to that screen's Back
			t.expect(corner:_backAction()).toBe("Pass")
			t.expect(corner:Inspect().TopBar.Open).toBe(true)
			t.expect(corner:_key("ButtonB")).toBe("Back:close")
			run(corner, t0, 0.3)
			t.expect(corner:Inspect().TopBar.Open).toBe(false)
			done(gui, corner)
		end)

		t.it("touch has no hover: a tap on a button shows its pill 1.4 s (Soon! for the four without a route)", function()
			local gui, corner = make("Phone", 844, 390)
			local t0 = run(corner, 0, 0.1)
			corner:_hover("Settings")
			t0 = run(corner, t0, 0.2)
			t.expect(corner:Inspect().TopBar.Tip.Key).toBeNil()
			t.expect(corner:_press("Settings")).toBe("open")
			t0 = run(corner, t0, 0.3)
			t.expect(corner:_press("News")).toBe("soon")
			local t1 = run(corner, t0, 0.1)
			local i = corner:Inspect()
			t.expect(i.TopBar.Tip.Key).toBe("News")
			t.expect(i.TopBar.Tip.Text).toBe("Soon!")
			t.expect(i.Players.DropTarget).toBeCloseTo(i.Players.Need, 0.001)
			run(corner, t1, 1.4)
			i = corner:Inspect()
			t.expect(i.TopBar.Tip.Key).toBeNil()
			done(gui, corner)
		end)

		-- (2026-11-11, Update List build D1 / D2 / D23; reference/update_list/build/ul-lobby/CHANGES.md) News reads "Update
		-- List" and opens the lobby's "UpdateList" route when the lobby has it (LobbyController's Has: the screen bound, the
		-- controller on, an update in the log); without it the shake and "Soon!" stay
		t.it("(2026-11-11) News is the Update List: its pill names it and a press opens the route (D1)", function()
			local asked: { string } = {}
			local opened: { string } = {}
			local gui, corner = make(nil, nil, nil, nil, {
				Has = function(screen: string): boolean
					table.insert(asked, screen)
					return screen == "UpdateList"
				end,
				Open = function(screen: string): boolean
					table.insert(opened, screen)
					return true
				end,
			})
			t.expect(HudCorner.Labels.News).toBe("Update List")
			t.expect(HudCorner.NewsRoute).toBe("UpdateList")
			local t0 = run(corner, 0, 0.1)
			corner:_press("Settings")
			t0 = run(corner, t0, 0.3)
			corner:_hover("News")
			t0 = run(corner, t0, 0.2)
			t.expect(corner:Inspect().TopBar.Tip.Text).toBe("Update List")
			t.expect(corner:_press("News")).toBe("route")
			t.expect(asked).toEqual({ "UpdateList" })
			t.expect(opened).toEqual({ "UpdateList" })
			t0 = run(corner, t0, 0.2)
			local i = corner:Inspect()
			t.expect(i.TopBar.Tip.Text).toBe("Update List") -- no "Soon!"
			t.expect(i.TopBar.Buttons.News.Rotation).toBe(0) -- no shake
			t.expect(i.TopBar.Open).toBe(true) -- the bar stays open (only X / pad B close it)
			-- the other three still say Soon! and open nothing
			corner:_hover("Codes")
			t0 = run(corner, t0, 0.1)
			t.expect(corner:_press("Codes")).toBe("soon")
			t.expect(opened).toEqual({ "UpdateList" })
			-- a touch tap opens it too (no pill: the screen comes up)
			done(gui, corner)
			local gui2, corner2 = make("Phone", 844, 390, nil, {
				Has = function(): boolean
					return true
				end,
				Open = function(screen: string): boolean
					table.insert(opened, screen)
					return true
				end,
			})
			local t1 = run(corner2, 0, 0.1)
			t.expect(corner2:_press("Settings")).toBe("open")
			t1 = run(corner2, t1, 0.3)
			t.expect(corner2:_press("News")).toBe("route")
			t.expect(opened).toEqual({ "UpdateList", "UpdateList" })
			run(corner2, t1, 0.1)
			t.expect(corner2:Inspect().TopBar.Buttons.News.Rotation).toBe(0)
			done(gui2, corner2)
		end)

		t.it("(2026-11-11) News keeps Soon! without the route: no Has, Has says no (D23), Open false, errors", function()
			local opens = 0
			local cases: { { [string]: any } } = {
				{}, -- an older lobby (no Has): the route can't be confirmed
				{ -- no screen, the controller missing or Enabled = false, an empty log (D23)
					Has = function(): boolean
						return false
					end,
					Open = function(): boolean
						opens += 1
						return true
					end,
				},
				{
					Has = function(): any
						error("no lobby")
					end,
				},
				{ -- the controller wasn't ready (its Open answered false)
					Has = function(): boolean
						return true
					end,
					Open = function(): boolean
						opens += 1
						return false
					end,
				},
				{
					Has = function(): boolean
						return true
					end,
					Open = function(): any
						error("broken controller")
					end,
				},
			}
			for n, extra in cases do
				local gui, corner = make(nil, nil, nil, nil, extra)
				local t0 = run(corner, 0, 0.1)
				corner:_press("Settings")
				t0 = run(corner, t0, 0.3)
				corner:_hover("News")
				t0 = run(corner, t0, 0.1)
				t.expect("case " .. n .. ": " .. tostring(corner:_press("News"))).toBe("case " .. n .. ": soon")
				run(corner, t0, 0.1)
				local i = corner:Inspect()
				t.expect(i.TopBar.Tip.Text).toBe("Soon!")
				t.expect(math.abs(i.TopBar.Buttons.News.Rotation)).toBeGreaterThan(1) -- the shake
				done(gui, corner)
			end
			t.expect(opens).toBe(1) -- Has said no: never opened; Open answered false once
		end)
	end)

	t.describe("layout links and devices (CONTRACT §3.1)", function()
		local LAYOUTS = {
			{ "PC", 1920, 1080, 24 },
			{ "PC", 2560, 1080, 24 }, -- 21:9
			{ "Phone", 844, 390, 44.2 },
			{ "Phone", 667, 375, 44.2 },
			{ "Tablet", 1024, 768, 46.22 },
			{ "TV", 1920, 1080, 24 },
		}
		for _, l in LAYOUTS do
			local device, w, h, need = l[1], l[2], l[3], l[4]
			t.it(string.format("%s %d x %d: the status row follows the pill, the list clears the name pill", device, w, h), function()
				local gui, corner = make(device, w, h)
				corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
				local t0 = run(corner, 0, 0.1)
				local i = corner:Inspect()
				local u, kSt, kTb = i.Unit, i.K.Status, i.K.TopBar
				t.expect(u).toBeCloseTo(h / 1080, 1e-6)
				-- link 1: 14 status px left of the pill's left edge, on the bar's centre line, at rest ...
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * kSt, 0.01)
				t.expect(i.Status.CentreYPx).toBeCloseTo(i.TopBar.CentreYPx, 0.01)
				local restRight = i.Status.RightPx
				-- ... while the bar opens (it slides with the pill) and once open
				corner:_press("Settings")
				local t1 = run(corner, t0, 0.08)
				i = corner:Inspect()
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * kSt, 0.01)
				t.expect(i.Status.RightPx).toBeLessThan(restRight)
				local t2 = run(corner, t1, 0.3)
				i = corner:Inspect()
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * kSt, 0.01)
				-- link 2: while a name shows the list's top sits 8 top bar px under the pill's bottom
				if i.Touch then
					corner:_press("Codes")
				else
					corner:_hover("Codes")
				end
				run(corner, t2, 0.3)
				i = corner:Inspect()
				t.expect(i.Players.Need).toBeCloseTo(need, 0.01)
				t.expect(i.Players.Drop).toBeCloseTo(need, 0.001)
				t.expect(i.Players.TopPx).toBeCloseTo(i.TopBar.Tip.BottomPx + 8 * u * kTb, 0.01)
				done(gui, corner)
			end)
		end

		t.it("touch targets are 44 pt or more (phone 844 x 390 and 667 x 375, tablet 1024 x 768)", function()
			for _, l in { { "Phone", 844, 390 }, { "Phone", 667, 375 }, { "Tablet", 1024, 768 } } do
				local gui, corner = make(l[1], l[2], l[3])
				local t0 = run(corner, 0, 0.1)
				corner:_press("Settings")
				run(corner, t0, 0.3)
				local i = corner:Inspect()
				for slot, key in KEYS do
					local b = i.TopBar.Buttons[key]
					t.expect(b.HitPx.X).toBeGreaterThanOrEqual(44 - 1e-6)
					t.expect(b.HitPx.Y).toBeGreaterThanOrEqual(44 - 1e-6)
					if slot > 1 then
						local right = i.TopBar.Buttons[KEYS[slot - 1]]
						t.expect(right.CentrePx.X - b.CentrePx.X).toBeGreaterThanOrEqual(44 - 0.01) -- never overlapping
					end
				end
				t.expect(i.Players.ArrowHitPx).toBeGreaterThanOrEqual(44 - 1e-6)
				done(gui, corner)
			end
			-- PC: the 32 px slots tile the bar (moving between buttons never leaves it)
			local gui, corner = make()
			run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.TopBar.Buttons.Settings.HitPx.X).toBeCloseTo(32, 1e-6)
			t.expect(i.TopBar.Buttons.Settings.HitPx.Y).toBeCloseTo(34, 1e-6)
			t.expect(i.Players.ArrowHitPx).toBeNil()
			done(gui, corner)
		end)

		t.it("size switches (2026-11-03): PlayersSize / TopBarSize grow the corner (the status line follows the top bar); links hold; devices keep a bigger own factor; a change re-lays", function()
			local function sized(g: ScreenGui)
				g:SetAttribute("PlayersSize", 1.3)
				g:SetAttribute("TopBarSize", 1.25)
			end
			local gui, corner = make("PC", 1920, 1080, sized)
			corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
			local t0 = run(corner, 0, 0.1)
			local i = corner:Inspect()
			t.expect(i.Sizes.Players).toBeCloseTo(1.3, 1e-6)
			t.expect(i.K.Players).toBeCloseTo(1.3, 1e-6)
			t.expect(i.K.TopBar).toBeCloseTo(1.25, 1e-6)
			t.expect(i.K.Status).toBeCloseTo(1.25, 1e-6)
			-- the status row stays 14 px left of the pill on its centre line; the list still clears a name pill
			t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * i.Unit * i.K.Status, 0.01)
			t.expect(i.Status.CentreYPx).toBeCloseTo(i.TopBar.CentreYPx, 0.01)
			corner:_hover("Settings")
			run(corner, t0, 0.3)
			i = corner:Inspect()
			t.expect(i.Players.TopPx).toBeGreaterThanOrEqual(i.TopBar.Tip.BottomPx + 8 * i.Unit * i.K.TopBar - 0.01)
			-- a change re-lays with the latest layout
			gui:SetAttribute("PlayersSize", 1)
			task.wait()
			t.expect(corner:Inspect().K.Players).toBeCloseTo(1, 1e-6)
			-- StatusSize keeps the status line apart from a bigger top bar: still on the pill's centre line, 14 px off it
			gui:SetAttribute("PlayersSize", 1.3)
			gui:SetAttribute("TopBarSize", 1.4)
			gui:SetAttribute("StatusSize", 1.25)
			task.wait()
			local t2 = run(corner, t0 + 0.3, 0.3)
			corner:_hover("Settings") -- the gear's "See more" pill (the bar is closed)
			run(corner, t2, 0.3)
			i = corner:Inspect()
			t.expect(i.K.TopBar).toBeCloseTo(1.4, 1e-6)
			t.expect(i.K.Status).toBeCloseTo(1.25, 1e-6)
			t.expect(i.Status.CentreYPx).toBeCloseTo(i.TopBar.CentreYPx, 0.01)
			t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * i.Unit * i.K.Status, 0.01)
			t.expect(i.Players.TopPx).toBeGreaterThanOrEqual(i.TopBar.Tip.BottomPx + 8 * i.Unit * i.K.TopBar - 0.01)
			done(gui, corner)
			-- tablet: the top bar takes the bigger 1.25 (its own is 1.22); a phone keeps 1.5 / 2 / 2.4
			local gui2, corner2 = make("Tablet", 1024, 768, sized)
			run(corner2, 0, 0.1)
			i = corner2:Inspect()
			t.expect(i.K.TopBar).toBeCloseTo(1.25, 1e-6)
			t.expect(i.K.Players).toBeCloseTo(1.3, 1e-6)
			corner2:Layout(info("Phone", 844, 390))
			i = corner2:Inspect()
			t.expect(i.K.Status).toBeCloseTo(1.5, 1e-6)
			t.expect(i.K.Players).toBeCloseTo(2, 1e-6)
			t.expect(i.K.TopBar).toBeCloseTo(2.4, 1e-6)
			done(gui2, corner2)
		end)

		t.it("PlayersTextSize (2026-11-03) grows the list's names, wins and title inside their rows, each still on its row's centre line", function()
			local function texts(size: number?): any
				local gui, corner = make("PC", 1920, 1080, function(g: ScreenGui)
					g:SetAttribute("PlayersTextSize", size)
				end)
				run(corner, 0, 0.2)
				local players = (gui :: any).Screen.Players
				local row: any = nil
				for _, child in players:GetChildren() do
					if string.sub(child.Name, 1, 4) == "Row_" then
						row = child
						break
					end
				end
				local name, wins, title = row.PlayerName, row.Wins, players.Header.Title
				local out = {
					Name = name.AbsoluteSize.Y,
					Wins = wins.AbsoluteSize.Y,
					Title = title.AbsoluteSize.Y,
					NameCy = name.AbsolutePosition.Y + name.AbsoluteSize.Y / 2,
					WinsCy = wins.AbsolutePosition.Y + wins.AbsoluteSize.Y / 2,
					TitleLeft = title.AbsolutePosition.X,
					Text = corner:Inspect().Text,
				}
				done(gui, corner)
				return out
			end
			local a, b = texts(nil), texts(1.2)
			t.expect(a.Text).toBeCloseTo(1, 1e-6)
			t.expect(b.Text).toBeCloseTo(1.2, 1e-6)
			t.expect(b.Name / a.Name).toBeCloseTo(1.2, 0.01)
			t.expect(b.Wins / a.Wins).toBeCloseTo(1.2, 0.01)
			t.expect(b.Title / a.Title).toBeCloseTo(1.2, 0.01)
			t.expect(b.NameCy).toBeCloseTo(a.NameCy, 0.05) -- still on the row's centre line
			t.expect(b.WinsCy).toBeCloseTo(a.WinsCy, 0.05)
			t.expect(b.TitleLeft).toBeCloseTo(a.TitleLeft, 0.05) -- the title keeps its left edge
		end)

		t.it("a bigger top bar pushes the list down at rest, 8 top bar px under its pill (2026-11-03); a name pill still drops it further", function()
			local gui, corner = make("PC", 1920, 1080, function(g: ScreenGui)
				g:SetAttribute("PlayersSize", 1.3)
				g:SetAttribute("TopBarSize", 1.6)
			end)
			local t0 = run(corner, 0, 0.1)
			local i = corner:Inspect()
			local pillBottom = i.TopBar.CentreYPx + 17 * i.Unit * i.K.TopBar
			t.expect(i.Players.Rest).toBeGreaterThan(0)
			t.expect(i.Players.TopPx).toBeCloseTo(pillBottom + 8 * i.Unit * i.K.TopBar, 0.01)
			corner:_hover("Settings")
			local t1 = run(corner, t0, 0.3)
			i = corner:Inspect()
			t.expect(i.Players.TopPx).toBeCloseTo(i.TopBar.Tip.BottomPx + 8 * i.Unit * i.K.TopBar, 0.01)
			corner:_hover(nil)
			run(corner, t1, 0.5)
			i = corner:Inspect()
			t.expect(i.Players.Drop).toBeCloseTo(i.Players.Rest, 0.001)
			done(gui, corner)
		end)

		t.it("TopBarAlign Leaderboard (2026-11-03): the bar's right end lines up with the leaderboard's right edge at any size; only x moves; links hold; the name pill stays on screen; a change re-lays", function()
			local function live(g: ScreenGui)
				g:SetAttribute("PlayersSize", 1.3)
				g:SetAttribute("TopBarSize", 1.75)
				g:SetAttribute("StatusSize", 1.25)
				g:SetAttribute("TopBarAlign", "Leaderboard")
			end
			local layouts = {
				{ "PC", 1920, 1080, 1 },
				{ "PC", 1366, 768, 1.2 },
				{ "TV", 1920, 1080, 1 },
				{ "Tablet", 1024, 768, 1 },
				{ "Phone", 844, 390, 1 },
			}
			for _, l in layouts do
				local device, w, h, ui = l[1], l[2], l[3], l[4]
				local gui, corner = make(device, w, h, live)
				local layout = info(device, w, h)
				layout.Factor *= ui
				layout.UiScale = ui
				corner:Layout(layout)
				corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
				local t0 = run(corner, 0, 0.1)
				local i = corner:Inspect()
				local u = i.Unit
				t.expect(i.Align).toBe("Leaderboard")
				t.expect(i.TopBar.PillRightPx).toBeCloseTo(i.Players.RightPx, 0.01)
				t.expect(i.TopBar.Buttons.Settings.CentrePx.X + 17 * u * i.K.TopBar).toBeCloseTo(i.Players.RightPx, 0.01)
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * i.K.Status, 0.01)
				t.expect(i.Status.CentreYPx).toBeCloseTo(i.TopBar.CentreYPx, 0.01)
				local centreY = i.TopBar.CentreYPx
				local alignedRight = i.TopBar.PillRightPx
				-- the gear's "See more" pill stays inside the screen (TV: its safe area)
				if not i.Touch then
					corner:_hover("Settings")
					t0 = run(corner, t0, 0.3)
					i = corner:Inspect()
					t.expect(i.TopBar.Tip.Alpha).toBeGreaterThan(0.9)
					local tipRight = i.TopBar.Buttons.Settings.CentrePx.X + i.TopBar.Tip.Width / 2 * u * i.K.TopBar
					t.expect(tipRight).toBeLessThanOrEqual(w * (1 - i.Safe) + 0.01)
					corner:_hover(nil)
				end
				-- open: the pill grows left from the same right end
				corner:_press("Settings")
				t0 = run(corner, t0, 0.5)
				i = corner:Inspect()
				t.expect(i.TopBar.Open).toBe(true)
				t.expect(i.TopBar.PillRightPx).toBeCloseTo(alignedRight, 0.01)
				t.expect(i.TopBar.Buttons.Close.CentrePx.X + 17 * u * i.K.TopBar).toBeCloseTo(alignedRight, 0.01)
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * i.K.Status, 0.01)
				-- "Figma" = the corner layout again, at once: same height, the right end 79 top bar px from the corner
				gui:SetAttribute("TopBarAlign", "Figma")
				task.wait()
				run(corner, t0, 0.1)
				i = corner:Inspect()
				t.expect(i.Align).toBe("Figma")
				t.expect(i.TopBar.CentreYPx).toBeCloseTo(centreY, 0.01)
				t.expect(i.TopBar.PillRightPx).toBeCloseTo(w * (1 - i.Safe) - 79 * u * i.K.TopBar, 0.01)
				t.expect(i.TopBar.PillRightPx).toBeLessThan(alignedRight) -- the bigger top bar sat further left
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * i.K.Status, 0.01)
				done(gui, corner)
			end
		end)

		t.it("the leaderboard bars are plain stretched pictures, drawn as Figma (2026-11-03: as 9-slices they drew low or creased their slanted ends)", function()
			local real = template()
			if real == nil then
				return
			end
			local players = (real :: any).Screen.Players
			local bars = { players.YouBar }
			for n = 1, 5 do
				table.insert(bars, players["Slot" .. n].Bar)
			end
			for _, bar in bars do
				t.expect(bar.ScaleType).toBe(Enum.ScaleType.Stretch)
			end
			-- the corner scales them evenly, so no SliceScale is kept
			local gui, corner = make("PC", 1920, 1080)
			run(corner, 0, 0.1)
			t.expect(corner:Inspect().Players.SliceBar).toBeNil()
			t.expect(corner:Inspect().Players.SliceYou).toBeNil()
			done(gui, corner)
		end)

		t.it("sizes each section per device about the top-right corner; TV stays inside the 90 % safe area", function()
			local expected = {
				PC = { 1, 1, 1, 32 },
				TV = { 1.12, 1.12, 1.12, 32 },
				Tablet = { 1, 1, 1.22, 51 },
				Phone = { 1.5, 2, 2.4, 51 },
			}
			local designH: { [string]: number } = {}
			for _, device in { "PC", "TV", "Tablet", "Phone" } do
				local k = expected[device]
				local h = if device == "Phone" then 390 elseif device == "Tablet" then 768 else 1080
				local w = if device == "Phone" then 844 elseif device == "Tablet" then 1024 else 1920
				local gui, corner = make(device, w, h)
				run(corner, 0, 0.1)
				local i = corner:Inspect()
				t.expect(i.K.Status).toBeCloseTo(k[1], 1e-6)
				t.expect(i.K.Players).toBeCloseTo(k[2], 1e-6)
				t.expect(i.K.TopBar).toBeCloseTo(k[3], 1e-6)
				t.expect(i.Step).toBeCloseTo(k[4], 0.01)
				-- every section keeps its design size, times the device's factor (px = design px x unit x factor)
				local screen = gui:FindFirstChild("Screen") :: Instance
				for _, name in { "Status", "Players", "TopBar" } do
					local section = screen:FindFirstChild(name) :: GuiObject
					local design = section.Size.Y.Scale * h / (i.Unit * i.K[name])
					if designH[name] == nil then
						designH[name] = design
					end
					t.expect(design).toBeCloseTo(designH[name], 0.01)
				end
				if device == "TV" then
					local right = i.TopBar.Buttons.Settings.CentrePx.X + 17 * i.Unit * i.K.TopBar
					t.expect(right).toBeLessThanOrEqual(w * 0.95 - 79 * i.Unit * i.K.TopBar + 0.01)
					t.expect(i.TopBar.CentreYPx - 17 * i.Unit * i.K.TopBar).toBeGreaterThanOrEqual(h * 0.05 - 0.01)
				end
				done(gui, corner)
			end
		end)

		t.it("FinalSettings' UI scale (0.8 / 1.2, in LayoutInfo.Factor): anchored top-right, links intact, never twice", function()
			-- the section heights at the plain size (design px) as the reference
			local gui0, corner0 = make()
			run(corner0, 0, 0.1)
			local plain = corner0:Inspect()
			local screen0 = gui0:FindFirstChild("Screen") :: Instance
			local designH: { [string]: number } = {}
			for _, name in { "Status", "Players", "TopBar" } do
				designH[name] = (screen0:FindFirstChild(name) :: GuiObject).Size.Y.Scale * 1080 / (plain.Unit * plain.K[name])
			end
			done(gui0, corner0)
			-- HudPolished folds the setting into Factor (TV 1.12 x UiScale); UiScaler's centre-pivot UIScale may sit on a
			-- section until HudPolished takes it off: it must change nothing (no double scaling)
			local cases = {
				{ "PC", 1920, 1080, 0.8, false },
				{ "PC", 1920, 1080, 1.2, true },
				{ "Phone", 844, 390, 1.2, true },
				{ "Tablet", 1024, 768, 0.8, true },
				{ "TV", 1920, 1080, 1.2, true },
			}
			for _, case in cases do
				local device, w, h, k, attached = case[1], case[2], case[3], case[4], case[5]
				local gui, corner = make(device, w, h, function(g: ScreenGui)
					if attached then
						for _, name in { "Status", "Players", "TopBar" } do
							local scale = Instance.new("UIScale")
							scale.Name = "SettingsUiScale"
							scale.Scale = k
							scale.Parent = (g:FindFirstChild("Screen") :: Instance):FindFirstChild(name)
						end
					end
				end)
				local layout = info(device, w, h)
				layout.Factor *= k
				layout.UiScale = k
				corner:Layout(layout)
				corner:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles", Version = 41 })
				local t0 = run(corner, 0, 0.1)
				local i = corner:Inspect()
				local u = i.Unit
				for _, name in { "Status", "Players", "TopBar" } do
					local deviceK = HudCorner.Devices[device][name] * (if device == "TV" then 1.12 else 1)
					t.expect(i.K[name]).toBeCloseTo(deviceK * k, 1e-6)
					t.expect(i.Applied[name]).toBeCloseTo(if attached then k else 1, 1e-6)
					-- what Roblox draws (the box times its UIScale) = design size x unit x the full factor
					local section = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild(name) :: GuiObject
					t.expect(section.Size.Y.Scale * h * i.Applied[name]).toBeCloseTo(designH[name] * u * i.K[name], 0.01)
				end
				-- anchored: the gear keeps its distance from the corner, scaled
				t.expect(w * (1 - i.Safe) - i.TopBar.Buttons.Settings.CentrePx.X).toBeCloseTo(96 * u * i.K.TopBar, 0.01)
				t.expect(i.Status.RightPx).toBeCloseTo(i.TopBar.PillLeftPx - 14 * u * i.K.Status, 0.01)
				t.expect(i.Status.CentreYPx).toBeCloseTo(i.TopBar.CentreYPx, 0.01)
				corner:_press("Settings")
				local t1 = run(corner, t0, 0.3)
				if i.Touch then
					corner:_press("Codes")
				else
					corner:_hover("Codes")
				end
				run(corner, t1, 0.3)
				i = corner:Inspect()
				t.expect(i.Players.TopPx).toBeCloseTo(i.TopBar.Tip.BottomPx + 8 * u * i.K.TopBar, 0.01)
				if i.Touch then
					t.expect(i.TopBar.Buttons.Codes.HitPx.X).toBeGreaterThanOrEqual(44 - 1e-6)
					t.expect(i.TopBar.Buttons.Codes.HitPx.Y).toBeGreaterThanOrEqual(44 - 1e-6)
				end
				done(gui, corner)
			end
		end)

		t.it("keeps the 9-slice bars' corners at their drawn size (SliceScale = drawn height / SliceHeight)", function()
			if template() == nil then
				return -- the fake tree's bars are plain
			end
			-- (2026-11-03) the live bars are Stretch now: a working copy made 9-slice again keeps this path tested
			local function sliced(g: ScreenGui)
				local players = (g :: any).Screen.Players
				for _, bar in { players.YouBar, players.Slot1.Bar, players.Slot2.Bar, players.Slot3.Bar, players.Slot4.Bar, players.Slot5.Bar } do
					bar.ScaleType = Enum.ScaleType.Slice
				end
			end
			for _, l in { { "PC", 1920, 1080 }, { "Phone", 844, 390 } } do
				local gui, corner = make(l[1], l[2], l[3], sliced)
				run(corner, 0, 0.1)
				local i = corner:Inspect()
				local u, k = i.Unit, i.K.Players
				t.expect(i.Players.SliceBar).toBeCloseTo(44 * u * k / 88, 0.005) -- the dark rows: 44 design px, SliceHeight 88
				t.expect(i.Players.SliceYou).toBeCloseTo(46 * u * k / 92, 0.005) -- your white bar: 46, SliceHeight 92
				done(gui, corner)
			end
		end)
	end)

	t.describe("motion (M1, M2, M14, M15)", function()
		t.it("the opening: the top bar lands at +0.50, the status fades in at +0.55 (0.4 s), the list at +0.60", function()
			local gui, corner = make()
			run(corner, 0, 0.1)
			corner:PlayIntro(10)
			local function at(time: number): any
				corner:Step(time, 1 / 60)
				return corner:Inspect()
			end
			local i = at(10.3)
			t.expect(i.TopBar.Alpha).toBe(0)
			t.expect(i.Status.Alpha).toBe(0)
			t.expect(i.Players.Alpha).toBe(0)
			i = at(10.75)
			t.expect(i.TopBar.Alpha).toBeCloseTo(1, 0.001)
			t.expect(i.Status.Alpha).toBeCloseTo(0.5, 0.01)
			t.expect(i.Players.Alpha).toBeCloseTo(0.5, 0.01)
			i = at(11.2)
			t.expect(i.TopBar.Alpha).toBeCloseTo(1, 0.001)
			t.expect(i.TopBar.Scale).toBeCloseTo(1, 0.001)
			t.expect(i.Status.Alpha).toBeCloseTo(1, 0.001)
			t.expect(i.Players.Alpha).toBeCloseTo(1, 0.001)
			-- (M2) back from a menu: the top right pops x0.15 -> 1 after 0.09 s
			corner:QuickPop(20)
			i = at(20.09)
			t.expect(i.TopBar.Scale).toBeCloseTo(0.15, 0.001)
			i = at(20.5)
			t.expect(i.TopBar.Scale).toBeCloseTo(1, 0.001)
			-- (M14) the Equip frame: the top right fades to 30 % and back
			corner:SetFocus(true, 30)
			i = at(30.4)
			t.expect(i.TopBar.Alpha).toBeCloseTo(0.3, 0.001)
			t.expect(i.Status.Alpha).toBeCloseTo(0.3, 0.001)
			t.expect(i.Players.Alpha).toBeCloseTo(0.3, 0.001)
			corner:SetFocus(false, 31)
			i = at(31.3)
			t.expect(i.TopBar.Alpha).toBeCloseTo(1, 0.001)
			-- (M15) deploy: the top right leaves
			corner:PlayExit(40)
			i = at(40.1)
			t.expect(i.TopBar.Alpha).toBeCloseTo(1, 0.001)
			i = at(40.5)
			t.expect(i.TopBar.Alpha).toBe(0)
			t.expect(i.Status.Alpha).toBe(0)
			t.expect(i.Players.Alpha).toBe(0)
			local screen = gui:FindFirstChild("Screen") :: Instance
			t.expect((screen:FindFirstChild("TopBar") :: GuiObject).Visible).toBe(false)
			done(gui, corner)
		end)

		t.it("the template (once lhp-import builds it) has every part the corner reads, anchored at 0.5, 0.5", function()
			local found = template()
			if found == nil then
				return -- the fake tree carries the contract until then
			end
			local screen = found:FindFirstChild("Screen") :: Instance
			t.expect(found:GetAttribute("Version")).toBe("LobbyHUDNewPolished")
			local paths = {
				"Status.Region",
				"Status.Ping",
				"Status.Fps",
				"Status.Version",
				"Status.Pin",
				"Players.Arrow",
				"Players.Header.Bar",
				"Players.Header.Title",
				"Players.Header.Trophy",
				"Players.YouBar",
				"TopBar.Pill",
				"TopBar.CloseBtn",
				"TopBar.Tip.Pointer",
				"TopBar.Tip.Pill",
				"TopBar.Tip.Label",
			}
			for i = 1, 5 do
				table.insert(paths, "Players.Slot" .. i .. ".Bar")
				table.insert(paths, "Players.Slot" .. i .. ".PlayerName")
				table.insert(paths, "Players.Slot" .. i .. ".Wins")
			end
			for _, key in { "Settings", "News", "DailyRewards", "Codes", "PlaytimeRewards" } do
				table.insert(paths, "TopBar." .. key .. "Btn.Hover")
				table.insert(paths, "TopBar." .. key .. "Btn.Icon")
			end
			for _, path in paths do
				local node: Instance? = screen
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				t.expect(if node ~= nil then path else "missing " .. path).toBe(path)
			end
			for _, name in { "Status", "Players", "TopBar" } do
				local section = screen:FindFirstChild(name) :: Instance
				for _, d in section:GetDescendants() do
					if d:IsA("GuiObject") then
						t.expect(if d.AnchorPoint == Vector2.new(0.5, 0.5) then "ok" else d:GetFullName()).toBe("ok")
					end
				end
			end
		end)
	end)
end
