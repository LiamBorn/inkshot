--!strict
--[[
	Hud/GameplayShowcase (2026-11-09; record reference/gameplay_showcase/build/CHANGES.md): the Figma GameplayShowcase pieces on the
	match HUD (template Version FinalV4). Detached, script-free copies only (the place is only read):
	  * the template: the cards' sunburst art, corner accent and sparkles, Screen.ServerStatus above the moved kill counter, the
	    Splat announcement lane, the pills' press splat, anchors 0.5;
	  * GameplayHUDNew.ServerStatus: levels, words, the right-to-left row, phones, the level pop, the Mode beat;
	  * GameplayHUDNew.Cards on it: tier tints, Common's extra rays, X1-X3;
	  * Final.Announce in the Splat look: the fit, the row's layout, the second row, the bursts / flash / shine, the slash still bound
	    without Look;
	  * GameplayHUDNew.Trythis: H7 hover, H8 press splat.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local Cards = require(MatchHudFolder.Screens.GameplayHUDNew.Cards) :: any
local Trythis = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
local ServerStatus = require(MatchHudFolder.Screens.GameplayHUDNew.ServerStatus) :: any
local Announce = require(MatchHudFolder.Screens.GameplayHUDNew.Final.Announce) :: any
local KeyHints = require(MatchHudFolder.KeyHints) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local InkSplat = require(Client.UI.InkSplat) :: any

local function find(root: Instance?, path: string): any
	local at: Instance? = root
	for _, name in string.split(path, ".") do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end
local function template(): ScreenGui?
	local ui = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "FinalV4" then
		return live
	end
	-- (2026-11-18) FinalV5 is live; FinalV4 is parked as its rollback (reference/gameplay_ui_build/CHANGES.md)
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV4") else nil
	return if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "FinalV4" then parked else nil
end
local function keyText(action: string, device: string): string
	local ok, text = pcall(KeyHints.text, action, device)
	return if ok and type(text) == "string" then text else ""
end
local function near(a: number, b: number, e: number?): boolean
	return math.abs(a - b) <= (e or 1e-3)
end

local open: { () -> () } = {}
local function copy(source: ScreenGui): (Folder, ScreenGui, Instance)
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	table.insert(open, function()
		host:Destroy()
	end)
	return host, gui, gui:FindFirstChild("Screen") :: Instance
end

-- Announce's store: the methods it reads
local function fakeStore(): any
	local store: any = {
		Combatants = {},
		Player = { CombatantId = 1 },
		Match = { MatchId = "M1", Phase = "Playing", ModeId = "TeamDeathmatch" },
	}
	function store.Get(self: any, id: number?): any
		return if id ~= nil then self.Combatants[id] else nil
	end
	function store.Participants(_self: any): { any }
		return {}
	end
	function store.Name(_self: any, id: number?): string
		return "Player " .. tostring(id)
	end
	function store.TeamName(_self: any, _team: number): string
		return "Lime"
	end
	function store.TeamColor(_self: any, _team: number): Color3
		return Color3.new(0, 1, 0)
	end
	function store.InkColor(_self: any, _id: number?): Color3
		return Color3.new(0, 1, 0)
	end
	function store.LocalTeam(_self: any): number
		return 1
	end
	return store
end

local function cardsRig(source: ScreenGui, entry: any): any
	local _, _, screen = copy(source)
	local slots = find(screen, "GunSlots")
	local cards = Cards.new({
		Root = slots,
		Name = find(slots, "WeaponName"),
		Lib = {
			TierOf = HudNew.tierOf,
			ItemName = HudNew.itemName,
			KeyText = keyText,
			SlotWeapon = function(e: any, i: number): string?
				return e.Weapons[i]
			end,
			ShowName = function() end,
			Sound = function() end,
			Button = function() end,
			Act = function() end,
			TouchSlots = HudNew.TouchSlots,
		},
	})
	local r = { Slots = slots, Cards = cards, Entry = entry, T = 100 }
	function r.Step(seconds: number)
		for _ = 1, math.max(1, math.round(seconds * 60)) do
			r.T += 1 / 60
			cards:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.T, Device = "KeyboardMouse" }, r.T, r.Entry)
		end
	end
	table.insert(open, function()
		pcall(function()
			cards:Destroy()
		end)
	end)
	return r
end

local function hintsRig(source: ScreenGui): any
	local _, gui, screen = copy(source)
	local pressed: { [GuiObject]: () -> () } = {}
	local hints = Trythis.new({
		Gui = gui,
		Root = screen,
		Store = nil,
		Motion = nil,
		Lib = {},
		Act = function() end,
		Button = function(target: any, call: () -> ())
			pressed[target] = call
		end,
		KeyText = keyText,
		Config = function(): any
			return nil
		end,
		Refuse = function() end,
		Grenade = HudNew.grenadeOf,
	})
	local r = { Screen = screen, Hints = hints, Pressed = pressed, T = 100 }
	function r.Step(seconds: number, device: string?)
		for _ = 1, math.max(1, math.round(seconds * 60)) do
			r.T += 1 / 60
			hints:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.T, Device = device or "KeyboardMouse" }, { MapOpen = false, BoardOpen = false }, { GrenadeLockedUntil = 0 })
		end
	end
	table.insert(open, function()
		pcall(function()
			hints:Destroy()
		end)
	end)
	return r
end

return function(t: TestKit.Context)
	t.afterEach(function()
		for _, done in open do
			done()
		end
		table.clear(open)
	end)

	t.describe("GameplayShowcase: the template", function()
		t.it("has the new parts, the moved kill counter and every new anchor at 0.5", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local S = find(source, "Screen")
			t.expect(source:GetAttribute("Design")).toBe("Final")
			for slot = 1, 3 do
				for _, face in { "Square.Face", "Held" } do
					local root = find(S, "GunSlots.Slot" .. slot .. "." .. face)
					for _, part in { "Texture", "TextureShade", "CornerBand", "CornerTri", "Sparkle1", "Sparkle2", "Sparkle3", "Sparkle4" } do
						local got = root:FindFirstChild(part)
						t.expect(got ~= nil and got:IsA("ImageLabel") and got.Image ~= "").toBe(true)
						t.expect(got.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
					end
					t.expect(root.Texture.ImageTransparency).toBeCloseTo(0.75, 1e-3)
					t.expect(root.CornerBand.ZIndex > root.Texture.ZIndex and root.Sheen.ZIndex > root.Sparkle1.ZIndex).toBe(true)
				end
			end
			-- the status row: straight above the kill counter, their right edges together
			local status, tag = find(S, "ServerStatus"), find(S, "TagCounter")
			t.expect(status.Position.X.Scale).toBeCloseTo(tag.Position.X.Scale, 1e-5)
			t.expect(status.Size.X.Scale).toBeCloseTo(tag.Size.X.Scale, 1e-4)
			t.expect(status.Position.Y.Scale * 1080).toBeCloseTo(59, 0.01)
			t.expect(tag.Position.Y.Scale * 1080).toBeCloseTo(130.5, 0.01)
			for _, part in { "Region", "Pin", "Ping", "FPS", "Version" } do
				t.expect(status:FindFirstChild(part) ~= nil).toBe(true)
				t.expect(status[part].AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
			end
			t.expect(status.FPS.TextTransparency).toBeCloseTo(0.25, 1e-3)
			t.expect(status.Ping.TextTransparency).toBeCloseTo(0.45, 1e-3)
			t.expect(status:GetAttribute("VersionSuffix")).toBe(" (BETA)")
			t.expect(find(S, "Version").Visible).toBe(false)
			-- the announcement lane
			local announce = find(S, "Announce")
			t.expect(announce:GetAttribute("Look")).toBe("Splat")
			local body = find(announce, "LaneA.Unit.Stretch.Plate.Body")
			for _, part in { "Left", "Middle", "Right", "SplatLeft", "SplatRight", "Sheen" } do
				t.expect(body:FindFirstChild(part) ~= nil).toBe(true)
			end
			t.expect(find(announce, "LaneA.Unit.LineShadow")).toBe(nil)
			t.expect(find(announce, "LaneA.Unit.Line.UIStroke").Thickness).toBeCloseTo(5, 1e-3)
			for _, part in announce:GetDescendants() do
				if part:IsA("GuiObject") then
					t.expect(part.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				end
			end
			-- the pills' press splat: hidden, behind the pill
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn", "InspectBtn" } do -- (2026-11-10) + the Inspect pill
				local splat = find(S, "KeyBar." .. name .. ".Splat")
				t.expect(splat.Visible).toBe(false)
				t.expect(splat.ZIndex < find(S, "KeyBar." .. name .. ".Pill").ZIndex).toBe(true)
			end
		end)
	end)

	t.describe("GameplayShowcase: GameplayHUDNew.ServerStatus", function()
		t.it("has the lobby's levels and words", function()
			t.expect(ServerStatus.fpsLevel(60)).toBe("Good")
			t.expect(ServerStatus.fpsLevel(49)).toBe("Warn")
			t.expect(ServerStatus.fpsLevel(29)).toBe("Bad")
			t.expect(ServerStatus.pingLevel(149)).toBe("Good")
			t.expect(ServerStatus.pingLevel(150)).toBe("Warn")
			t.expect(ServerStatus.pingLevel(250)).toBe("Bad")
			t.expect(ServerStatus.pingText(61.6)).toBe("62ms")
			t.expect(ServerStatus.pingText(nil)).toBe("--ms")
			t.expect(ServerStatus.fpsText(59.6)).toBe("60 FPS")
			t.expect(ServerStatus.fpsText(nil)).toBe("-- FPS")
			t.expect(ServerStatus.versionText(12544, " (BETA)")).toBe("Version 12544 (BETA)")
			t.expect(ServerStatus.versionText(0)).toBe("Version 0")
			t.expect(ServerStatus.regionText("Los Angeles")).toBe("Los Angeles")
			t.expect(ServerStatus.regionText("  Ashburn ")).toBe("Ashburn")
			t.expect(ServerStatus.regionText(nil)).toBe("")
			t.expect(ServerStatus.popCurve(0.12) > 1.15).toBe(true)
			t.expect(ServerStatus.popCurve(1)).toBe(1)
			local s, compact = ServerStatus.deviceScale("Touch")
			t.expect(s == ServerStatus.PhoneScale and compact).toBe(true)
			local s2, compact2 = ServerStatus.deviceScale("Gamepad")
			t.expect(s2 == 1 and not compact2).toBe(true)
			local s3, compact3 = ServerStatus.deviceScale("Touch", false)
			t.expect(s3 == 1 and not compact3).toBe(true)
		end)

		t.it("lays the row out right to left from the box's right edge, FPS and ping only on a phone", function()
			local w = { Version = 120, Fps = 78, Ping = 60, Region = 106 }
			local b = ServerStatus.layout(w, false)
			local G, W = ServerStatus.Gaps, ServerStatus.W
			t.expect(b.Version.X + b.Version.W / 2).toBeCloseTo(W, 1e-6)
			t.expect((b.Version.X - b.Version.W / 2) - (b.Fps.X + b.Fps.W / 2)).toBeCloseTo(G.Version, 1e-6)
			t.expect((b.Fps.X - b.Fps.W / 2) - (b.Ping.X + b.Ping.W / 2)).toBeCloseTo(G.Fps, 1e-6)
			t.expect((b.Ping.X - b.Ping.W / 2) - (b.Pin.X + b.Pin.W / 2)).toBeCloseTo(G.Ping, 1e-6)
			t.expect((b.Pin.X - b.Pin.W / 2) - (b.Region.X + b.Region.W / 2)).toBeCloseTo(G.Pin, 1e-6)
			local c = ServerStatus.layout(w, true)
			t.expect(c.Version.On or c.Region.On or c.Pin.On).toBe(false)
			t.expect(c.Fps.X + c.Fps.W / 2).toBeCloseTo(W, 1e-6)
			t.expect(c.Ping.On).toBe(true)
		end)

		t.it("shows the values on the template, colours them by level, pops a level change, pulses the red", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local _, _, screen = copy(source)
			local root = find(screen, "ServerStatus")
			local status = ServerStatus.new({ Root = root, Live = false })
			local now = 50
			local function step(seconds: number, device: string?)
				for _ = 1, math.max(1, math.round(seconds * 60)) do
					now += 1 / 60
					status:Step({ Now = now, Dt = 1 / 60, Device = device or "KeyboardMouse" })
				end
			end
			status:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles" })
			step(1)
			t.expect(root.Region.Text).toBe("Los Angeles")
			t.expect(root.Ping.Text).toBe("62ms")
			t.expect(root.FPS.Text).toBe("60 FPS")
			t.expect(root.Version.Text).toBe("Version " .. tostring(game.PlaceVersion) .. " (BETA)")
			t.expect(root.FPS.TextColor3:ToHex()).toBe("1fb24a")
			t.expect(root.Ping.TextColor3:ToHex()).toBe("c9cbcf")
			t.expect(root.Region.Visible and root.Pin.Visible and root.Version.Visible).toBe(true)
			-- left to right: region, pin, ping, FPS, version; the version's right edge on the box's
			local order = { root.Region, root.Pin, root.Ping, root.FPS, root.Version }
			for i = 2, #order do
				t.expect(order[i - 1].Position.X.Scale < order[i].Position.X.Scale).toBe(true)
			end
			t.expect(root.Version.Position.X.Scale + root.Version.Size.X.Scale / 2).toBeCloseTo(1, 1e-3)
			-- transparencies are the template's, never written
			t.expect(root.FPS.TextTransparency).toBeCloseTo(0.25, 1e-3)
			-- S2: FPS drops into the yellow: a pop, the colour eases there
			status:SetStats({ Fps = 40 })
			step(0.1)
			t.expect(status:Inspect().Items.Fps.Pop > 1.05).toBe(true)
			step(1)
			t.expect(root.FPS.TextColor3:ToHex()).toBe("ffc428")
			t.expect(status:Inspect().Items.Fps.Pop).toBeCloseTo(1, 1e-3)
			-- S3: the ping in the red pulses
			status:SetStats({ PingMs = 400 })
			step(1)
			t.expect(root.Ping.TextColor3:ToHex()).toBe("ff5a48")
			local biggest = 0
			for _ = 1, 60 do
				step(1 / 60)
				biggest = math.max(biggest, status:Inspect().Items.Ping.Pop)
			end
			t.expect(biggest > 1.04).toBe(true)
			-- a phone: ping + FPS only, x1.5
			step(0.1, "Touch")
			local i = status:Inspect()
			t.expect(i.Compact).toBe(true)
			t.expect(i.Scale).toBeCloseTo(1.5, 1e-3)
			t.expect(root.Region.Visible or root.Pin.Visible or root.Version.Visible).toBe(false)
			t.expect(root.Ping.Visible and root.FPS.Visible).toBe(true)
			t.expect(root.FPS.Position.X.Scale + root.FPS.Size.X.Scale / 2).toBeCloseTo(1, 1e-3)
			-- and back on a pad: the whole row
			step(0.1, "Gamepad")
			t.expect(status:Inspect().Compact).toBe(false)
			t.expect(root.Region.Visible and root.Pin.Visible and root.Version.Visible).toBe(true)
		end)

		t.it("(S1) lands right to left on the Mode beat, the pin dropping in", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local _, _, screen = copy(source)
			local root = find(screen, "ServerStatus")
			local beat = 0
			local status = ServerStatus.new({
				Root = root,
				Live = false,
				Motion = {
					Since = function(_self: any, key: string, _now: number): number?
						return if key == "Mode" then beat else nil
					end,
				},
			})
			status:SetStats({ PingMs = 62, Fps = 60, Region = "Los Angeles" })
			status:Step({ Now = 1, Dt = 1 / 60, Device = "KeyboardMouse" })
			t.expect(root.Version.Visible or root.Region.Visible).toBe(false)
			beat = 0.06
			status:Step({ Now = 1.06, Dt = 1 / 60, Device = "KeyboardMouse" })
			t.expect(root.Version.Visible).toBe(true)
			t.expect(root.Region.Visible).toBe(false)
			local rest = status:Inspect().Items.Version.Box
			t.expect(root.Version.Position.X.Scale > rest.X / ServerStatus.W + 0.01).toBe(true)
			beat = 0.05 + 3 * 0.05 + 0.1
			status:Step({ Now = 1.3, Dt = 1 / 60, Device = "KeyboardMouse" })
			t.expect(root.Pin.Visible).toBe(true)
			t.expect(root.Pin.Position.Y.Scale < 14.5 / 26).toBe(true)
			beat = 3
			status:Step({ Now = 4, Dt = 1 / 60, Device = "KeyboardMouse" })
			t.expect(root.Version.Position.X.Scale).toBeCloseTo(rest.X / ServerStatus.W, 1e-4)
			t.expect(root.Pin.Position.Y.Scale).toBeCloseTo(14.5 / 26, 1e-4)
			t.expect(root.Region.Visible).toBe(true)
		end)
	end)

	t.describe("GameplayShowcase: the gun cards' art and effects", function()
		local function entry(active: number): any
			return { Weapons = { "InkSniper", "InkPistol", "InkRPG" }, Skins = {}, ActiveSlot = active, Alive = true, Reloading = false, GrenadeLockedUntil = 0 }
		end

		t.it("tints the corner accent per tier, gives only Common the darker rays, keeps the sizes", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local r = cardsRig(source, entry(1))
			r.Step(1)
			local i = r.Cards:Inspect()
			t.expect(i.Look).toBe("Frames")
			t.expect(i.Showcase).toBe(true)
			t.expect(i.Tiers).toEqual({ "Epic", "Common", "Legendary" })
			t.expect(i.Sizes).toEqual({ Cards.HeldSize, Cards.Idle, Cards.Idle })
			for slot, tier in { "Epic", "Common", "Legendary" } do
				local tints = Cards.Showcase.Tiers[tier]
				for _, face in { "Square.Face", "Held" } do
					local root = find(r.Slots, "Slot" .. slot .. "." .. face)
					t.expect("#" .. root.CornerBand.ImageColor3:ToHex()).toBe(tints.Band)
					t.expect("#" .. root.CornerTri.ImageColor3:ToHex()).toBe(tints.Tri)
					t.expect(root.TextureShade.Visible).toBe(tier == "Common")
				end
			end
		end)

		t.it("(X1) a selection flashes the rays, grows the accent out of the corner, bursts the sparkles; (X2) then the rays swell gently", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local r = cardsRig(source, entry(1))
			r.Step(1.5)
			local held = find(r.Slots, "Slot3.Held")
			local baseBand = held.CornerBand.Size.X.Scale
			r.Entry.ActiveSlot = 3
			r.Step(0.05)
			t.expect(held.CornerBand.Size.X.Scale < baseBand).toBe(true) -- growing out of the corner
			r.Step(0.1)
			t.expect(held.Texture.ImageTransparency < 0.62).toBe(true) -- brighter than the drawn 0.75 (the face has faded in)
			t.expect(held.Sparkle1.ImageTransparency < 0.6).toBe(true)
			r.Step(0.5)
			t.expect(held.CornerBand.Size.X.Scale).toBeCloseTo(baseBand, 1e-4)
			local lowest, highest = 1, 0
			for _ = 1, 170 do
				r.Step(1 / 60)
				lowest = math.min(lowest, held.Texture.ImageTransparency)
				highest = math.max(highest, held.Texture.ImageTransparency)
			end
			t.expect(highest <= 0.751 and highest > 0.72).toBe(true)
			t.expect(lowest >= 0.655 and lowest < 0.7).toBe(true)
			-- a card that isn't held stays at its drawn strength
			t.expect(find(r.Slots, "Slot2.Square.Face.Texture").ImageTransparency).toBeCloseTo(0.75, 1e-3)
		end)

		t.it("(X3) a finished reload flashes the rays again, the hidden faces stay untouched", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local r = cardsRig(source, entry(1))
			r.Step(1.5)
			local held = find(r.Slots, "Slot1.Held")
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = r.T + 0.2
			r.Step(0.1)
			r.Entry.Reloading = false
			r.Entry.ReloadEndsAt = nil
			r.Step(0.05)
			local i = r.Cards:Inspect()
			t.expect(i.Held).toBe(1)
			t.expect(held.Texture.ImageTransparency < 0.66).toBe(true)
			r.Step(1)
			t.expect(held.Texture.ImageTransparency >= 0.65).toBe(true)
		end)
	end)

	t.describe("GameplayShowcase: the Splat announcement rows", function()
		t.it("fits a line on the band: the drawn band for DOUBLE SPLAT, stretched for longer lines, shrunk past the widest row", function()
			local S = Announce.Splat
			local size, width, stretch = Announce.fitLine("DOUBLE SPLAT", "Splat")
			t.expect(size).toBeCloseTo(S.Size * 1.155, 1e-3)
			t.expect(stretch).toBeCloseTo(1, 0.02)
			t.expect(width > 380 and width < 420).toBe(true)
			local _, w2, s2 = Announce.fitLine("LIAMBORN IS ON A 5 SPLAT", "Splat")
			t.expect(s2 > 1.1).toBe(true)
			t.expect(w2 + S.RowW - S.PanelW + 2 * S.Pad).toBeCloseTo(S.RowW * s2, 1)
			local s3, w3, stretch3 = Announce.fitLine("XXNOODLEXX IS ON A 10 SPLAT STREAK", "Splat")
			t.expect(s3 < S.Size * 1.155 and s3 >= S.MinSize * 1.155).toBe(true)
			t.expect(S.RowW * stretch3 <= S.MaxW + 1).toBe(true)
			t.expect(w3 > 0).toBe(true)
			-- no look: the slash's own numbers
			local slashSize = Announce.fitLine("DOUBLE SPLAT")
			t.expect(slashSize).toBeCloseTo(30.5 * 1.155, 1e-3)
		end)

		local function announceRig(source: ScreenGui): any
			local _, gui, screen = copy(source)
			local announce = Announce.new({ screen = screen, gui = gui, store = fakeStore() })
			local r = { Screen = screen, A = announce, T = 10 }
			function r.Step(seconds: number)
				for _ = 1, math.max(1, math.round(seconds * 60)) do
					r.T += 1 / 60
					announce:Step({ Now = r.T, Dt = 1 / 60, ServerNow = r.T, Device = "KeyboardMouse" }, { Visible = true, MapOpen = false })
				end
			end
			table.insert(open, function()
				pcall(function()
					announce:Destroy()
				end)
			end)
			return r
		end

		t.it("binds Look = Splat, lays a row out with a splat on each end of the band, and lands, stacks and dries it", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local r = announceRig(source)
			r.Step(0.1)
			t.expect(r.A:Inspect().Look).toBe("Splat")
			t.expect(r.A:Inspect().RowHeight).toBe(Announce.Splat.RowH)
			r.A:KillLine("Double Splat", "Chain", r.T)
			r.Step(0.05)
			local unit = find(r.Screen, "Announce.LaneA.Unit")
			local body = find(unit, "Stretch.Plate.Body")
			local S = Announce.Splat
			t.expect(unit.Visible).toBe(true)
			local stretch = r.A:Inspect().Rows[1].Stretch or unit.Size.X.Scale
			local width = S.RowW * unit.Size.X.Scale
			local panelW = S.PanelW + width - S.RowW
			t.expect(body.SplatLeft.Position.X.Scale).toBeCloseTo(0.5 - panelW / 2 / width + S.SplatLeft.X / width, 1e-4)
			t.expect(body.SplatRight.Position.X.Scale).toBeCloseTo(0.5 + panelW / 2 / width + S.SplatRight.X / width, 1e-4)
			-- the three slices cover the band with no gap (the middle laps a little under each end)
			local leftEnd = body.Left.Position.X.Scale + body.Left.Size.X.Scale / 2
			local midStart = body.Middle.Position.X.Scale - body.Middle.Size.X.Scale / 2
			local midEnd = body.Middle.Position.X.Scale + body.Middle.Size.X.Scale / 2
			local rightStart = body.Right.Position.X.Scale - body.Right.Size.X.Scale / 2
			t.expect(midStart <= leftEnd + 1e-6 and leftEnd - midStart < 2 / width).toBe(true)
			t.expect(rightStart <= midEnd + 1e-6 and midEnd - rightStart < 2 / width).toBe(true)
			t.expect(find(unit, "Line").Rotation).toBe(0)
			t.expect(stretch ~= nil).toBe(true)
			-- the ends burst after the band starts landing, the left one first
			local hit = InkSplat.scaled(0.09)
			t.expect(find(body, "SplatLeft.BurstScale").Scale < 0.01).toBe(true)
			r.Step(hit * 0.55 + 0.02)
			local leftNow, rightNow = find(body, "SplatLeft.BurstScale").Scale, find(body, "SplatRight.BurstScale").Scale
			t.expect(leftNow > rightNow).toBe(true)
			-- the band's white flash as it hits, back to its ink after it; the shine runs once
			local flashed, shone = 0, false
			for _ = 1, 90 do
				r.Step(1 / 60)
				flashed = math.max(flashed, body.Middle.ImageColor3.B)
				shone = shone or body.Sheen.Visible
			end
			t.expect(flashed > S.Ink.B + 0.3).toBe(true)
			t.expect(shone).toBe(true)
			t.expect(near(body.Middle.ImageColor3.B, S.Ink.B, 0.01)).toBe(true)
			t.expect(body.Sheen.Visible).toBe(false)
			t.expect(find(body, "SplatRight.BurstScale").Scale > 0.9).toBe(true)
			-- a second line pushes this one to the second row: x0.6
			r.A:KillLine("Revenge", "Revenge", r.T)
			r.Step(0.55)
			local rows = r.A:Inspect().Rows
			local second
			for _, row in rows do
				if row.Slot == 2 then
					second = row
				end
			end
			t.expect(second ~= nil).toBe(true)
			t.expect(second.Scale).toBeCloseTo(S.Row2Scale, 0.04)
			-- both dry away
			r.Step(5)
			t.expect(#r.A:Inspect().Rows).toBe(0)
		end)

		t.it("time and notification call-outs land on the band as rows, in capitals; the same words again are shown longer", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local _, gui, screen = copy(source)
			local HudCallouts = require(MatchHudFolder.Screens.HudCallouts) :: any
			local announce = Announce.new({ screen = screen, gui = gui, store = fakeStore() })
			local callouts = HudCallouts.new(screen)
			local now = 5
			local state = { Visible = true, Remaining = 100, Live = true, Overtime = false, SpecialReady = false, SpecialKey = "Q" }
			local function tick(seconds: number)
				for _ = 1, math.max(1, math.round(seconds * 60)) do
					now += 1 / 60
					callouts:Step({ Now = now, Dt = 1 / 60, ServerNow = now, Device = "KeyboardMouse" }, state)
					announce:Step({ Now = now, Dt = 1 / 60, ServerNow = now, Device = "KeyboardMouse" }, { Visible = true, MapOpen = false })
				end
			end
			tick(0.1)
			callouts:Notify("Overtime!", now, 2)
			tick(0.5)
			local rows = announce:Inspect().Rows
			t.expect(#rows).toBe(1)
			t.expect(rows[1].Text).toBe("OVERTIME!")
			t.expect(callouts:Inspect().Callout).toBe(nil)
			t.expect((find(screen, "Callout") :: GuiObject).Visible).toBe(false)
			callouts:Notify("Overtime!", now, 2)
			tick(0.1)
			t.expect(#announce:Inspect().Rows).toBe(1)
			callouts:TimeCallout(60, now)
			tick(0.7)
			local texts = {}
			for _, row in announce:Inspect().Rows do
				table.insert(texts, row.Text)
			end
			table.sort(texts)
			t.expect(table.concat(texts, " | ")).toBe("1 MINUTE LEFT! | OVERTIME!")
			pcall(function()
				callouts:Destroy()
				announce:Destroy()
			end)
		end)

		t.it("(2026-11-10) the giggle: a quick wobble that dies away, swelling at each tilt; none before the hit, after it or reduced", function()
			local G = Announce.Splat.Giggle
			for _, t0 in { -1, 0, G.Length, G.Length + 1 } do
				local turn, grow = Announce.giggle(t0)
				t.expect(turn).toBe(0)
				t.expect(grow).toBe(1)
			end
			local turn, grow = Announce.giggle(0.05, true)
			t.expect(turn).toBe(0)
			t.expect(grow).toBe(1)
			local first, firstGrow = Announce.giggle(1 / (4 * G.Hz))
			local second = Announce.giggle(3 / (4 * G.Hz))
			local third = Announce.giggle(5 / (4 * G.Hz))
			t.expect(first > G.Turn * 0.8).toBe(true)
			t.expect(firstGrow > 1 + G.Grow * 0.8).toBe(true)
			t.expect(second < -G.Turn * 0.5 and -second < first).toBe(true)
			t.expect(third > 0 and third < -second).toBe(true)
			local most, low = 0, math.huge
			for i = 0, 200 do
				local a, b = Announce.giggle(G.Length * i / 200)
				most = math.max(most, math.abs(a))
				low = math.min(low, b)
			end
			t.expect(most <= G.Turn).toBe(true)
			t.expect(low >= 1).toBe(true)
			t.expect(math.abs((Announce.giggle(G.Length * 0.8))) < G.Turn * 0.05).toBe(true)
		end)

		t.it("(2026-11-10) a row giggles as it hits and again on a chain take-over; Giggle = false keeps the old landing", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local G = Announce.Splat.Giggle
			local hit = InkSplat.scaled(0.09)
			local r = announceRig(source)
			local still = announceRig(source)
			still.Screen.Announce:SetAttribute("Giggle", false)
			r.Step(0.1)
			still.Step(0.1)
			t.expect(r.A:Inspect().Giggle).toBe(true)
			t.expect(still.A:Inspect().Giggle).toBe(false)
			local unitA = find(r.Screen, "Announce.LaneA.Unit")
			local unitB = find(still.Screen, "Announce.LaneA.Unit")
			r.A:KillLine("Double Splat", "Chain", r.T)
			still.A:KillLine("Double Splat", "Chain", still.T)
			-- the two rigs step together: the same row, one giggling
			local early, most, least, apart, stillMoved = 0, 0, 0, 0, 0
			for i = 1, math.round((hit + G.Length + 0.3) * 60) do
				r.Step(1 / 60)
				still.Step(1 / 60)
				local a, b = r.A:Inspect().Rows[1], still.A:Inspect().Rows[1]
				if i / 60 < hit - 0.03 then
					early = math.max(early, math.abs(a.Giggle))
				end
				most, least = math.max(most, a.Giggle), math.min(least, a.Giggle)
				stillMoved = math.max(stillMoved, math.abs(b.Giggle))
				apart = math.max(apart, math.abs(unitA.Rotation - unitB.Rotation))
			end
			t.expect(early).toBe(0)
			t.expect(most > G.Turn * 0.5).toBe(true)
			t.expect(least < -G.Turn * 0.3).toBe(true)
			t.expect(apart > G.Turn * 0.4).toBe(true)
			t.expect(stillMoved).toBe(0)
			-- after it: both on the same tilt and size
			t.expect(r.A:Inspect().Rows[1].Giggle).toBe(0)
			t.expect(near(unitA.Rotation, unitB.Rotation, 1e-3)).toBe(true)
			t.expect(near(r.A:Inspect().Rows[1].Scale, still.A:Inspect().Rows[1].Scale, 1e-3)).toBe(true)
			-- a chain take-over giggles it again
			r.A:KillLine("Triple Splat", "Chain", r.T)
			local again = 0
			for _ = 1, math.round(G.Length * 60) do
				r.Step(1 / 60)
				again = math.max(again, r.A:Inspect().Rows[1].Giggle)
			end
			t.expect(again > G.Turn * 0.4).toBe(true)
			r.Step(0.3)
			t.expect(r.A:Inspect().Rows[1].Giggle).toBe(0)
		end)

		t.it("a template without Look (the rollback FinalV3) still binds the slash", function()
			local ui = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local parked = find(ui, "Drafts.GameplayHUDScreen_FinalV3")
			if parked == nil then
				t.expect("no parked FinalV3").toBe("")
				return
			end
			local r = announceRig(parked)
			r.Step(0.1)
			t.expect(r.A:Inspect().Look).toBe("Slash")
		end)
	end)

	t.describe("GameplayShowcase: the key pills' hover and press", function()
		t.it("(H7) a hover lights the pill's rim, (H8) a press lands the splat at the left end and dries it", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local r = hintsRig(source)
			r.Step(1.5)
			local btn = find(r.Screen, "KeyBar.SettingsBtn")
			local rest = find(btn, "Pill.UIStroke").Color
			local pose = btn:FindFirstChildWhichIsA("UIScale")
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			-- (the mouse is simulated through the binder's own hint: hover by its fields)
			local hint
			for _, h in (r.Hints :: any)._hints do
				if h.Name == "SettingsBtn" then
					hint = h
				end
			end
			hint.Hover = true
			r.Step(0.5)
			t.expect(pose.Scale).toBeCloseTo(1, 0.005) -- (UiFx's own hover grow is the button's, not wired in this rig)
			t.expect(find(btn, "Pill.UIStroke").Color ~= rest).toBe(true)
			hint.Hover = false
			r.Step(0.5)
			t.expect(find(btn, "Pill.UIStroke").Color:ToHex()).toBe(rest:ToHex())
			t.expect(find(btn, "Splat").Visible).toBe(false)
			-- a click
			r.Pressed[btn]()
			r.Step(0.02)
			t.expect(pose.Scale < 1).toBe(true)
			r.Step(0.2)
			t.expect(find(btn, "Splat").Visible).toBe(true)
			t.expect(find(btn, "Splat").ImageTransparency).toBeCloseTo(0, 1e-3)
			r.Step(0.42)
			t.expect(find(btn, "Splat").ImageTransparency > 0.3).toBe(true)
			r.Step(0.3)
			t.expect(find(btn, "Splat").Visible).toBe(false)
		end)
	end)
end
