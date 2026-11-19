--!strict
-- Hud/SplattedScreenV2 — the InkShot death screen (2026-10-17; plan reference/deathscreen_inkshot/PLAN.md, record
-- reference/deathscreen_inkshot/build/CHANGES.md): Figma "Splatoon UI" › InkShot › DeathScreen (1025:583) bound by
-- MatchHud/Screens/SplattedScreenV2 through the SplattedScreen dispatcher, on DETACHED script-free copies driven with
-- a fixed clock (as Hud/SplattedScreen does for V1).
-- Checked: the dispatcher's choice; the template contract; the kept motion (the ink hit, the border slam, the drips,
-- the card landing part by part); the corner number (to the ready time in white, then the automatic spawn in lime,
-- never "GO"); SPAWN (grey while waiting, lime once ready, the key cap, the shine, one request per press, SPAWNING...);
-- the weapon line and the gun picture for every kind of splat; the killer's live HP bar (fill, drain, low, the X);
-- Update keeping the gun; the instant hide; clean-up.
-- (2026-10-18) SPAWN is the lobby's button (SpawnButton.Blob, Jelly mode): grey until ready, then lime; it breathes and
-- shines; hovered it grows, turns yellow and drips; a press squishes it. The Figma face, parked as
-- Drafts.SplattedScreen_InkShotFigmaSpawn, still binds (Face mode): one test.
-- (2026-10-21) DeathScreenFinal (Figma 1025:583 redrawn; plan reference/deathscreen_final/PLAN.md, contract
-- reference/deathscreen_final/build/CONTRACT.md, record reference/deathscreen_final/build/specs/CHANGES.md): the
-- template Drafts.SplattedScreen_Final (live as UI.SplattedScreen once swapped in: gui Spawn = "Final") binds V2's
-- Final mode: the card centred at the bottom without the killer's picture or HP bar; the flat SPAWN filling with lime
-- while it waits (D3), its key line under the word (D5); the new LOBBY (dimmed during the combat lock and refused there
-- with "IN COMBAT", nothing sent; once lit one host.RequestLeave, "LEAVING...", SPAWN dries away; gone after a SPAWN
-- press; hidden with LobbyAllowed = false; MatchHud's row text through SetLeave); the border's wave (M14: Border.Wave's
-- 252 strips, still with BorderWave = false, the Goo style or Reduce Motion) and the splat's wiggle (M13, from 1.64 s;
-- SplatWiggle = false keeps it still). The jelly SPAWN tests and the HP bar's (only that card has the bar) run on the
-- jelly template: live before the swap, Drafts.SplattedScreen_InkShotJelly after it (the rollback); the Figma face's
-- on Drafts.SplattedScreen_InkShotFigmaSpawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UIController = Controllers.UIController
local Screens = UIController.MatchHud.Screens
local Dispatcher = require(Screens.SplattedScreen)
local V2 = require(Screens.SplattedScreenV2)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local RULES = PlayerConfig.Respawn.RespawnNow
local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local WHITE = Color3.new(1, 1, 1)
local DIED = 1000 -- ServerTime of the splat
local DELAY = 5 -- the rotation modes' respawn timer (ready 5 s after the splat)
local GRACE = RULES.AutoGrace -- the automatic spawn comes this long after the ready time
local CARD_W = 582 -- (2026-10-21) the DeathScreenFinal card's design width (px)
local WIGGLE_FROM = 1.64 -- (2026-10-21, M13) real s after the splat: the splat has landed

local function drafts(): Instance?
	local folder = StarterGui:FindFirstChild("UI")
	return if folder ~= nil then folder:FindFirstChild("Drafts") else nil
end

local function draft(name: string): ScreenGui?
	local box = drafts()
	local found = if box ~= nil then box:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function live(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("SplattedScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- (2026-10-21) DeathScreenFinal: the live template once swapped in (gui Spawn = "Final"), else the draft.
local function final(): ScreenGui?
	local current = live()
	if current ~= nil and current:GetAttribute("Layout") == "InkShot" and current:GetAttribute("Spawn") == "Final" then
		return current
	end
	return draft("SplattedScreen_Final")
end

-- (2026-10-21) The 10-18 jelly SPAWN card (the rollback): parked as Drafts.SplattedScreen_InkShotJelly by the swap, the
-- live template before it.
local function jelly(): ScreenGui?
	local parked = draft("SplattedScreen_InkShotJelly")
	if parked ~= nil then
		return parked
	end
	local current = live()
	if current ~= nil and current:GetAttribute("Layout") == "InkShot" and current:GetAttribute("Spawn") ~= "Final" then
		return current
	end
	return nil
end

-- (2026-10-18) The 10-17 Figma face, parked.
local function figmaFace(): ScreenGui?
	return draft("SplattedScreen_InkShotFigmaSpawn")
end

-- Today's card (the rollback): parked after the swap, live before it.
local function previous(): ScreenGui?
	local parked = draft("SplattedScreen_Deathscreen")
	if parked ~= nil then
		return parked
	end
	local current = live()
	if current ~= nil and current:GetAttribute("Layout") ~= "InkShot" then
		return current
	end
	return nil
end

-- (2026-10-21) A detached copy of the DeathScreenFinal template with some gui attributes changed (the switches).
local function finalCopy(attributes: { [string]: any }): ScreenGui?
	local source = final()
	if source == nil then
		return nil
	end
	local copy = source:Clone()
	for key, value in attributes do
		copy:SetAttribute(key, value)
	end
	return copy
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function card(host: Instance): any
	local gui = host:FindFirstChild("SplattedScreen")
	return if gui ~= nil then gui:FindFirstChild("SplatCard", true) else nil
end

type Killer = { HP: number, MaxHP: number, Alive: boolean, Present: boolean }
type Log = {
	Requests: { number },
	Leaves: { number }, -- (2026-10-21) host.RequestLeave calls (LOBBY)
	LeaveOk: boolean, -- (2026-10-21) what host.RequestLeave answers (MatchHud: whether the request left)
	Shown: { string },
	CanRespawn: boolean,
	Killer: Killer?,
}
type RigOptions = { NoLeave: boolean? } -- (2026-10-21) a host without RequestLeave

local function rig(authoredOverride: ScreenGui?, options: RigOptions?): (any, Folder, Log)
	local host = Instance.new("Folder")
	host.Name = "SplattedScreenV2Spec"
	local authored = authoredOverride or final()
	local gui: ScreenGui? = if authored ~= nil then ScreenCloner.CloneScreen(authored, host, 22) else nil
	if gui ~= nil then
		gui.Name = "SplattedScreen"
	end
	local log: Log = {
		Requests = {},
		Leaves = {},
		LeaveOk = true,
		Shown = {},
		CanRespawn = true,
		Killer = { HP = 120, MaxHP = 200, Alive = true, Present = true },
	}
	local api = {
		LocalColor = function(): Color3
			return LIME
		end,
		RequestRespawnNow = function()
			table.insert(log.Requests, #log.Requests + 1)
		end,
		SetShown = function(shown: boolean, instant: boolean?)
			table.insert(log.Shown, if shown then "show" elseif instant then "hide:instant" else "hide")
			if gui ~= nil then
				gui.Enabled = shown
			end
		end,
		CanRespawn = function(): boolean
			return log.CanRespawn
		end,
		KillerHealth = function(id: number): Killer?
			return if id == 4 then log.Killer else nil
		end,
		-- (2026-10-21) MatchHud's LOBBY request (LobbyLeave:Press, then RequestLeaveMatch): true = it left
		RequestLeave = if options ~= nil and options.NoLeave == true
			then nil
			else function(): boolean
				table.insert(log.Leaves, #log.Leaves + 1)
				return log.LeaveOk
			end,
	}
	return Dispatcher.new(api :: any, function(): ScreenGui?
		return gui
	end), host, log
end

-- (2026-10-21) LobbyLockUntil / LobbyAllowed go in the overrides like the rest; a literal LobbyAllowed = false is set on
-- the result (false clears a field here).
local function info(overrides: { [string]: any }?): any
	local base = {
		KillerName = "Juno",
		WeaponId = "InkSniper",
		SourceKind = "Weapon",
		Color = MAGENTA,
		RespawnAt = DIED + DELAY + GRACE,
		ReadyAt = DIED + DELAY,
		DiedAt = DIED,
		KillerUserId = 156,
		KillerId = 4,
		KillerSkin = nil,
	}
	for key, value in overrides or {} do
		(base :: any)[key] = if value == false then nil else value
	end
	return base
end

-- (2026-10-21) A later death on the same screen, `offset` s after DIED: its splat, ready and respawn times move with it.
local function infoAt(offset: number, overrides: { [string]: any }?): any
	local later = info(overrides)
	later.DiedAt += offset
	later.ReadyAt += offset
	later.RespawnAt += offset
	return later
end

local function at(screen: any, now: number, server: number?)
	screen:Step({ Dt = 1 / 60, Now = now, ServerNow = DIED + (server or now), Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = nil })
end

-- Steps every 1/30 s from `from` to `to` (the clock the binder sees).
local function run(screen: any, from: number, to: number)
	local n = math.max(1, math.floor((to - from) * 30 + 0.5))
	for i = 0, n do
		at(screen, from + (to - from) * i / n)
	end
end

local function cleanup(screen: any, host: Folder)
	screen:Destroy()
	host:Destroy()
end

-- (2026-10-21) The LOBBY part of Final mode's Inspect.
local function lobbyOf(screen: any): any
	return screen:Inspect().Lobby or {}
end

local function upper(value: any): string
	return string.upper(tostring(value))
end

-- (2026-10-21) How far a card part sits from `home` along x, in card design px (the refusal shake).
local function offsetX(part: GuiObject, home: UDim2): number
	return (part.Position.X.Scale - home.X.Scale) * CARD_W + (part.Position.X.Offset - home.X.Offset)
end

-- (2026-10-21) A button that dried away: hidden, scaled to nothing, or nothing of it opaque any more.
local function gone(root: GuiObject): boolean
	if not root.Visible or root.Size.X.Scale < 1e-3 then
		return true
	end
	for _, child in root:GetChildren() do
		if child:IsA("UIScale") and child.Scale < 0.02 then
			return true
		end
	end
	local most = 0
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			local hidden = false
			local parent: Instance? = d
			while parent ~= nil and parent ~= root do
				if parent:IsA("GuiObject") and not parent.Visible then
					hidden = true
					break
				end
				parent = parent.Parent
			end
			if not hidden then
				if d:IsA("TextLabel") then
					most = math.max(most, 1 - d.TextTransparency)
				elseif d:IsA("ImageLabel") then
					most = math.max(most, 1 - d.ImageTransparency)
				elseif d:IsA("Frame") then
					most = math.max(most, 1 - d.BackgroundTransparency)
				end
			end
		end
	end
	return most < 0.05
end

-- (2026-10-21, M14) Strips along the four edges, away from the corners (the waves die into the corners).
local WAVE_SAMPLE = { "T20", "T35", "T50", "T65", "B20", "B35", "B50", "B65", "L08", "L15", "R08", "R15" }

local function stripSizes(gui: Instance?): { [string]: UDim2 }
	local wave = node(gui, "Screen.Border.Wave")
	local sizes: { [string]: UDim2 } = {}
	for _, name in WAVE_SAMPLE do
		local strip = if wave ~= nil then wave:FindFirstChild(name) else nil
		if strip ~= nil and strip:IsA("GuiObject") then
			sizes[name] = strip.Size
		end
	end
	return sizes
end

-- How many sampled strips changed size (by more than 0.05 design px) between two samples.
local function movedStrips(a: { [string]: UDim2 }, b: { [string]: UDim2 }): number
	local count = 0
	for name, size in a do
		local other = b[name]
		if other ~= nil then
			local d = math.abs(size.X.Scale - other.X.Scale) * 1920
				+ math.abs(size.X.Offset - other.X.Offset)
				+ math.abs(size.Y.Scale - other.Y.Scale) * 1080
				+ math.abs(size.Y.Offset - other.Y.Offset)
			if d > 0.05 then
				count += 1
			end
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("SplattedScreenV2 pure rules", function()
		t.it("the corner number counts to the ready time (white), then the automatic spawn (lime), never GO", function()
			local i = info()
			t.expect(table.pack(V2.countFor(i, DIED + 0.2))[1]).toBe("5")
			t.expect(table.pack(V2.countFor(i, DIED + 0.2))[2]).toBe("Ready")
			t.expect((V2.countFor(i, DIED + 3.5))).toBe("2")
			local text, phase = V2.countFor(i, DIED + DELAY + 0.01)
			t.expect(text).toBe(tostring(GRACE))
			t.expect(phase).toBe("Auto")
			local last, lastPhase = V2.countFor(i, DIED + DELAY + GRACE - 0.05)
			t.expect(last).toBe("1")
			t.expect(lastPhase).toBe("Auto")
			t.expect((V2.countFor(i, DIED + DELAY + GRACE + 1))).toBe("1") -- never "GO"
			-- without a ready time (bots, older servers) it counts to the automatic respawn
			local noReady = info({ ReadyAt = false })
			t.expect((V2.countFor(noReady, DIED + 1.5))).toBe(tostring(math.ceil(DELAY + GRACE - 1.5)))
			t.expect((V2.countFor(nil, DIED))).toBe("")
		end)

		t.it("names the weapon under the killer for every kind of splat", function()
			t.expect(V2.lineFor(info())).toBe("Splatted by Ink Sniper")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }))).toBe("Splatted by Ink Grenade")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Special", SpecialId = "InkTempest" }))).toBe("Splatted by Ink Tempest")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Environment" }))).toBe("Splatted into the sea")
			t.expect(V2.lineFor(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "Environment" }))).toBe("")
			t.expect(V2.lineFor(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "System" }))).toBe("")
		end)

		t.it("picks the gun picture: guns, the grenade, specials; nothing for the sea, no killer or no picture", function()
			local item, kind = V2.gunFor(info())
			t.expect(item).toBe("InkSniper")
			t.expect(kind).toBe("Gun")
			item, kind = V2.gunFor(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }))
			t.expect(item).toBe("InkGrenade")
			t.expect(kind).toBe("Tall")
			item, kind = V2.gunFor(info({ WeaponId = false, SourceKind = "Special", SpecialId = "TidalSlam" }))
			t.expect(item).toBe("TidalSlam")
			t.expect(kind).toBe("Icon")
			t.expect((V2.gunFor(info({ WeaponId = false, SourceKind = "Environment" })))).toBeNil()
			t.expect((V2.gunFor(info({ KillerName = false })))).toBeNil()
			t.expect((V2.gunFor(info({ WeaponId = "QuickMeleeSpec" }), function(): boolean
				return false
			end))).toBeNil()
			t.expect((V2.gunFor(info({ WeaponId = "FutureGunSpec" }), function(): boolean
				return true
			end))).toBe("FutureGunSpec")
		end)

		t.it("turns the killer's record into a health fraction", function()
			t.expect(V2.healthFraction({ HP = 50, MaxHP = 200, Alive = true, Present = true })).toBeCloseTo(0.25, 1e-6)
			t.expect(V2.healthFraction({ HP = 50, MaxHP = 0, Alive = true, Present = true })).toBeCloseTo(0.25, 1e-6)
			t.expect(V2.healthFraction({ HP = 150, MaxHP = 200, Alive = false, Present = true })).toBe(0)
			t.expect(V2.healthFraction(nil)).toBe(0)
		end)
	end)

	t.describe("SplattedScreen dispatcher", function()
		t.it("(2026-10-21) binds V2 for DeathScreenFinal (Final mode), the jelly card and the Figma face; V1 for the old card and Group 310", function()
			local finalGui = final()
			t.expect(finalGui).never.toBeNil()
			t.expect(Dispatcher.designOf(finalGui)).toBe("V2")
			local jellyGui = jelly()
			t.expect(jellyGui).never.toBeNil()
			t.expect(Dispatcher.designOf(jellyGui)).toBe("V2")
			local faceGui = figmaFace()
			if faceGui ~= nil then
				t.expect(Dispatcher.designOf(faceGui)).toBe("V2")
			end
			local old = previous()
			if old ~= nil then
				t.expect(Dispatcher.designOf(old)).toBe("V1")
			end
			local g310 = draft("SplattedScreen_Group310")
			if g310 ~= nil then
				t.expect(Dispatcher.designOf(g310)).toBe("V1")
			end
			local screen, host = rig()
			t.expect(screen.Design).toBe("V2")
			t.expect(screen:Inspect().Design).toBe("V2")
			t.expect(screen:Inspect().Mode).toBe("Final")
			cleanup(screen, host)
			-- the parked cards keep their own modes
			for _, other in { jellyGui, faceGui } do
				if other ~= nil then
					local parked, parkedHost = rig(other)
					t.expect(parked:Inspect().Design).toBe("V2")
					t.expect(parked:Inspect().Mode).never.toBe("Final")
					cleanup(parked, parkedHost)
				end
			end
			-- V1's pure functions still reach the specs through the dispatcher
			t.expect(Dispatcher.splatFrame(0)).toBeCloseTo(1.3, 1e-6)
			t.expect(type(Dispatcher.headlineFor)).toBe("function")
		end)
	end)

	t.describe("SplattedScreenV2 template", function()
		t.it("(2026-10-21) DeathScreenFinal: the switches, the border's 252 wave strips, the centred card, SPAWN + LOBBY, no picture or HP bar, centre anchors", function()
			local gui = final()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			t.expect(gui:GetAttribute("Layout")).toBe("InkShot")
			t.expect(gui:GetAttribute("Spawn")).toBe("Final")
			t.expect(gui:GetAttribute("Version")).toBe("DeathScreenFinal")
			t.expect(gui:GetAttribute("FullMotion")).toBe(true)
			t.expect(gui:GetAttribute("BorderWave")).toBe(true)
			t.expect(gui:GetAttribute("SplatWiggle")).toBe(true)
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui:GetAttribute("MotionStyle")).toBeNil() -- the Splat motion
			t.expect(string.find(tostring(gui:GetAttribute("FigmaNode")), "DeathScreenFinal (1025:583)", 1, true) ~= nil).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			local screen = node(gui, "Screen")
			local border = node(screen, "Border")
			t.expect(type(border:GetAttribute("BaseShade"))).toBe("number")
			local drips = node(border, "Drips")
			t.expect(drips).never.toBeNil()
			t.expect(#drips:GetChildren() >= 18).toBe(true)
			-- the 8 tiles stay (BorderWave = false brings them back), hidden while the strips draw the border
			local tiles = 0
			for r = 0, 2 do
				for c = 0, 2 do
					local tile = border:FindFirstChild("TileR" .. r .. "C" .. c)
					if tile ~= nil and tile:IsA("ImageLabel") then
						tiles += 1
						t.expect(tile.Visible).toBe(false)
						t.expect(tile:FindFirstChild("Shine")).never.toBeNil()
					end
				end
			end
			t.expect(tiles).toBe(8)
			-- M14: Border.Wave, 96 strips along the top and the bottom, 30 down each side, each a 20 px slice of its tile
			local wave = node(border, "Wave")
			t.expect(wave).never.toBeNil()
			if wave == nil then
				return
			end
			t.expect(wave:IsA("Frame")).toBe(true)
			t.expect(wave.Visible).toBe(true)
			t.expect(wave.ZIndex).toBe(0)
			for key, value in { Slice = 20, Reach = 240, Amp = 10, L1 = 760, T1 = 2.6, L2 = 430, T2 = 3.7, From = 0.62, In = 0.5, Strips = 252 } do
				t.expect(wave:GetAttribute(key)).toBe(value)
			end
			local edges = {
				{ Prefix = "T", Edge = "Top", Count = 96 },
				{ Prefix = "B", Edge = "Bottom", Count = 96 },
				{ Prefix = "L", Edge = "Left", Count = 30 },
				{ Prefix = "R", Edge = "Right", Count = 30 },
			}
			local problems: { string } = {}
			local strips = 0
			for _, edge in edges do
				for i = 1, edge.Count do
					local name = string.format("%s%02d", edge.Prefix, i)
					local strip = wave:FindFirstChild(name)
					if strip == nil or not strip:IsA("ImageLabel") then
						table.insert(problems, name .. ": missing")
						continue
					end
					strips += 1
					local across = edge.Prefix == "T" or edge.Prefix == "B" -- slices along x
					local start = if across then (i - 1) * 20 else 240 + (i - 1) * 20
					local tileName = if edge.Prefix == "T" then "TileR0C" .. start // 640
						elseif edge.Prefix == "B" then "TileR2C" .. start // 640
						elseif edge.Prefix == "L" then "TileR" .. start // 360 .. "C0"
						else "TileR" .. start // 360 .. "C2"
					local tile = border:FindFirstChild(tileName)
					local tileShine = if tile ~= nil then tile:FindFirstChild("Shine") else nil
					local shine = strip:FindFirstChild("Shine")
					local depth = strip:GetAttribute("Depth")
					local centre = if across then strip.Position.X.Scale * 1920 else strip.Position.Y.Scale * 1080
					local seam = if across then strip.Size.X.Offset else strip.Size.Y.Offset -- the slot + 1 px: no seams
					local why: { string } = {}
					if strip:GetAttribute("Edge") ~= edge.Edge then
						table.insert(why, "Edge")
					end
					if strip:GetAttribute("Index") ~= i then
						table.insert(why, "Index")
					end
					if strip:GetAttribute("Along") ~= start + 10 or math.abs(centre - (start + 10)) > 0.5 then
						table.insert(why, "Along")
					end
					if strip:GetAttribute("Tile") ~= tileName or tile == nil or strip.Image ~= (tile :: ImageLabel).Image then
						table.insert(why, "Tile")
					end
					if strip:GetAttribute("InkTint") ~= true then
						table.insert(why, "InkTint")
					end
					if type(depth) ~= "number" or depth <= 0 or depth > 240 then
						table.insert(why, "Depth")
					end
					if strip.ImageRectSize.X <= 0 or strip.ImageRectSize.Y <= 0 or seam ~= 1 then
						table.insert(why, "Slice")
					end
					if shine == nil or not shine:IsA("ImageLabel") or shine:GetAttribute("NoTint") ~= true then
						table.insert(why, "Shine")
					elseif tileShine == nil or shine.Image ~= (tileShine :: ImageLabel).Image or shine.ImageRectOffset ~= strip.ImageRectOffset or shine.ImageRectSize ~= strip.ImageRectSize then
						table.insert(why, "ShineSlice")
					end
					if #why > 0 then
						table.insert(problems, name .. ": " .. table.concat(why, ","))
					end
				end
			end
			t.expect(problems).toEqual({})
			t.expect(strips).toBe(252)
			t.expect(#wave:GetChildren()).toBe(252)
			-- the card: centred at the bottom (960.2, 834.1), 582 x 356
			local c = screen:FindFirstChild("SplatCard", true)
			t.expect(c).never.toBeNil()
			if c == nil then
				return
			end
			t.expect(c:GetAttribute("DesignW")).toBe(582)
			t.expect(c:GetAttribute("DesignH")).toBe(356)
			t.expect(math.abs(c.Position.X.Scale * 1920 - 960.2) < 1).toBe(true)
			t.expect(math.abs(c.Position.Y.Scale * 1080 - 834.1) < 1).toBe(true)
			t.expect(math.abs(c.Size.X.Scale * 1920 - 582) < 1).toBe(true)
			t.expect(math.abs(c.Size.Y.Scale * 1080 - 356) < 1).toBe(true)
			local missing: { string } = {}
			for _, path in {
				"Splat.Shine", "SplatOutline", "LeftGloss", "BottomGloss", "TopGloss", "Droplet.Shine", "SplattedBy.Pill.Label",
				"KillerGun.Render", "KillerGun.Glint", "KillerName.Text", "KillerName.Shadow", "WeaponLine",
				"SpawnButton.Face", "SpawnButton.Fill", "SpawnButton.Shine", "SpawnButton.Label.Text", "SpawnButton.Label.Shadow",
				"SpawnButton.Key", "SpawnButton.Seconds",
				"LobbyButton.Face", "LobbyButton.Shine", "LobbyButton.Label.Text", "LobbyButton.Label.Shadow", "LobbyButton.Key",
			} do
				if node(c, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
			-- gone as drawn (D7: the killer's picture and HP bar; D2 / D5: the jelly and its key cap)
			local extra: { string } = {}
			for _, path in {
				"AvatarWell", "KillerHealth", "SpawnButton.Blob", "SpawnButton.KeyCap",
				"LobbyButton.Blob", "LobbyButton.KeyCap", "LobbyButton.Fill", "LobbyButton.Seconds",
			} do
				if node(c, path) ~= nil then
					table.insert(extra, path)
				end
			end
			t.expect(extra).toEqual({})
			t.expect(screen:FindFirstChild("AvatarWell", true)).toBeNil()
			t.expect(screen:FindFirstChild("KillerHealth", true)).toBeNil()
			t.expect(screen:FindFirstChild("SuperJumpHint", true)).toBeNil()
			t.expect(c:FindFirstChild("Countdown")).toBeNil()
			t.expect(c:FindFirstChild("RespawnLabel")).toBeNil()
			t.expect(node(c, "Splat"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Droplet"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Splat.Shine"):GetAttribute("NoTint")).toBe(true)
			t.expect(node(c, "KillerGun.Glint"):FindFirstChildOfClass("UIGradient")).never.toBeNil()
			-- SPAWN (806.5, 962.2) and LOBBY (1112.5, 962.2), both 275 x 100 frame px (the card's top left is 669.2, 656.1)
			local left, top = c.Position.X.Scale * 1920 - 291, c.Position.Y.Scale * 1080 - 178
			for name, x in { SpawnButton = 806.5, LobbyButton = 1112.5 } do
				local button = node(c, name) :: GuiObject
				t.expect(button:IsA("GuiButton")).toBe(true)
				t.expect(math.abs(left + button.Position.X.Scale * 582 - x) < 1).toBe(true)
				t.expect(math.abs(top + button.Position.Y.Scale * 356 - 962.2) < 1).toBe(true)
				t.expect(math.abs(button.Size.X.Scale * 582 - 275) < 1).toBe(true)
				t.expect(math.abs(button.Size.Y.Scale * 356 - 100) < 1).toBe(true)
			end
			t.expect(node(c, "SpawnButton"):GetAttribute("Kind")).toBe("Spawn")
			t.expect(node(c, "LobbyButton"):GetAttribute("Kind")).toBe("Lobby")
			-- the faces: native rounded rectangles (r 0.19) with the drawn gradients; the lime fill and the shines hidden
			local function keys(gradient: UIGradient?): { string }
				local out: { string } = {}
				if gradient ~= nil then
					for _, keypoint in gradient.Color.Keypoints do
						table.insert(out, keypoint.Value:ToHex())
					end
				end
				return out
			end
			local spawnFace = node(c, "SpawnButton.Face") :: Frame
			local lobbyFace = node(c, "LobbyButton.Face") :: Frame
			t.expect(keys(spawnFace:FindFirstChildOfClass("UIGradient"))).toEqual({ "e1ff98", "afff00", "72cc00" })
			t.expect(keys(lobbyFace:FindFirstChildOfClass("UIGradient"))).toEqual({ "ffffff", "969696", "555555" })
			for _, face in { spawnFace, lobbyFace } do
				local corner = face:FindFirstChildOfClass("UICorner")
				t.expect(corner).never.toBeNil()
				t.expect(math.abs((corner :: UICorner).CornerRadius.Scale - 0.19) < 1e-3).toBe(true)
			end
			local fill = node(c, "SpawnButton.Fill") :: Frame
			t.expect(fill.Visible).toBe(false)
			t.expect(fill:FindFirstChildOfClass("UICorner")).never.toBeNil()
			t.expect(keys(fill:FindFirstChildOfClass("UIGradient"))).toEqual({ "e1ff98", "afff00", "72cc00" })
			t.expect(fill:FindFirstChildOfClass("UIStroke")).never.toBeNil()
			t.expect((node(c, "SpawnButton.Shine") :: GuiObject).Visible).toBe(false)
			t.expect((node(c, "LobbyButton.Shine") :: GuiObject).Visible).toBe(false)
			-- the words and the key lines (FredokaOne; the key lines' red-refusal outline starts off)
			t.expect((node(c, "SpawnButton.Label.Text") :: TextLabel).Text).toBe("SPAWN")
			t.expect((node(c, "LobbyButton.Label.Text") :: TextLabel).Text).toBe("LOBBY")
			t.expect((node(c, "SpawnButton.Key") :: TextLabel).Text).toBe("[SPACE]")
			t.expect((node(c, "LobbyButton.Key") :: TextLabel).Text).toBe("[L]")
			for _, path in { "SpawnButton.Label.Text", "LobbyButton.Label.Text", "SpawnButton.Key", "LobbyButton.Key", "SpawnButton.Seconds" } do
				local label = node(c, path) :: TextLabel
				t.expect(label:IsA("TextLabel")).toBe(true)
				t.expect(string.find(label.FontFace.Family, "FredokaOne", 1, true) ~= nil).toBe(true)
			end
			for _, path in { "SpawnButton.Key", "LobbyButton.Key" } do
				local stroke = (node(c, path) :: Instance):FindFirstChildOfClass("UIStroke")
				t.expect(stroke).never.toBeNil()
				t.expect((stroke :: UIStroke).Enabled).toBe(false)
			end
			-- the corner number hangs on SPAWN's top-right corner (between the two buttons)
			local seconds = node(c, "SpawnButton.Seconds") :: GuiObject
			t.expect(seconds.Position.X.Scale > 0.9).toBe(true)
			t.expect(seconds.Position.Y.Scale < 0.1).toBe(true)
			local off = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
		end)

		t.it("(2026-10-18; the rollback since 2026-10-21) the jelly card keeps every part its Jelly mode drives, no hint / countdown well / label, centre anchors", function()
			local gui = jelly()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			t.expect(gui:GetAttribute("Layout")).toBe("InkShot")
			t.expect(gui:GetAttribute("Spawn")).never.toBe("Final")
			t.expect(gui:GetAttribute("FullMotion")).toBe(true)
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			local screen = node(gui, "Screen")
			t.expect(node(screen, "Border.TileR0C0.Shine")).never.toBeNil()
			t.expect(node(screen, "Border.TileR2C2.Shine")).never.toBeNil()
			t.expect(node(screen, "Border.Wave")).toBeNil() -- (2026-10-21) the wave is DeathScreenFinal's
			t.expect(type(node(screen, "Border"):GetAttribute("BaseShade"))).toBe("number")
			local drips = node(screen, "Border.Drips")
			t.expect(drips).never.toBeNil()
			t.expect(#drips:GetChildren() >= 18).toBe(true)
			local c = screen:FindFirstChild("SplatCard", true)
			t.expect(c).never.toBeNil()
			t.expect(type(c:GetAttribute("DesignW"))).toBe("number")
			for _, path in {
				"Splat.Shine", "SplatOutline", "LeftGloss", "BottomGloss", "TopGloss", "Droplet.Shine",
				"SplattedBy", "AvatarWell.AvatarClip.Photo", "AvatarWell.AvatarClip.Glyph", "AvatarWell.KillerDown",
				"KillerGun.Render", "KillerGun.Glint", "KillerName.Text", "KillerName.Shadow", "WeaponLine",
				"KillerHealth.Track", "KillerHealth.Fill", "KillerHealth.Fill.Flash", "KillerHealth.Ghost",
				"SpawnButton.Blob.Body", "SpawnButton.Blob.Body.Grey", "SpawnButton.Blob.Rim.Grey", "SpawnButton.Blob.Bubble5.Grey",
				"SpawnButton.Label.Text", "SpawnButton.Seconds", "SpawnButton.KeyCap.Key",
			} do
				t.expect(node(c, path)).never.toBeNil()
			end
			t.expect(node(c, "SpawnButton"):IsA("GuiButton")).toBe(true)
			t.expect(node(c, "LobbyButton")).toBeNil() -- (2026-10-21) LOBBY is DeathScreenFinal's
			t.expect(node(c, "Splat"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Droplet"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Splat.Shine"):GetAttribute("NoTint")).toBe(true)
			t.expect(node(c, "KillerGun.Glint"):FindFirstChildOfClass("UIGradient")).never.toBeNil()
			t.expect(type(node(c, "SpawnButton.Blob.Body"):GetAttribute("ShineMask"))).toBe("string") -- (2026-10-18) the lobby's shine mask
			t.expect(node(c, "SpawnButton.Face")).toBeNil() -- the Figma face is parked
			t.expect(node(c, "KillerHealth.Fill"):FindFirstChildOfClass("UIGradient")).never.toBeNil()
			t.expect(screen:FindFirstChild("SuperJumpHint", true)).toBeNil()
			t.expect(c:FindFirstChild("Countdown")).toBeNil()
			t.expect(c:FindFirstChild("RespawnLabel")).toBeNil()
			local off = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
		end)
	end)

	t.describe("SplattedScreenV2 screen", function()
		t.it("(2026-10-21) Final: today's motion on the new card (the ink hit, the slam, the paint on the strips, the drips, the card landing home), no picture or HP bar", function()
			local copy = finalCopy({ SplatWiggle = false }) -- the splat at rest, so every part lands exactly home
			t.expect(copy).never.toBeNil()
			if copy == nil then
				return
			end
			local screen, host, log = rig(copy)
			screen:Show(info(), 0)
			at(screen, InkSplat.scaled(0.05))
			local view = screen:Inspect()
			t.expect(view.Mode).toBe("Final")
			t.expect(view.Visible).toBe(true)
			t.expect(view.Motion).toBe("Splat")
			t.expect((view.Hit :: number) > 0.9).toBe(true)
			t.expect(view.Flood > 1).toBe(true)
			t.expect(log.Shown[1]).toBe("show")
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			-- the killer's ink on the border's strips (their Shine stays white); the strips draw it, not the tiles
			for _, name in { "T01", "T50", "B33", "L10", "R30" } do
				local strip = node(gui, "Screen.Border.Wave." .. name) :: ImageLabel
				t.expect(strip.ImageColor3).toBe(MAGENTA)
				t.expect((node(strip, "Shine") :: ImageLabel).ImageColor3).toBe(WHITE)
			end
			t.expect((node(gui, "Screen.Border.Wave") :: GuiObject).Visible).toBe(true)
			t.expect((node(gui, "Screen.Border.TileR0C0") :: GuiObject).Visible).toBe(false)
			local c = card(host)
			t.expect(c.Visible).toBe(false) -- the card lands from 0.72 s
			t.expect((node(c, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "Droplet") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "KillerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "KillerName.Shadow") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "WeaponLine") :: TextLabel).Text).toBe("Splatted by Ink Sniper")
			t.expect(view.Gun.Item).toBe("InkSniper")
			t.expect((node(c, "KillerGun.Render") :: ImageLabel).Image).toBe(V2.Images.InkSniper)
			t.expect(view.Avatar).toBeNil() -- D7: no headshot
			t.expect(view.Health.Shown).toBe(false) -- D7: no HP bar
			-- the drips drip and the card comes home part by part (by 4.6 s)
			local falls = 0
			for i = 0, 130 do
				at(screen, 0.3 + i / 30)
				falls = math.max(falls, screen:Inspect().Falling :: number)
			end
			t.expect(falls > 0).toBe(true)
			t.expect(screen:Inspect().Flood).toBe(1)
			t.expect(screen:Inspect().Entered).toBe(true)
			t.expect(c.Visible).toBe(true)
			local authored = (final() :: ScreenGui):FindFirstChild("SplatCard", true)
			for _, name in { "Splat", "SplatOutline", "KillerName", "SplattedBy", "KillerGun", "WeaponLine", "SpawnButton", "LobbyButton" } do
				local part = node(c, name) :: GuiObject
				local home = node(authored, name) :: GuiObject
				t.expect(math.abs(part.Position.X.Scale - home.Position.X.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Position.Y.Scale - home.Position.Y.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Rotation - home.Rotation) < 0.05).toBe(true)
				t.expect(math.abs(part.Size.X.Scale - home.Size.X.Scale) < 1e-3).toBe(true)
			end
			cleanup(screen, host)
			copy:Destroy()
		end)

		t.it("(2026-10-21) Final: SPAWN fills with lime while it waits (0 at the splat, 1 at the ready time) from the face's left edge, then lime, the punch, the lime count, one request per press", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			at(screen, 0)
			t.expect(screen:Inspect().SpawnFill).toBeCloseTo(0, 0.01)
			run(screen, 0, 2.5)
			local view = screen:Inspect()
			t.expect(view.SpawnFill).toBeCloseTo(0.5, 0.02)
			t.expect(view.RespawnNow).toBe("Waiting")
			t.expect(view.ButtonText).toBe("SPAWN")
			t.expect(view.Count).toBe("3")
			t.expect(view.CountPhase).toBe("Ready")
			-- D3: dark lime while it waits, not the 10-17 grey
			t.expect(view.ButtonFace).never.toBe("bebec4")
			t.expect(view.ButtonFace).never.toBe("afff00")
			local dark = Color3.fromHex(view.ButtonFace)
			t.expect(dark.G < 0.6 and dark.G > dark.R and dark.B < 0.1).toBe(true)
			t.expect(screen:TryRespawnNow(2.5)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			local c = card(host)
			local button = node(c, "SpawnButton") :: GuiButton
			local face = node(c, "SpawnButton.Face") :: GuiObject
			local fill = node(c, "SpawnButton.Fill") :: GuiObject
			t.expect(button.Active).toBe(false)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).Text).toBe("3")
			-- the fill grows from the face's left edge in step with the time since the splat
			run(screen, 2.5, 3.5)
			t.expect(screen:Inspect().SpawnFill).toBeCloseTo(0.7, 0.02)
			t.expect(fill.Visible).toBe(true)
			local faceLeft = face.Position.X.Scale - face.Size.X.Scale / 2
			local fillLeft = fill.Position.X.Scale - fill.Size.X.Scale / 2
			t.expect(math.abs(fillLeft - faceLeft) < 0.01).toBe(true)
			t.expect(fill.Size.X.Scale).toBeCloseTo(0.7 * face.Size.X.Scale, 0.03)
			local width = fill.Size.X.Scale
			run(screen, 3.5, 4.5)
			t.expect(fill.Size.X.Scale > width + 0.1).toBe(true)
			t.expect(math.abs((fill.Position.X.Scale - fill.Size.X.Scale / 2) - faceLeft) < 0.01).toBe(true)
			-- the ready time: full, lime, the lime count of the automatic spawn
			run(screen, 4.5, DELAY + 0.3)
			view = screen:Inspect()
			t.expect(view.SpawnFill).toBeCloseTo(1, 1e-3)
			t.expect(fill.Visible == false or fill.Size.X.Scale > 0.99 * face.Size.X.Scale).toBe(true)
			t.expect(view.RespawnNow).toBe("Ready")
			t.expect(view.ButtonFace).toBe("afff00")
			t.expect(view.Count).toBe(tostring(GRACE))
			t.expect(view.CountPhase).toBe("Auto")
			t.expect(view.AutoText).toBe("Auto respawn in " .. tostring(GRACE))
			t.expect(view.ReadyAt).never.toBeNil()
			t.expect(button.Active).toBe(true)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).TextColor3).never.toBe(WHITE)
			-- the shine passes within its 2 s cycle
			local shone = false
			for i = 0, 70 do
				at(screen, DELAY + 0.3 + i / 30)
				shone = shone or screen:Inspect().Shine
			end
			t.expect(shone).toBe(true)
			-- one request per press; SPAWNING... while it is pending
			local now = DELAY + 2.8
			t.expect(screen:TryRespawnNow(now)).toBe(true)
			t.expect(screen:TryRespawnNow(now + 0.5)).toBe(false)
			at(screen, now + 0.1)
			t.expect(#log.Requests).toBe(1)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			cleanup(screen, host)
		end)

		t.it("(2026-10-21) Final: the key lines under the words: [SPACE] (or the rebound / pad key) for SPAWN, [L] / [Y] for LOBBY, none on touch", function()
			local screen, host = rig()
			-- MatchHud writes the keys on its first frame, before any death
			screen:SetRespawnKey("ENTER")
			screen:SetLobbyKey("Y")
			screen:Show(info(), 0)
			run(screen, 0, 3)
			local c = card(host)
			local spawnKey = node(c, "SpawnButton.Key") :: TextLabel
			local lobbyKey = node(c, "LobbyButton.Key") :: TextLabel
			t.expect(screen:Inspect().SpawnKey).toBe("[ENTER]")
			t.expect(lobbyOf(screen).Key).toBe("[Y]")
			t.expect(spawnKey.Text).toBe("[ENTER]")
			t.expect(lobbyKey.Text).toBe("[Y]")
			screen:SetRespawnKey("SPACE")
			screen:SetLobbyKey("L")
			at(screen, 3.05)
			t.expect(screen:Inspect().SpawnKey).toBe("[SPACE]")
			t.expect(spawnKey.Text).toBe("[SPACE]")
			t.expect(spawnKey.Visible).toBe(true)
			t.expect(lobbyOf(screen).Key).toBe("[L]")
			t.expect(lobbyKey.Text).toBe("[L]")
			t.expect(lobbyKey.Visible).toBe(true)
			local waiting = spawnKey.TextTransparency
			-- touch: no key lines
			screen:SetRespawnKey("")
			screen:SetLobbyKey("")
			at(screen, 3.1)
			t.expect(screen:Inspect().SpawnKey).toBe("")
			t.expect(lobbyOf(screen).Key).toBe("")
			t.expect(spawnKey.Visible == false or spawnKey.Text == "").toBe(true)
			t.expect(lobbyKey.Visible == false or lobbyKey.Text == "").toBe(true)
			-- a pad: the pad's buttons; once ready the line reads at full strength (60 % while it waits) and no key cap
			screen:SetRespawnKey("A")
			screen:SetLobbyKey("Y")
			run(screen, 3.1, DELAY + 0.5)
			t.expect(screen:Inspect().SpawnKey).toBe("[A]")
			t.expect(lobbyOf(screen).Key).toBe("[Y]")
			t.expect(spawnKey.Text).toBe("[A]")
			t.expect(spawnKey.Visible).toBe(true)
			t.expect(spawnKey.TextTransparency < waiting).toBe(true)
			t.expect(screen:Inspect().KeyCap).toBe(false)
			cleanup(screen, host)
		end)

		t.it("(2026-10-21) Final: LOBBY waits out the combat lock dimmed (Locked), lights up at LobbyLockUntil; no lock, or one before the splat, lands lit", function()
			local screen, host = rig()
			screen:Show(info({ LobbyLockUntil = DIED + DELAY }), 0)
			run(screen, 0, 3)
			local view = lobbyOf(screen)
			t.expect(view.State).toBe("Locked")
			t.expect(view.LockedUntil).toBe(DIED + DELAY)
			local c = card(host)
			local gradient = node(c, "LobbyButton.Face"):FindFirstChildOfClass("UIGradient") :: UIGradient
			local word = node(c, "LobbyButton.Label.Text") :: TextLabel
			local lockedFace = gradient.Color.Keypoints[2].Value
			local lockedWord = word.TextTransparency
			local lockedTint = word.TextColor3
			run(screen, 3, DELAY - 0.1)
			t.expect(lobbyOf(screen).State).toBe("Locked")
			run(screen, DELAY - 0.1, DELAY + 0.6)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			t.expect(lobbyOf(screen).Key).toBe("[L]")
			local litFace = gradient.Color.Keypoints[2].Value
			t.expect(litFace.R > lockedFace.R + 0.1).toBe(true) -- the face at 62 % while locked
			t.expect(word.TextTransparency < lockedWord - 0.05 or word.TextColor3.R > lockedTint.R + 0.05).toBe(true) -- the word at 60 %
			cleanup(screen, host)
			-- no lock (a matchmade server, a sea splat): lit at once
			local open, openHost = rig()
			open:Show(info(), 0)
			run(open, 0, 3)
			t.expect(lobbyOf(open).State).toBe("Lit")
			-- a lock that ended before the splat: lit too
			open:Show(infoAt(10, { LobbyLockUntil = DIED + 9 }), 10)
			run(open, 10, 13)
			t.expect(lobbyOf(open).State).toBe("Lit")
			cleanup(open, openHost)
		end)

		t.it("(2026-10-21) Final: a LOBBY press during the lock is refused: false, a shake, IN COMBAT in red for 2 s, nothing sent", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = V2 :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local screen, host, log = rig()
				screen:Show(info({ LobbyLockUntil = DIED + DELAY }), 0)
				run(screen, 0, 3)
				local c = card(host)
				local button = node(c, "LobbyButton") :: GuiObject
				local key = node(c, "LobbyButton.Key") :: TextLabel
				local home = button.Position
				t.expect(screen:TryLeave(3)).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				local most = 0
				for k = 1, 9 do
					at(screen, 3 + k / 30)
					most = math.max(most, math.abs(offsetX(button, home)))
				end
				t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT")
				t.expect(upper(key.Text)).toBe("IN COMBAT")
				t.expect(key.Visible).toBe(true)
				t.expect(key.TextColor3.R > 0.9 and key.TextColor3.G < 0.5).toBe(true) -- #FF5A5A
				t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(true) -- its dark outline
				t.expect(most > 1).toBe(true) -- the shake (±6 px)
				run(screen, 3.3, 3.8)
				t.expect(math.abs(offsetX(button, home)) < 0.25).toBe(true) -- home again after 0.3 s
				t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT") -- for 2 s
				-- pressed again while locked: refused again, still nothing sent
				t.expect(screen:TryLeave(4)).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				-- the line goes back to the key 2 s after the last refusal; the lock ended at 5 s
				run(screen, 4, 6.4)
				t.expect(lobbyOf(screen).State).toBe("Lit")
				t.expect(lobbyOf(screen).Key).toBe("[L]")
				t.expect(key.Text).toBe("[L]")
				t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				cleanup(screen, host)
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
		end)

		t.it("(2026-10-21) Final: a LOBBY press once lit sends one RequestLeave, reads LEAVING..., and SPAWN dries away", function()
			local screen, host, log = rig()
			screen:Show(info({ LobbyLockUntil = DIED + DELAY }), 0)
			run(screen, 0, DELAY + 0.5)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			local now = DELAY + 0.5
			t.expect(screen:TryLeave(now)).toBe(true)
			t.expect(#log.Leaves).toBe(1)
			at(screen, now + 0.05)
			local view = lobbyOf(screen)
			t.expect(view.State).toBe("Leaving")
			t.expect(upper(view.Text)).toBe("LEAVING...")
			local c = card(host)
			t.expect(upper((node(c, "LobbyButton.Label.Text") :: TextLabel).Text)).toBe("LEAVING...")
			-- one request: more presses do nothing
			t.expect(screen:TryLeave(now + 0.2)).toBe(false)
			t.expect(#log.Leaves).toBe(1)
			-- SPAWN and its number dry away: no respawn press any more
			run(screen, now + 0.05, now + 1.5)
			t.expect(screen:TryRespawnNow(now + 1.5)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			t.expect(gone(node(c, "SpawnButton") :: GuiObject)).toBe(true)
			t.expect(lobbyOf(screen).State).toBe("Leaving")
			cleanup(screen, host)
		end)

		t.it("(2026-10-21) Final: a host that turns the leave down (RequestLeave false) or has no RequestLeave: refused with Can't now, SPAWN stays", function()
			local screen, host, log = rig()
			log.LeaveOk = false
			screen:Show(info(), 0)
			run(screen, 0, 3)
			t.expect(screen:TryLeave(3)).toBe(false)
			t.expect(#log.Leaves).toBe(1)
			at(screen, 3.05)
			t.expect(lobbyOf(screen).State).toBe("Refused")
			t.expect(upper(lobbyOf(screen).Key)).toBe("CAN'T NOW")
			run(screen, 3.05, DELAY + 0.5)
			t.expect(screen:TryRespawnNow(DELAY + 0.5)).toBe(true) -- SPAWN is still there
			cleanup(screen, host)
			local bare, bareHost, bareLog = rig(nil, { NoLeave = true })
			bare:Show(info(), 0)
			run(bare, 0, 3)
			t.expect(bare:TryLeave(3)).toBe(false)
			at(bare, 3.05)
			t.expect(lobbyOf(bare).State).toBe("Refused")
			t.expect(upper(lobbyOf(bare).Key)).toBe("CAN'T NOW")
			t.expect(#bareLog.Leaves).toBe(0)
			cleanup(bare, bareHost)
		end)

		t.it("(2026-10-21) Final: SetLeave shows MatchHud's row on LOBBY: busy reads LEAVING..., refused shows the reason in red, Idle / nothing is the normal look", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			run(screen, 0, 3)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			local key = node(card(host), "LobbyButton.Key") :: TextLabel
			screen:SetLeave("Leaving...", "busy")
			at(screen, 3.05)
			t.expect(lobbyOf(screen).State).toBe("Leaving")
			t.expect(upper(lobbyOf(screen).Text)).toBe("LEAVING...")
			screen:SetLeave("In combat", "refused") -- the server still refused (its lock)
			at(screen, 3.1)
			t.expect(lobbyOf(screen).State).toBe("Refused")
			t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT")
			t.expect(key.TextColor3.R > 0.9 and key.TextColor3.G < 0.5).toBe(true)
			screen:SetLeave("Wait a sec", "refused") -- past the remote's rate limit
			at(screen, 3.15)
			t.expect(upper(lobbyOf(screen).Key)).toBe("WAIT A SEC")
			-- the row back to idle (MatchHud passes LobbyLeave.label every frame): the normal look again
			for i = 0, 90 do
				screen:SetLeave("Lobby", "Idle")
				at(screen, 3.2 + i / 30)
			end
			t.expect(lobbyOf(screen).State).toBe("Lit")
			t.expect(lobbyOf(screen).Key).toBe("[L]")
			screen:SetLeave(nil, nil)
			at(screen, 6.3)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			t.expect(upper(lobbyOf(screen).Text)).toBe("LOBBY")
			cleanup(screen, host)
		end)

		t.it("(2026-10-21) Final: a SPAWN press takes LOBBY away (Gone); so does the timer's cover; LOBBY does nothing then", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			run(screen, 0, DELAY + 0.5)
			t.expect(screen:TryRespawnNow(DELAY + 0.5)).toBe(true)
			run(screen, DELAY + 0.5, DELAY + 1.5)
			t.expect(lobbyOf(screen).State).toBe("Gone")
			t.expect(screen:TryLeave(DELAY + 1.5)).toBe(false)
			t.expect(#log.Leaves).toBe(0)
			t.expect(#log.Requests).toBe(1)
			cleanup(screen, host)
			-- the respawn transition under way (CanRespawn false): no leave
			local covered, coveredHost, coveredLog = rig()
			covered:Show(info(), 0)
			run(covered, 0, DELAY + 0.5)
			coveredLog.CanRespawn = false
			at(covered, DELAY + 0.6)
			t.expect(covered:TryLeave(DELAY + 0.7)).toBe(false)
			t.expect(#coveredLog.Leaves).toBe(0)
			cleanup(covered, coveredHost)
		end)

		t.it("(2026-10-21) Final: LobbyAllowed = false hides LOBBY (no way out from here); the next death shows it again", function()
			local screen, host, log = rig()
			local i = info()
			i.LobbyAllowed = false
			screen:Show(i, 0)
			run(screen, 0, 3)
			local button = node(card(host), "LobbyButton") :: GuiObject
			t.expect(lobbyOf(screen).State).toBe("Hidden")
			t.expect(button.Visible).toBe(false)
			t.expect(screen:TryLeave(3)).toBe(false)
			t.expect(#log.Leaves).toBe(0)
			run(screen, 3, DELAY + 0.5)
			t.expect(screen:TryRespawnNow(DELAY + 0.5)).toBe(true) -- SPAWN works as ever
			screen:Show(infoAt(20), 20)
			run(screen, 20, 23)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			t.expect(button.Visible).toBe(true)
			cleanup(screen, host)
		end)

		t.it("(2026-10-21) Final: the border ripples from 0.62 s (strip sizes change between frames); still with BorderWave = false (the tiles back), the Goo style or Reduce Motion", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			run(screen, 0, 0.3)
			t.expect(screen:Inspect().Wave.Running).toBe(false) -- the slam first
			run(screen, 0.3, 2)
			local gui = host:FindFirstChild("SplattedScreen")
			local before = stripSizes(gui)
			run(screen, 2, 2.35)
			local wave = screen:Inspect().Wave
			t.expect(wave.Running).toBe(true)
			t.expect(wave.Strips).toBe(252)
			t.expect(wave.Amp > 0).toBe(true)
			t.expect(movedStrips(before, stripSizes(gui)) >= 8).toBe(true)
			cleanup(screen, host)
			-- the switch: BorderWave = false shows the 8 tiles and hides the strips
			local flat = finalCopy({ BorderWave = false }) :: ScreenGui
			local flatScreen, flatHost = rig(flat)
			flatScreen:Show(info(), 0)
			run(flatScreen, 0, 2.35)
			local flatGui = flatHost:FindFirstChild("SplattedScreen")
			t.expect(flatScreen:Inspect().Wave.Running).toBe(false)
			t.expect((node(flatGui, "Screen.Border.Wave") :: GuiObject).Visible).toBe(false)
			for _, name in { "TileR0C0", "TileR0C1", "TileR0C2", "TileR1C0", "TileR1C2", "TileR2C0", "TileR2C1", "TileR2C2" } do
				t.expect((node(flatGui, "Screen.Border." .. name) :: GuiObject).Visible).toBe(true)
			end
			cleanup(flatScreen, flatHost)
			flat:Destroy()
			-- the Goo style: the strips stay still
			local goo = finalCopy({ MotionStyle = "Goo" }) :: ScreenGui
			local gooScreen, gooHost = rig(goo)
			gooScreen:Show(info(), 0)
			run(gooScreen, 0, 2)
			local gooGui = gooHost:FindFirstChild("SplattedScreen")
			local gooBefore = stripSizes(gooGui)
			run(gooScreen, 2, 2.35)
			t.expect(gooScreen:Inspect().Motion).toBe("Goo")
			t.expect(gooScreen:Inspect().Wave.Running).toBe(false)
			t.expect(movedStrips(gooBefore, stripSizes(gooGui))).toBe(0)
			cleanup(gooScreen, gooHost)
			goo:Destroy()
			-- Roblox's Reduce Motion with FullMotion off: still
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				local calm = finalCopy({ FullMotion = false }) :: ScreenGui
				local calmScreen, calmHost = rig(calm)
				calmScreen:Show(info(), 0)
				run(calmScreen, 0, 2)
				local calmGui = calmHost:FindFirstChild("SplattedScreen")
				local calmBefore = stripSizes(calmGui)
				run(calmScreen, 2, 2.35)
				t.expect(calmScreen:Inspect().Wave.Running).toBe(false)
				t.expect(movedStrips(calmBefore, stripSizes(calmGui))).toBe(0)
				cleanup(calmScreen, calmHost)
				calm:Destroy()
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("(2026-10-21) Final: the splat wiggles like jelly from 1.64 s (x and y in opposite phase), its texts stay still; SplatWiggle = false keeps it still", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			run(screen, 0, WIGGLE_FROM - 0.1)
			t.expect(screen:Inspect().Wiggle.Running).toBe(false)
			local c = card(host)
			local authored = (final() :: ScreenGui):FindFirstChild("SplatCard", true)
			local splat = node(c, "Splat") :: GuiObject
			local home = (node(authored, "Splat") :: GuiObject).Size
			run(screen, WIGGLE_FROM - 0.1, 2.4)
			t.expect(screen:Inspect().Wiggle.Running).toBe(true)
			local sizes: { [number]: boolean } = {}
			local distinct, opposite, most = 0, true, 0
			for k = 0, 12 do
				at(screen, 2.4 + k * 0.05)
				local sx, sy = splat.Size.X.Scale / home.X.Scale, splat.Size.Y.Scale / home.Y.Scale
				most = math.max(most, math.abs(sx - 1), math.abs(sy - 1))
				if math.abs(sx - 1) > 0.002 and math.abs(sy - 1) > 0.002 and (sx - 1) * (sy - 1) > 0 then
					opposite = false
				end
				local bucket = math.floor(sx * 1e4 + 0.5)
				if not sizes[bucket] then
					sizes[bucket] = true
					distinct += 1
				end
				-- the texts on it stay where they are, so they stay readable
				for _, name in { "KillerName", "WeaponLine", "SplattedBy" } do
					local part = node(c, name) :: GuiObject
					local partHome = node(authored, name) :: GuiObject
					t.expect(math.abs(part.Position.X.Scale - partHome.Position.X.Scale) < 1e-3).toBe(true)
					t.expect(math.abs(part.Position.Y.Scale - partHome.Position.Y.Scale) < 1e-3).toBe(true)
					t.expect(math.abs(part.Size.X.Scale - partHome.Size.X.Scale) < 1e-3).toBe(true)
				end
			end
			t.expect(distinct > 3).toBe(true)
			t.expect(opposite).toBe(true)
			t.expect(most > 0.005 and most < 0.12).toBe(true) -- ±3.4 % (an impact ±9 %)
			cleanup(screen, host)
			-- the switch: SplatWiggle = false
			local still = finalCopy({ SplatWiggle = false }) :: ScreenGui
			local stillScreen, stillHost = rig(still)
			stillScreen:Show(info(), 0)
			run(stillScreen, 0, 2.6)
			t.expect(stillScreen:Inspect().Wiggle.Running).toBe(false)
			local stillSplat = node(card(stillHost), "Splat") :: GuiObject
			t.expect(math.abs(stillSplat.Size.X.Scale - home.X.Scale) < 1e-4).toBe(true)
			t.expect(math.abs(stillSplat.Size.Y.Scale - home.Y.Scale) < 1e-4).toBe(true)
			cleanup(stillScreen, stillHost)
			still:Destroy()
		end)

		t.it("(2026-10-21) the new calls do nothing on the jelly card and the Figma face (no LOBBY there)", function()
			for _, template in { jelly(), figmaFace() } do
				if template == nil then
					continue
				end
				local screen, host, log = rig(template)
				screen:SetLobbyKey("L")
				screen:Show(info(), 0)
				run(screen, 0, DELAY + 0.5)
				screen:SetLeave("Leaving...", "busy")
				screen:SetLobbyKey("Y")
				at(screen, DELAY + 0.6)
				t.expect(screen:TryLeave(DELAY + 0.6)).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				t.expect(screen:TryRespawnNow(DELAY + 0.7)).toBe(true) -- SPAWN as before
				cleanup(screen, host)
			end
		end)

		t.it("SPAWN waits in grey with the number, turns lime with the key cap and the lime count, one request per press (the jelly card)", function()
			local template = jelly()
			t.expect(template).never.toBeNil()
			if template == nil then
				return
			end
			local screen, host, log = rig(template)
			screen:Show(info(), 0)
			run(screen, 0, 2.6)
			local view = screen:Inspect()
			t.expect(view.RespawnNow).toBe("Waiting")
			t.expect(view.ButtonText).toBe("SPAWN")
			t.expect(view.ButtonFace).toBe("bebec4")
			t.expect(view.Count).toBe("3")
			t.expect(view.CountPhase).toBe("Ready")
			t.expect(view.KeyCap).toBe(false)
			t.expect(screen:TryRespawnNow(2.6)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			local c = card(host)
			t.expect((node(c, "SpawnButton") :: GuiButton).Active).toBe(false)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).Text).toBe("3")
			-- the ready time: lime, the key cap, the lime count of the automatic spawn
			run(screen, 2.6, DELAY + 0.3)
			view = screen:Inspect()
			t.expect(view.RespawnNow).toBe("Ready")
			t.expect(view.ButtonFace).toBe("afff00")
			t.expect(view.KeyCap).toBe(true)
			t.expect(view.Count).toBe(tostring(GRACE))
			t.expect(view.CountPhase).toBe("Auto")
			t.expect(view.AutoText).toBe("Auto respawn in " .. tostring(GRACE))
			t.expect(view.ReadyAt).never.toBeNil()
			t.expect((node(c, "SpawnButton") :: GuiButton).Active).toBe(true)
			t.expect((node(c, "SpawnButton.KeyCap") :: GuiObject).Visible).toBe(true)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).TextColor3).never.toBe(WHITE)
			-- the shine passes within its 2 s cycle
			local shone = false
			for i = 0, 70 do
				at(screen, DELAY + 0.3 + i / 30)
				shone = shone or screen:Inspect().Shine
			end
			t.expect(shone).toBe(true)
			-- one request per press; SPAWNING... while it is pending
			local now = DELAY + 2.8
			t.expect(screen:TryRespawnNow(now)).toBe(true)
			t.expect(screen:TryRespawnNow(now + 0.5)).toBe(false)
			at(screen, now + 0.1)
			t.expect(#log.Requests).toBe(1)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			at(screen, now + 0.3) -- (2026-10-18) the lobby key cap sinks under the press (0.22 s), then goes
			t.expect(screen:Inspect().KeyCap).toBe(false)
			cleanup(screen, host)
		end)

		t.it("(2026-10-18) SPAWN is the lobby's button: grey until ready, then lime; breathes and shines; hovered it grows, turns yellow and drips; a press squishes it (the jelly card)", function()
			local template = jelly()
			t.expect(template).never.toBeNil()
			if template == nil then
				return
			end
			local screen, host, log = rig(template)
			screen:Show(info(), 0)
			local c = card(host)
			local button = node(c, "SpawnButton") :: GuiButton
			local blob = node(c, "SpawnButton.Blob") :: GuiObject
			local grey = node(c, "SpawnButton.Blob.Body.Grey") :: ImageLabel
			t.expect(blob).never.toBeNil()
			t.expect(grey).never.toBeNil()
			if blob == nil or grey == nil then
				cleanup(screen, host)
				return
			end
			-- waiting: all grey and still
			run(screen, 0, 3.2)
			local view = screen:Inspect()
			t.expect(view.Jelly).never.toBeNil()
			t.expect(view.Jelly.Grey).toBe(1)
			t.expect(grey.ImageTransparency).toBe(0)
			t.expect(view.Shine).toBe(false)
			local rest = blob.Size
			at(screen, 3.5)
			t.expect(blob.Size).toBe(rest)
			-- the ready time: the grey goes, it breathes, the shine runs, nothing drips without a hover
			run(screen, 3.5, DELAY + 0.4)
			view = screen:Inspect()
			t.expect(view.Jelly.Grey).toBe(0)
			t.expect(grey.ImageTransparency).toBe(1)
			t.expect(view.Shine).toBe(true)
			local sizes: { [number]: boolean } = {}
			local count = 0
			for i = 0, 20 do
				at(screen, DELAY + 0.4 + i * 0.1)
				local x = blob.Size.X.Scale
				if not sizes[x] then
					sizes[x] = true
					count += 1
				end
				t.expect(screen:Inspect().Jelly.Drops).toBe(0)
			end
			t.expect(count > 3).toBe(true)
			-- hovered (as UiFx's StateChanged sets it): bigger, a yellow title, the two lower drops drip
			local base = button.Size.X.Scale
			screen._hoverHot = true
			screen._hoverSince = DELAY + 2.4
			screen._hoverLeftAt = nil
			local dripped = 0
			for i = 0, 60 do
				at(screen, DELAY + 2.4 + i / 30)
				dripped = math.max(dripped, screen:Inspect().Jelly.Drops)
			end
			t.expect(button.Size.X.Scale > base * 1.03).toBe(true)
			t.expect((node(c, "SpawnButton.Label.Text") :: TextLabel).TextColor3).never.toBe(WHITE)
			t.expect(dripped > 0).toBe(true)
			-- a press: a squish, SPAWNING..., one request, the key cap sinks then goes, the shine stops
			local now = DELAY + 4.5
			local before = button.Size.X.Scale
			t.expect(screen:TryRespawnNow(now)).toBe(true)
			at(screen, now + 0.05)
			t.expect(button.Size.X.Scale < before).toBe(true)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			t.expect(screen:Inspect().KeyCap).toBe(true)
			at(screen, now + 0.3)
			t.expect(screen:Inspect().KeyCap).toBe(false)
			t.expect(screen:Inspect().Shine).toBe(false)
			t.expect(#log.Requests).toBe(1)
			cleanup(screen, host)
		end)

		t.it("(2026-10-18) the parked Figma face (Drafts.SplattedScreen_InkShotFigmaSpawn) still binds: its gradient goes grey to lime", function()
			local parked = figmaFace()
			t.expect(parked).never.toBeNil()
			if parked == nil then
				return
			end
			local screen, host = rig(parked)
			screen:Show(info(), 0)
			local c = card(host)
			local gradient = node(c, "SpawnButton.Face"):FindFirstChildOfClass("UIGradient") :: UIGradient
			run(screen, 0, 3)
			t.expect(screen:Inspect().Jelly).toBeNil()
			t.expect(screen:Inspect().ButtonFace).toBe("bebec4")
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe("bebec4")
			run(screen, 3, DELAY + 0.5)
			t.expect(screen:Inspect().ButtonFace).toBe("afff00")
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe("afff00")
			t.expect(screen:TryRespawnNow(DELAY + 0.6)).toBe(true)
			cleanup(screen, host)
		end)

		t.it("says SPAWNING... and takes no press once the respawn transition runs (CanRespawn false)", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			run(screen, 0, DELAY + 0.5)
			log.CanRespawn = false
			at(screen, DELAY + 0.6)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			t.expect(screen:TryRespawnNow(DELAY + 0.7)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			cleanup(screen, host)
		end)

		t.it("keeps today's motion: the ink hit, the border slam, the paint, the drips, the card landing (the jelly card)", function()
			local template = jelly()
			t.expect(template).never.toBeNil()
			if template == nil then
				return
			end
			local screen, host, log = rig(template)
			screen:Show(info(), 0)
			at(screen, InkSplat.scaled(0.05))
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Motion).toBe("Splat")
			t.expect((view.Hit :: number) > 0.9).toBe(true)
			t.expect(view.Flood > 1).toBe(true)
			t.expect(log.Shown[1]).toBe("show")
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			local tile = node(gui, "Screen.Border.TileR0C0") :: ImageLabel
			t.expect(tile.ImageColor3).toBe(MAGENTA)
			t.expect((node(tile, "Shine") :: ImageLabel).ImageColor3).toBe(WHITE)
			local c = card(host)
			t.expect(c.Visible).toBe(false) -- the card lands from 0.72 s
			t.expect((node(c, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "Droplet") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "KillerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "KillerName.Shadow") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "WeaponLine") :: TextLabel).Text).toBe("Splatted by Ink Sniper")
			t.expect((node(c, "AvatarWell.AvatarClip.Photo") :: ImageLabel).Image).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect(view.Gun.Item).toBe("InkSniper")
			t.expect(view.Gun.Model).toBe(false)
			t.expect((node(c, "KillerGun.Render") :: ImageLabel).Image).toBe(V2.Images.InkSniper)
			-- the drips drip and the card comes home part by part (by 4.5 s)
			local falls = 0
			for i = 0, 130 do
				at(screen, 0.3 + i / 30)
				falls = math.max(falls, screen:Inspect().Falling :: number)
			end
			t.expect(falls > 0).toBe(true)
			t.expect(screen:Inspect().Flood).toBe(1)
			t.expect(screen:Inspect().Entered).toBe(true)
			t.expect(c.Visible).toBe(true)
			local authored = template:FindFirstChild("SplatCard", true)
			for _, name in { "Splat", "KillerName", "SplattedBy", "AvatarWell", "KillerGun", "WeaponLine", "KillerHealth", "SpawnButton" } do
				local part = node(c, name) :: GuiObject
				local home = node(authored, name) :: GuiObject
				t.expect(math.abs(part.Position.X.Scale - home.Position.X.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Position.Y.Scale - home.Position.Y.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Rotation - home.Rotation) < 0.05).toBe(true)
				t.expect(math.abs(part.Size.X.Scale - home.Size.X.Scale) < 1e-3).toBe(true)
			end
			cleanup(screen, host)
		end)

		t.it("follows the killer's health live: it fills, drains behind a ghost, turns red when low, empties with the X (the jelly card)", function()
			local template = jelly()
			t.expect(template).never.toBeNil()
			if template == nil then
				return
			end
			local screen, host, log = rig(template)
			screen:Show(info(), 0)
			run(screen, 0, 3.4)
			local health = screen:Inspect().Health
			t.expect(health.Shown).toBe(true)
			t.expect(health.Fraction).toBeCloseTo(0.6, 0.01)
			t.expect(health.Low).toBe(false)
			local c = card(host)
			local fill = node(c, "KillerHealth.Fill") :: Frame
			local track = node(c, "KillerHealth.Track") :: Frame
			-- the fill starts at the track's left edge
			local trackLeft = track.Position.X.Scale - track.Size.X.Scale * 0.5
			local fillLeft = fill.Position.X.Scale - fill.Size.X.Scale * 0.5
			t.expect(math.abs(trackLeft - fillLeft) < 0.02).toBe(true)
			-- a hit: low (15 %) and red, with the white ghost right after
			log.Killer = { HP = 30, MaxHP = 200, Alive = true, Present = true }
			at(screen, 3.45)
			at(screen, 3.55) -- the fill has started draining: the white ghost shows what was lost
			t.expect((node(c, "KillerHealth.Ghost") :: GuiObject).Visible).toBe(true)
			run(screen, 3.45, 4.2)
			health = screen:Inspect().Health
			t.expect(health.Fraction).toBeCloseTo(0.15, 0.01)
			t.expect(health.Low).toBe(true)
			local gradient = (node(c, "KillerHealth.Fill") :: Frame):FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(gradient.Color.Keypoints[#gradient.Color.Keypoints].Value.R > 0.9).toBe(true) -- red
			-- splatted while you watch: empty, greyed picture, the X
			log.Killer = { HP = 0, MaxHP = 200, Alive = false, Present = true }
			run(screen, 4.2, 5.2)
			health = screen:Inspect().Health
			t.expect(health.Down).toBe(true)
			t.expect(health.Fraction).toBe(0)
			t.expect((node(c, "AvatarWell.KillerDown") :: GuiObject).Visible).toBe(true)
			t.expect((node(c, "AvatarWell.AvatarClip.Photo") :: ImageLabel).ImageColor3).never.toBe(WHITE)
			-- a killer who left: the bar goes
			log.Killer = { HP = 0, MaxHP = 200, Alive = false, Present = false }
			at(screen, 5.3)
			t.expect(screen:Inspect().Health.Shown).toBe(false)
			cleanup(screen, host)
		end)

		for _, case in { { Name = "DeathScreenFinal", Get = final }, { Name = "the jelly card", Get = jelly } } do
			t.it("shows the right picture and words for a grenade, a special, a skin, the sea and no killer (" .. case.Name .. ")", function()
				local template = case.Get()
				t.expect(template).never.toBeNil()
				if template == nil then
					return
				end
				local screen, host = rig(template)
				local c = card(host)
				local hasBar = node(c, "KillerHealth") ~= nil -- (2026-10-21) only the jelly card has the HP bar and the picture
				screen:Show(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }), 0)
				at(screen, 1)
				local view = screen:Inspect()
				t.expect(view.Gun.Item).toBe("InkGrenade")
				t.expect(view.Gun.Kind).toBe("Tall")
				t.expect(view.WeaponLine).toBe("Splatted by Ink Grenade")
				screen:Show(info({ WeaponId = false, SourceKind = "Special", SpecialId = "InkTempest" }), 10)
				at(screen, 11)
				t.expect(screen:Inspect().Gun.Item).toBe("InkTempest")
				t.expect(screen:Inspect().Gun.Kind).toBe("Icon")
				-- a skinned gun is drawn as a 3D model in the render box
				screen:Show(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin" }), 20)
				at(screen, 21)
				t.expect(screen:Inspect().Gun.Model).toBe(true)
				t.expect((node(c, "KillerGun.Render") :: ImageLabel).Image).toBe("")
				-- the sea, credited: no gun, "Splatted into the sea" (and the killer's bar on the jelly card)
				screen:Show(info({ WeaponId = false, SourceKind = "Environment" }), 30)
				at(screen, 31)
				view = screen:Inspect()
				t.expect(view.Gun.Item).toBeNil()
				t.expect((node(c, "KillerGun") :: GuiObject).Visible).toBe(false)
				t.expect(view.WeaponLine).toBe("Splatted into the sea")
				t.expect(view.Health.Shown).toBe(hasBar)
				-- nobody: "The sea", no line, no bar (the person icon on the jelly card)
				screen:Show(info({ KillerName = false, KillerId = false, KillerUserId = false, WeaponId = false, SourceKind = "Environment" }), 40)
				at(screen, 41)
				view = screen:Inspect()
				t.expect(screen:GetHeadline()).toBe("The sea")
				t.expect((node(c, "WeaponLine") :: TextLabel).Visible).toBe(false)
				t.expect(view.Health.Shown).toBe(false)
				if hasBar then
					t.expect((node(c, "AvatarWell.AvatarClip.Glyph") :: GuiObject).Visible).toBe(true)
				end
				-- an admin kill: "Splatted!" without SPLATTED BY
				screen:Show(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "System" }), 50)
				at(screen, 51)
				t.expect(screen:GetHeadline()).toBe("Splatted!")
				t.expect((node(c, "SplattedBy") :: GuiObject).Visible).toBe(false)
				cleanup(screen, host)
			end)

			t.it("Update keeps the gun (and the HP bar); Hide(true) hides at once; Destroy leaves no runtime part (" .. case.Name .. ")", function()
				local template = case.Get()
				t.expect(template).never.toBeNil()
				if template == nil then
					return
				end
				local screen, host, log = rig(template)
				screen:Show(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin" }), 0)
				run(screen, 0, 3.2)
				local c = card(host)
				local hasBar = node(c, "KillerHealth") ~= nil
				local render = node(c, "KillerGun.Render") :: ImageLabel
				local icon = render:FindFirstChildWhichIsA("ViewportFrame")
				screen:Update(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin", RespawnAt = DIED + 11 }))
				at(screen, 3.3)
				t.expect(render:FindFirstChildWhichIsA("ViewportFrame")).toBe(icon)
				if hasBar then
					t.expect(screen:Inspect().Health.Fraction).toBeCloseTo(0.6, 0.01)
				end
				screen:Hide(true)
				t.expect(log.Shown[#log.Shown]).toBe("hide:instant")
				t.expect((host:FindFirstChild("SplattedScreen") :: ScreenGui).Enabled).toBe(false)
				t.expect(screen:IsShowing()).toBe(false)
				local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
				screen:Destroy()
				local left = {}
				for _, d in gui:GetDescendants() do
					if d:GetAttribute("DeathRuntime") == true or d.Name == "LobbyIcon" then
						table.insert(left, d:GetFullName())
					end
				end
				t.expect(left).toEqual({})
				host:Destroy()
			end)
		end

		t.it("plays in full with Roblox's Reduce Motion on (FullMotion) -- the wave too -- and the Goo style still binds", function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				local screen, host = rig()
				screen:Show(info(), 0)
				at(screen, InkSplat.scaled(0.05))
				t.expect((screen:Inspect().Hit :: number) > 0.9).toBe(true)
				run(screen, InkSplat.scaled(0.05), 2) -- (2026-10-21) FullMotion keeps the border's wave
				t.expect(screen:Inspect().Wave.Running).toBe(true)
				cleanup(screen, host)
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
			local copy = finalCopy({ MotionStyle = "Goo" }) :: ScreenGui
			local goo, gooHost = rig(copy)
			goo:Show(info(), 0)
			at(goo, 0.05)
			t.expect(goo:Inspect().Motion).toBe("Goo")
			t.expect(goo:Inspect().Flood < 1).toBe(true)
			run(goo, 0.05, 3)
			t.expect(goo:Inspect().Flood > 0.9).toBe(true)
			t.expect(goo:Inspect().Wiggle.Running).toBe(false) -- (2026-10-21) no wiggle in the Goo style
			cleanup(goo, gooHost)
			copy:Destroy()
		end)
	end)
end
