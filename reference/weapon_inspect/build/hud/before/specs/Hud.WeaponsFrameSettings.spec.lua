--!strict
--[[
	Hud/WeaponsFrameSettings (2026-11-07; record reference/weapons_frame_settings/build/CHANGES.md) — the Figma "Weapons Frame
	& Settings" re-skin (Splatoon UI > InkShot 1785:38) of the match HUD's gun cards, weapon name and key hints. The template:
	the live StarterGui.UI.GameplayHUDScreen once it says Version = "FinalV3", else the draft
	StarterGui.UI.Drafts.GameplayHUDScreen_Frames (before the swap). The classic template (the rollback): the parked
	Drafts.GameplayHUDScreen_FinalV2 after the swap, the live one before it. Detached, script-free copies only (the place is
	only read):
	  * the template: the new parts (cards' faces + badge, the name's tier looks, the pill hints), their switches
	    (GunSlots CardLook = "Frames", WeaponName GradientFit, KeyBar HintLook = "Pills"), the old parts' boxes kept
	    (GunSlots, WeaponName, the KeyBar: 31 px pills on the old row's centre line and right edge), AnchorPoint 0.5 (G's
	    LightClip / Light aside);
	  * GameplayHUDNew.Cards on it: tier paint, the 144 / 115 sizes, a switch's cross-fade, the badge in the corner, a
	    refusal's red flash back to the plate's black, the reload strip, the rarity sheen;
	  * GameplayHUDNew.Trythis on it: Trythis.pillRow, the keyboard row (K / TAB / G / L), the pad row (Leaderboard and
	    Lobby fold, Settings shows MENU and grows, Settings and Grenade slide to the right edge), back to the keyboard, G's
	    refill;
	  * GameplayHUDNew.fitKeys (the name's gradient across its words);
	  * the classic template still binding the classic look (Cards Look "Classic", Trythis HintLook "Caps").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local Cards = require(MatchHudFolder.Screens.GameplayHUDNew.Cards) :: any
local Trythis = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
local KeyHints = require(MatchHudFolder.KeyHints) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any

local K = 31 / 26
local PLATE = "050507"
local BARS = {
	Legendary = "rbxassetid://110508230785603",
	Epic = "rbxassetid://86609389660850",
	Rare = "rbxassetid://135186498306245",
	Uncommon = "rbxassetid://94111750921683",
	Common = "rbxassetid://120607641491207",
}
local NAME_KEYS = { -- the Figma name gradients (end, middle)
	Legendary = { "f58f01", "c58c3c" },
	Epic = { "bc01f5", "7844be" },
	Rare = { "0192f5", "4467be" },
	Uncommon = { "01f511", "44be5a" },
	Common = { "e9e9e9", "4d4d4d" },
}

------------------------------------------------------------------------------------------------
-- Templates
------------------------------------------------------------------------------------------------

local function folder(): Instance?
	return ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
end
local function find(root: Instance?, path: string): any
	local at = root
	for name in string.gmatch(path, "[^%.]+") do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end
-- the new template: the live one once it is FinalV3, else the draft
local function framesTemplate(): ScreenGui?
	local ui = folder()
	local parkedFinalV3 = find(ui, "Drafts.GameplayHUDScreen_FinalV3") -- (2026-11-09) the GameplayShowcase swap parked it: it is the rollback
	if parkedFinalV3 ~= nil and parkedFinalV3:IsA("ScreenGui") then
		return parkedFinalV3
	end
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "FinalV3" then
		return live
	end
	local draft = find(ui, "Drafts.GameplayHUDScreen_Frames")
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
-- the classic template (the rollback): the parked FinalV2 after the swap, the live one before it
local function classicTemplate(): ScreenGui?
	local ui = folder()
	local parked = find(ui, "Drafts.GameplayHUDScreen_FinalV2")
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	return if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "FinalV2" then live else nil
end

local function keyText(action: string, device: string): string
	local ok, text = pcall(KeyHints.text, action, device)
	return if ok and type(text) == "string" then text else ""
end

------------------------------------------------------------------------------------------------
-- Rigs: Cards / Trythis on a detached copy (MatchHud's way, no HudMotion cue: the row at rest)
------------------------------------------------------------------------------------------------

type Rig = { Host: Folder, Gui: ScreenGui, Screen: Instance, Cards: any, Hints: any, Entry: any, T: number, Sounds: { string }, Done: () -> () }
local open: { () -> () } = {}

local function rig(source: ScreenGui, entry: any, config: any?): Rig
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local screen = gui:FindFirstChild("Screen") :: Instance
	local slots = find(screen, "GunSlots")
	local names = find(slots, "WeaponName")
	local sounds: { string } = {}
	local cards = Cards.new({
		Root = slots,
		Name = names,
		Lib = {
			TierOf = HudNew.tierOf,
			ItemName = HudNew.itemName,
			KeyText = keyText,
			SlotWeapon = function(e: any, i: number): string?
				return e.Weapons[i]
			end,
			ShowName = function(_text: string, _tier: string, _alpha: number) end,
			Sound = function(name: string)
				table.insert(sounds, name)
			end,
			Button = function() end,
			Act = function() end,
			TouchSlots = HudNew.TouchSlots,
		},
	})
	local hints = Trythis.new({
		Gui = gui,
		Root = screen,
		Store = nil,
		Motion = nil,
		Lib = {},
		Act = function() end,
		Button = function() end,
		KeyText = keyText,
		Config = function(name: string): any
			return if name == "SubWeaponConfig" then config else nil
		end,
		Refuse = function() end,
		Grenade = HudNew.grenadeOf,
	})
	local r: Rig
	local closed = false
	local function done()
		if closed then
			return
		end
		closed = true
		pcall(function()
			cards:Destroy()
		end)
		pcall(function()
			hints:Destroy()
		end)
		host:Destroy()
	end
	table.insert(open, done)
	r = { Host = host, Gui = gui, Screen = screen, Cards = cards, Hints = hints, Entry = entry, T = 100, Sounds = sounds, Done = done }
	return r
end
-- steps both binders `seconds` at 60 fps on `device`
local function step(r: Rig, seconds: number, device: string?)
	local n = math.max(1, math.round(seconds * 60))
	for _ = 1, n do
		r.T += 1 / 60
		local frame = { Dt = 1 / 60, Now = r.T, ServerNow = r.T, Device = device or "KeyboardMouse" }
		if r.Cards ~= nil then
			r.Cards:Step(frame, r.T, r.Entry)
		end
		r.Hints:Step(frame, { MapOpen = false, BoardOpen = false }, r.Entry)
	end
end
local function entryOf(active: number): any
	return { Weapons = { "InkSniper", "InkShotgun", "InkRPG" }, Skins = {}, ActiveSlot = active, Alive = true, Reloading = false, GrenadeLockedUntil = 0 }
end
local function hex(c: Color3): string
	return c:ToHex()
end
local function tierHex(tier: string, key: string): string
	return string.lower(string.sub(Cards.Frames.Tiers[tier][key], 2))
end
local function button(r: Rig, name: string): any
	return find(r.Screen, "KeyBar." .. name)
end
-- the KeyBar's design width (the old row's box: its right edge is the row's)
local function barW(r: Rig): number
	return find(r.Screen, "KeyBar"):GetAttribute("DesignW")
end
-- a hint button's right edge in the bar's design px (its centre + half its width)
local function rightEdge(r: Rig, name: string): number
	local b = button(r, name)
	local W = barW(r)
	return b.Position.X.Scale * W + b.Size.X.Scale * W / 2
end

return function(t: TestKit.Context)
	t.afterEach(function()
		for _, done in open do
			done()
		end
		table.clear(open)
	end)

	t.describe("WeaponsFrameSettings: the template", function()
		t.it("has the new cards, name looks and pill hints, switched on, every anchor 0.5", function()
			local source = framesTemplate()
			t.expect(source ~= nil).toBe(true)
			if source == nil then
				return
			end
			t.expect(source:GetAttribute("Design")).toBe("Final")
			t.expect(source:GetAttribute("Version")).toBe("FinalV3")
			local slots = find(source, "Screen.GunSlots")
			t.expect(slots:GetAttribute("SlotStyle")).toBe("Cards")
			t.expect(slots:GetAttribute("CardLook")).toBe("Frames")
			local missing = {}
			for index = 1, 3 do
				for _, part in {
					"Square.Face.Back", "Square.Face.MainShadow", "Square.Face.Main", "Square.Face.Shade", "Square.Face.Texture",
					"Square.Face.Sheen.UIGradient", "Square.Face.Flash", "Held.Outline", "Held.Back", "Held.MainShadow", "Held.Main",
					"Held.Shade", "Held.Texture", "Held.BandFill.UIGradient", "Held.Sheen.UIGradient", "Held.Flash", "Render",
					"Title.Text", "Badge.Plate", "Badge.Key",
				} do
					if find(slots, "Slot" .. index .. "." .. part) == nil then
						table.insert(missing, "Slot" .. index .. "." .. part)
					end
				end
				t.expect(hex(find(slots, "Slot" .. index .. ".Badge.Plate").ImageColor3)).toBe(PLATE)
				t.expect(hex(find(slots, "Slot" .. index .. ".Square.Face.Flash").ImageColor3)).toBe("ff4b4b")
				t.expect(find(slots, "Slot" .. index .. ".Held.BandFill").ImageRectSize.X > 0).toBe(true)
			end
			local names = find(slots, "WeaponName")
			t.expect(names:GetAttribute("GradientFit")).toBe(true)
			for tier, bar in BARS do
				t.expect(find(names, tier .. ".Bar").Image).toBe(bar)
				local g = find(names, tier .. ".Text.Text"):FindFirstChildOfClass("UIGradient")
				t.expect(hex(g.Color.Keypoints[1].Value)).toBe(NAME_KEYS[tier][1])
				t.expect(hex(g.Color.Keypoints[2].Value)).toBe(NAME_KEYS[tier][2])
				if find(names, tier .. ".Text.Shadow") == nil then
					table.insert(missing, "WeaponName." .. tier .. ".Text.Shadow")
				end
			end
			local bar = find(source, "Screen.KeyBar")
			t.expect(bar:GetAttribute("HintLook")).toBe("Pills")
			t.expect(bar:GetAttribute("DesignW")).toBeCloseTo(bar.Size.X.Scale * 1920, 1e-3)
			t.expect(bar:GetAttribute("DesignH")).toBeCloseTo(31, 1e-3)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				for _, part in { "Pill", "Pill.Flash", "Pill.UICorner", "Pill.UIStroke", "Keycap.Key", "Label.Text" } do
					if find(bar, name .. "." .. part) == nil then
						table.insert(missing, "KeyBar." .. name .. "." .. part)
					end
				end
				t.expect(hex(find(bar, name .. ".Pill").BackgroundColor3)).toBe(PLATE)
				t.expect(find(bar, name .. ".Keycap.Key").FontFace.Family).toBe(Font.fromEnum(Enum.Font.FredokaOne).Family)
			end
			t.expect(find(bar, "GrenadeBtn.Keycap.LightClip.Light.KeyDark") ~= nil).toBe(true)
			t.expect(find(bar, "BoardBtn"):GetAttribute("Fold")).toBe(true)
			t.expect(find(bar, "LobbyBtn"):GetAttribute("Fold")).toBe(true)
			t.expect(find(bar, "SettingsBtn"):GetAttribute("Fold")).toBe(false)
			t.expect(table.concat(missing, ", ")).toBe("")
			local off = {}
			for _, root in { slots, bar } do
				for _, d in root:GetDescendants() do
					if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Name ~= "LightClip" and d.Name ~= "Light" then
						table.insert(off, d:GetFullName())
					end
					if d:IsA("ImageLabel") and d.Image == "" and d.Name ~= "Render" then
						table.insert(off, d:GetFullName() .. " (no image)")
					end
				end
			end
			t.expect(table.concat(off, ", ")).toBe("")
		end)

		t.it("keeps the old parts' boxes: GunSlots, WeaponName, the KeyBar (31 px pills on its centre line, its right edge)", function()
			local source, classic = framesTemplate(), classicTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local bar = find(source, "Screen.KeyBar")
			-- the row's right edge at x 1883 (the old row's), its pills 31 design px tall (the old row's height)
			t.expect((bar.Position.X.Scale + bar.Size.X.Scale / 2) * 1920).toBeCloseTo(1883, 0.01)
			t.expect(find(bar, "SettingsBtn.Pill").Size.Y.Scale * bar:GetAttribute("DesignH")).toBeCloseTo(31, 0.01)
			-- the pill's centre on the old row's centre line (y 1044.5)
			local top = (bar.Position.Y.Scale - bar.Size.Y.Scale / 2) * 1080
			t.expect(top + find(bar, "SettingsBtn.Pill").Position.Y.Scale * bar:GetAttribute("DesignH")).toBeCloseTo(1044.5, 0.01)
			if classic == nil then
				return -- (no classic template to compare with)
			end
			for _, path in { "Screen.GunSlots", "Screen.GunSlots.WeaponName", "Screen.GunSlots.Slot1", "Screen.GunSlots.Slot3", "Screen.KeyBar" } do
				t.expect(find(source, path).Position).toEqual(find(classic, path).Position)
				t.expect(find(source, path).Size).toEqual(find(classic, path).Size)
			end
			local old = find(classic, "Screen.KeyBar")
			t.expect((bar.Position.X.Scale + bar.Size.X.Scale / 2)).toBeCloseTo(old.Position.X.Scale + old.Size.X.Scale / 2, 1e-4)
		end)
	end)

	t.describe("WeaponsFrameSettings: GameplayHUDNew.Cards on the Frames template", function()
		t.it("paints each card in its gun's tier, keeps the 144 / 115 sizes and cross-fades a switch", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1))
			step(r, 1)
			local i = r.Cards:Inspect()
			t.expect(i.Look).toBe("Frames")
			t.expect(i.Tiers).toEqual({ "Epic", "Rare", "Legendary" })
			t.expect(i.Sizes).toEqual({ Cards.HeldSize, Cards.Idle, Cards.Idle })
			local slots = find(r.Screen, "GunSlots")
			t.expect(hex(find(slots, "Slot1.Held.Back").ImageColor3)).toBe(tierHex("Epic", "Back"))
			t.expect(hex(find(slots, "Slot1.Held.Main").ImageColor3)).toBe(tierHex("Epic", "Main"))
			t.expect(hex(find(slots, "Slot1.Square.Face.Main").ImageColor3)).toBe(tierHex("Epic", "Main"))
			t.expect(hex(find(slots, "Slot2.Square.Face.Back").ImageColor3)).toBe(tierHex("Rare", "Back"))
			t.expect(hex(find(slots, "Slot3.Square.Face.Main").ImageColor3)).toBe(tierHex("Legendary", "Main"))
			t.expect(find(slots, "Slot1.Held").Visible).toBe(true)
			t.expect(find(slots, "Slot1.Square").Visible).toBe(false)
			t.expect(find(slots, "Slot2.Square").Visible).toBe(true)
			t.expect(find(slots, "Slot2.Held").Visible).toBe(false)
			-- (W2) a switch to 3: both faces of 3 mid-fade, then 3 held at 144 and 1 back to square
			r.Entry.ActiveSlot = 3
			step(r, 0.05)
			t.expect(find(slots, "Slot3.Square").Visible and find(slots, "Slot3.Held").Visible).toBe(true)
			step(r, 1)
			i = r.Cards:Inspect()
			t.expect(i.Held).toBe(3)
			t.expect(i.Sizes).toEqual({ Cards.Idle, Cards.Idle, Cards.HeldSize })
			t.expect(find(slots, "Slot3.Held").Visible).toBe(true)
			t.expect(find(slots, "Slot3.Square").Visible).toBe(false)
			t.expect(find(slots, "Slot1.Square").Visible).toBe(true)
			t.expect(find(slots, "Slot1.Held").Visible).toBe(false)
			-- the row keeps its right edge (545 of 553) and bottom
			local s3 = find(slots, "Slot3")
			t.expect((s3.Position.X.Scale + s3.Size.X.Scale / 2) * Cards.W).toBeCloseTo(Cards.Right, 0.05)
		end)

		t.it("puts the badge inside the card's top-right corner, sized with the card", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1))
			step(r, 1)
			local slots = find(r.Screen, "GunSlots")
			for index, face in { "BadgeHeld", "BadgeSquare", "BadgeSquare" } do
				local badge = find(slots, "Slot" .. index .. ".Badge")
				local want = Cards.Frames[face]
				t.expect(badge.Visible).toBe(true)
				t.expect(badge.Position.X.Scale).toBeCloseTo(want[1], 1e-3)
				t.expect(badge.Position.Y.Scale).toBeCloseTo(want[2], 1e-3)
				t.expect(badge.Size.X.Scale).toBeCloseTo(want[3], 1e-3)
				t.expect(find(slots, "Slot" .. index .. ".Badge.Key").Text).toBe(tostring(index))
			end
		end)

		t.it("flashes a refused card and its badge red, then back to the plate's black (W6)", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1))
			r.Entry.Weapons[2] = nil -- an empty slot 2: its key is refused
			step(r, 1)
			r.Cards:Pressed(2, r.T)
			step(r, 0.05)
			local slots = find(r.Screen, "GunSlots")
			local plate = find(slots, "Slot2.Badge.Plate").ImageColor3 :: Color3
			t.expect(plate.R > 0.3).toBe(true)
			t.expect(find(slots, "Slot2.Square.Face.Flash").ImageTransparency < 0.9).toBe(true)
			t.expect(table.find(r.Sounds, "Error") ~= nil).toBe(true)
			step(r, 0.6)
			t.expect(hex(find(slots, "Slot2.Badge.Plate").ImageColor3)).toBe(PLATE)
			t.expect(find(slots, "Slot2.Square.Face.Flash").ImageTransparency).toBeCloseTo(1, 1e-3)
		end)

		t.it("runs the reload strip on the held card and sheens the Epic / Legendary faces (W4, W8)", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1))
			step(r, 1)
			local slots = find(r.Screen, "GunSlots")
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = r.T + 2
			step(r, 1)
			local fill = find(slots, "Slot1.Held.BandFill")
			t.expect(fill.ImageTransparency < 0.5).toBe(true)
			t.expect(r.Cards:Inspect().Reloading).toBe(true)
			r.Entry.Reloading = false
			step(r, 1.5)
			t.expect(fill.ImageTransparency).toBeCloseTo(1, 1e-3)
			-- a sheen crosses the held Epic card within 3 s
			local seen = false
			for _ = 1, 40 do
				step(r, 0.1)
				if find(slots, "Slot1.Held.Sheen").Visible then
					seen = true
					break
				end
			end
			t.expect(seen).toBe(true)
		end)
	end)

	t.describe("WeaponsFrameSettings: GameplayHUDNew.Trythis pill hints", function()
		t.it("pillRow: 120 Figma px pills (x31/26) or wider for long words, right-aligned, folded rows take no room", function()
			local rows = {
				{ Key = 20, Label = 58, On = true },
				{ Key = 70, Label = 100, On = true },
				{ Key = 20, Label = 60, On = false },
				{ Key = 18, Label = 45, On = true },
			}
			local out = Trythis.pillRow(rows, 720)
			t.expect(out[1].W).toBeCloseTo(120 * K, 1e-6)
			t.expect(out[2].W).toBeCloseTo((70 + 4 + 100 + 2 + 16) * K, 1e-6)
			t.expect(out[4].Centre + out[4].W / 2).toBeCloseTo(720, 1e-6)
			-- row 3 is off: row 2 ends a gap before row 4
			t.expect(out[2].Centre + out[2].W / 2).toBeCloseTo(out[4].Centre - out[4].W / 2 - 16 * K, 1e-6)
			t.expect(out[2].LabelX).toBeCloseTo(74 * K, 1e-6)
			t.expect(Trythis.textWidth("", 40)).toBe(0)
			t.expect(Trythis.textWidth("TAB", 40) > Trythis.textWidth("K", 40)).toBe(true)
		end)

		t.it("lays the keyboard row out in the live order, then folds and slides for a pad, and back", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1), { GrenadeCooldown = 10 })
			step(r, 0.5)
			local i = r.Hints:Inspect()
			t.expect(i.HintLook).toBe("Pills")
			t.expect(i.Keys.SettingsBtn.Text).toBe(keyText("Settings", "KeyboardMouse"))
			t.expect(i.Keys.BoardBtn.Text).toBe("TAB")
			t.expect(i.Keys.SettingsBtn.W).toBeCloseTo(120 * K, 0.06)
			t.expect(i.Keys.BoardBtn.W > 120 * K).toBe(true) -- TAB + Leaderboard need more
			-- left to right, 16 * K apart, the last one at the bar's right edge
			local x = {}
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				table.insert(x, button(r, name).Position.X.Scale)
			end
			t.expect(x[1] < x[2] and x[2] < x[3] and x[3] < x[4]).toBe(true)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(barW(r), 0.05)
			-- (H6) a pad: Leaderboard / Lobby fold, Settings shows its pad button (wider), both slide to the right edge
			step(r, 1.5, "Gamepad")
			i = r.Hints:Inspect()
			t.expect(i.Keys.BoardBtn.Folded and i.Keys.LobbyBtn.Folded).toBe(true)
			t.expect(i.Keys.SettingsBtn.Text).toBe(keyText("Settings", "Gamepad"))
			t.expect(i.Keys.GrenadeBtn.Text).toBe(keyText("SubWeapon", "Gamepad"))
			t.expect(i.Keys.SettingsBtn.W > 120 * K + 1).toBe(true) -- MENU is wider than K
			t.expect(rightEdge(r, "GrenadeBtn")).toBeCloseTo(barW(r), 0.5)
			t.expect(rightEdge(r, "SettingsBtn")).toBeCloseTo(barW(r) - i.Keys.GrenadeBtn.W - 16 * K, 0.5)
			step(r, 1.5, "KeyboardMouse")
			i = r.Hints:Inspect()
			t.expect(i.Keys.SettingsBtn.W).toBeCloseTo(120 * K, 0.06)
			t.expect(i.Keys.BoardBtn.Folded).toBe(false)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(barW(r), 0.5)
		end)

		t.it("refills G's letter from the bottom while the grenade recharges (H4)", function()
			local source = framesTemplate()
			if source == nil then
				t.expect("no Frames template").toBe("")
				return
			end
			local r = rig(source, entryOf(1), { GrenadeCooldown = 10 })
			step(r, 0.5)
			r.Entry.GrenadeLockedUntil = r.T + 5
			step(r, 0.1)
			local clip = find(r.Screen, "KeyBar.GrenadeBtn.Keycap.LightClip")
			t.expect(clip.Size.Y.Scale).toBeCloseTo(0.5, 0.03)
			t.expect(r.Hints:Inspect().Grenade.Cooling).toBe(true)
			step(r, 5.2)
			t.expect(clip.Size.Y.Scale).toBeCloseTo(1, 1e-3)
			t.expect(r.Hints:Inspect().Grenade.Cooling).toBe(false)
		end)
	end)

	t.describe("WeaponsFrameSettings: the name's gradient and the classic look", function()
		t.it("fitKeys squeezes the tier gradient into the words' span (GradientFit)", function()
			local base = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#f58f01")),
				ColorSequenceKeypoint.new(0.5, Color3.fromHex("#c58c3c")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#f58f01")),
			})
			local fitted = HudNew.fitKeys(base.Keypoints, 0.7, 0.3).Keypoints
			t.expect(#fitted).toBe(4)
			t.expect(fitted[2].Time).toBeCloseTo(0.7, 1e-4)
			t.expect(fitted[3].Time).toBeCloseTo(0.85, 1e-4)
			t.expect(hex(fitted[3].Value)).toBe("c58c3c")
			t.expect(fitted[4].Time).toBe(1)
			local whole = HudNew.fitKeys(base.Keypoints, 0, 1).Keypoints
			t.expect(#whole).toBe(3)
		end)

		t.it("the classic template (the rollback) still binds the classic cards and caps", function()
			local classic = classicTemplate()
			if classic == nil then
				t.expect("no classic template (Drafts.GameplayHUDScreen_FinalV2 or a FinalV2 live one)").toBe("")
				return
			end
			t.expect(find(classic, "Screen.GunSlots"):GetAttribute("CardLook")).toBeNil()
			t.expect(find(classic, "Screen.KeyBar"):GetAttribute("HintLook")).toBeNil()
			local r = rig(classic, entryOf(1), { GrenadeCooldown = 10 })
			step(r, 1)
			t.expect(r.Cards:Inspect().Look).toBe("Classic")
			t.expect(r.Hints:Inspect().HintLook).toBe("Caps")
			t.expect(find(r.Screen, "GunSlots.Slot1.Held.Frame") ~= nil).toBe(true)
			t.expect(hex(find(r.Screen, "GunSlots.Slot1.Badge.Gloss").ImageColor3)).toBe("ffffff")
		end)
	end)
end
