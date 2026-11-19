--!strict
--[[
	SplattedScreenV2 — the InkShot death screen (Figma "Splatoon UI" › InkShot › DeathScreen 1025:583), 2026-10-17.
	Plan: reference/deathscreen_inkshot/PLAN.md (every ★ pick); record: reference/deathscreen_inkshot/build/CHANGES.md.

	The dispatcher MatchHud.Screens.SplattedScreen binds it for a template whose gui attribute Layout is "InkShot";
	any other template (today's Deathscreen card, Group 310) binds SplattedScreenV1, today's binder, unchanged.
	Rollback = swap the template back (build/rollback.lua), no code change.

	Same API as V1 (new / Show / Update / Hide / IsShowing / GetTint / GetHeadline / SetHintKey / SetRespawnKey /
	TryRespawnNow / WantsCursor / Inspect / Step / Destroy) and the same host, plus an optional host.KillerHealth(id).

	Kept from V1 line for line (PLAN §3 K1-K18; the copied helpers below are V1's own code):
	  the killer's ink hitting the screen (splatHit), the border slamming in from x1.3 (splatFrame), 16 droplets
	  sticking to the glass, the 9 border drips dripping for real (dripCycle, falling drops in the card droplet's art),
	  the killer-ink paint (InkTint / NoTint), the card landing part by part (V1.cardMotion: splat 0.72 s, name 1.12 s,
	  SPLATTED BY 1.44 s, droplet 1.6 s, avatar 1.76 s), the card splat's droplets, the per-second number stamp, the
	  ready punch with green droplets, the "SpecialReady" cue, the Jump key cap, the 2 s pending re-arm, "Respawning"
	  once the respawn is under way, the headshot, the Goo style (MotionStyle = "Goo") and FullMotion.
	New (PLAN §6-§7, M2-M9; no new slime, D11):
	  * KillerGun (D4, D5): the killing item's picture (the LoadoutSelect's renders; a skinned gun as a 3D model via
	    LobbyController.WeaponModels.icon), swinging in from the right (0.9 s), kicking once, then a glint.
	  * WeaponLine: "Splatted by <weapon>" ("Splatted into the sea"), rising like V1's "Respawn" label (1.28 s).
	  * KillerHealth (D6-D8): the killer's live HP / MaxHP (host.KillerHealth), filling in once it lands, draining
	    behind a white ghost, red with a white pulse at 25 % or less; when the killer is splatted it empties, the
	    picture greys and the X (KillerDown) stamps.
	  * SpawnButton (D2, D3, D10): replaces the countdown well, "Respawn" and the invisible press area. Grey while
	    waiting, lime from the ready time (V1's punch, green droplets and cue, plus a shine every 2 s), the Jump key
	    cap on its left end, UiFx hover / press, "SPAWNING..." once asked. Its corner number (Seconds) counts to the
	    ready time in white, then the automatic spawn in lime (today's "Auto respawn in n" line moves into it).
	  * No Super Jump hint (D9): SetHintKey is kept and does nothing.
	(2026-10-18, user: "Remove the "Spawn" button within the Deathscreen that I made, and replace it with the "Spawn"
	button from the lobby") SPAWN is the lobby's button now (template SpawnButton.Blob, a copy of
	LobbyScreen.Screen.SpawnBtn): "Jelly" mode. Grey copies over its pictures (Blob.*.Grey) fade out at the ready time.
	Once it can be pressed it breathes, its bubbles float, its swirls drift and a shine (UiFx.Shine on Body's ShineMask)
	passes every 2 s; hovered, it grows, wobbles, pushes its bubbles out, turns its title yellow and drips its two lower
	drops; a press squishes it (0.93 -> 1.06 -> 1), sinks the key cap and splashes lime. That is the lobby's motion
	(LobbyScreen.Hud and Hud.Motion), copied in the Jelly section below. A SpawnButton with a Face (the Figma face,
	parked as Drafts.SplattedScreen_InkShotFigmaSpawn) still binds as before ("Face" mode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local V1 = require(script.Parent.SplattedScreenV1)
local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Easing = require(script.Parent.Parent.Parent.ViewModels.Easing)
local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

-- V1's pure functions (splatHit, splatFrame, dripCycle, dropFall, gooScale, cardMotion, readyTime, respawnNowState,
-- headlineFor …) are used as they are; the copied V1 helpers below call them through this name.
local DeathScreenModule = V1

export type FrameInfo = V1.FrameInfo
export type RespawnNowState = V1.RespawnNowState

-- (2026-10-17) the killer's live record, for the HP bar and the X
export type KillerHealth = { HP: number, MaxHP: number, Alive: boolean, Present: boolean }

export type Host = {
	LocalColor: () -> Color3,
	RequestRespawnNow: (() -> ())?,
	SetShown: ((shown: boolean, instant: boolean?) -> ())?,
	IsHudVisible: (() -> boolean)?,
	CanRespawn: (() -> boolean)?,
	KillerHealth: ((id: number) -> KillerHealth?)?, -- (2026-10-17) MatchHud: the Store entry of the killer
}

-- V1's DeathInfo plus the killer's id and the skin on the killing item (MatchHud.deathInfo fills them)
export type DeathInfo = {
	KillerName: string?,
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	SourceKind: string?,
	Color: Color3,
	RespawnAt: number?,
	ReadyAt: number?,
	DiedAt: number,
	KillerUserId: number?,
	KillerId: number?, -- (2026-10-17) the killer's combatant id (the HP bar)
	KillerSkin: string?, -- (2026-10-17) the skin on the slot that holds the killing item (the gun picture)
}

local COLOR = Theme.Color
local TIME = Theme.Time
local WHITE = Color3.new(1, 1, 1)
local DESIGN_W, DESIGN_H = 1920, 1080

-- V1's numbers for the copied helpers
local OFF_SCREEN = 2
local BASE_SHADE = 204 / 255
local FEATHER = 0.035
local GOO_FEATHER = 0.015
local DRIP_SPEED = 0.38
local DRIP_MIN_SPEED, DRIP_MAX_SPEED = 22, 90
local DRIP_MAX_STRETCH = 2.8
local DRIP_MAX_LENGTH = 540
local SPLAT_HIT_VALLEY = 0.217
local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = 0.1, 16
local SPLAT_CARD_DROPS_AT = 0.2
local READY_GREEN = Color3.fromRGB(88, 232, 110)
local READY_SOUND = "SpecialReady"
local PRESS_TIME = 0.3
local PENDING_TIMEOUT = 2
local RESPAWN_NOW: V1.RespawnNowRules = PlayerConfig.Respawn.RespawnNow

-- The InkShot card's roles (V1's SPLAT_PARTS / CARD_ROLES, plus the new parts) and their plan seconds (InkSplat
-- TimeScale), PLAN §5.1: V1's roles keep V1's times; the gun takes 0.225, the weapon line 0.32 (V1's "Respawn" rise),
-- the HP bar lands with the avatar (0.44), SPAWN takes the countdown well's slot (0.5, same landing).
local SPLAT_PARTS = { Splat = true, SplatOutline = true, LeftGloss = true, BottomGloss = true, TopGloss = true }
local CARD_ROLES = {
	KillerName = "Name",
	Droplet = "Droplet",
	SplattedBy = "Tag",
	AvatarWell = "Avatar",
	KillerGun = "Gun",
	WeaponLine = "Line",
	KillerHealth = "Health",
	SpawnButton = "Spawn",
}
local ENTER = { Gun = 0.225, Line = 0.32, Health = 0.44, Spawn = 0.5 }
local LINE_RISE, LINE_RISE_PX = 0.25, 21.8 -- plan s; design px (0.08 of today's 273 px card, as V1's label)
local GUN: InkSplat.Preset = { From = 0.72, Peak = 1.06, Hit = 0.09, Settle = 0.13, Turn = 14 } -- M2
local GUN_SLIDE = 150 -- design px, from the right
local GUN_SLIDE_TIME = 0.12 -- plan s
local GUN_KICK, GUN_KICK_TURN, GUN_KICK_TIME = 18, 7, 0.34 -- design px back, degrees muzzle up, real s
local GLINT_AFTER, GLINT_TIME = 0.05, 0.55 -- real s after the landing; the pass
local HEALTH_FILL_AFTER, HEALTH_FILL_TIME = 0.35, 0.5 -- real s after the bar starts landing
local HEALTH_DRAIN, HEALTH_GHOST = 0.35, 0.5
local HEALTH_LOW, HEALTH_PULSE_HZ, HEALTH_PULSE = 0.25, 1.6, 0.42
local DOWN_GREY, DOWN_STAMP_AFTER, DOWN_STAMP_SPEED = 0.25, 0.1, 2 -- the X stamps twice as fast as the ink kit
local DOWN_SHADE = Color3.fromRGB(110, 110, 122)
local READY_BLEND = 0.15 -- grey -> lime
local SHINE_AFTER, SHINE_EVERY, SHINE_PASS = 0.45, 2, 0.8 -- the lobby SPAWN shine (UiFx.Shine Sweep)
local KEYCAP_SPEED = 4 -- the key cap pops at real speed (the Dot preset x4)
local DIGIT_WHITE = Color3.new(1, 1, 1)
local DIGIT_LIME = Color3.fromRGB(201, 255, 59)
local LABEL_WAIT = 0.25 -- the waiting label's extra transparency (V1's WAITING_DIM)
local FACE_LIME = { Color3.fromRGB(225, 255, 152), Color3.fromRGB(175, 255, 0), Color3.fromRGB(114, 204, 0) }
local FACE_GREY = { Color3.fromRGB(232, 232, 236), Color3.fromRGB(190, 190, 196), Color3.fromRGB(140, 140, 148) }

-- (2026-10-18) the lobby SPAWN button's motion ("Jelly" mode), copied from LobbyController.Screens.LobbyScreen.Hud.Motion
-- and Hud's SPAWN step so the death screen doesn't depend on the lobby HUD. Real seconds; px are the lobby button's
-- design px (it is 350 px wide on a 1920 x 1080 screen), scaled with the button.
local JELLY_DESIGN_W = 350
local JELLY_HOVER_GROW = 0.06 -- hovered: x1.06
local JELLY_YELLOW = Color3.fromRGB(255, 226, 64) -- LobbyScreen.Hud.Yellow (the hovered title)
local JELLY_INK = Color3.fromRGB(128, 218, 19) -- LobbyScreen.Hud.Inks.Spawn (the press splash)
local JELLY_SHINE = table.freeze({ Period = 2, Sweep = 0.8, Easing = Enum.EasingStyle.Linear, Width = 0.2, Strength = 1, Rotation = 20 })
local JELLY_DROPS = 4 -- falling droplets drawn at once
local JELLY_WIDE_KEY = 1.9 -- the square key cap widens for a longer key ("SPACE")
local Jelly = {}
Jelly.Drip = table.freeze({
	Period = 1.4, -- s a cycle
	Stretch = 0.55, -- s down to x1.6 (the droplet lets go here)
	Snap = 0.62, -- s back up to x0.78
	Settle = 1.0, -- s the wobble has settled; it swells a little until the next cycle
	Delay = table.freeze({ [6] = 0.1, [5] = 0.8 } :: { [number]: number }), -- the left drop first
	Fall = 0.7, -- s a droplet is drawn
	Gravity = 1100, -- design px / s^2
	Speed = 30, -- design px / s when it lets go
	Length = 1.6, -- the stretched drop, in its own heights
})
local function jLerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function jOutCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function jOutQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function jInOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end
local function jOutBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
-- hover / gamepad selection: 0 .. ~1.1 (in with a little overshoot in 0.18 s, out in 0.15 s)
function Jelly.hover(hot: boolean, since: number, leftAt: number, now: number): number
	if hot then
		return jOutBack(math.clamp((now - since) / 0.18, 0, 1), 2.2)
	end
	local reached = jOutBack(math.clamp((leftAt - since) / 0.18, 0, 1), 2.2)
	return reached * (1 - jOutCubic(math.clamp((now - leftAt) / 0.15, 0, 1)))
end
-- a press: 0.93 -> 1.06 -> 1 in 0.26 s
function Jelly.press(age: number): number
	if age <= 0 or age >= 0.26 then
		return 1
	end
	if age < 0.05 then
		return jLerp(1, 0.93, jOutQuart(age / 0.05))
	elseif age < 0.12 then
		return jLerp(0.93, 1.06, jOutQuart((age - 0.05) / 0.07))
	end
	return jLerp(1.06, 1, jOutCubic((age - 0.12) / 0.14))
end
function Jelly.wobble(age: number, amount: number, freq: number, damp: number): number
	if age <= 0 then
		return 0
	end
	return amount * math.exp(-damp * age) * math.sin(2 * math.pi * freq * age)
end
-- a key cap held down: sinks in 0.04 s, comes back over 0.14 s
function Jelly.keySink(age: number): number
	if age < 0 or age >= 0.22 then
		return 0
	end
	if age < 0.08 then
		return 1
	end
	return 1 - (age - 0.08) / 0.14
end
function Jelly.dripCurve(c: number): (number, number)
	local d = Jelly.Drip
	if c < d.Stretch then
		local u = jInOutSine(c / d.Stretch)
		return 1 - 0.16 * u, 1 + 0.6 * u
	elseif c < d.Snap then
		local u = jOutQuart((c - d.Stretch) / (d.Snap - d.Stretch))
		return jLerp(0.84, 1.12, u), jLerp(1.6, 0.78, u)
	elseif c < d.Settle then
		local a = c - d.Snap
		local w = math.exp(-7 * a) * math.cos(2 * math.pi * 3 * a)
		return 1 + 0.12 * w, 1 - 0.22 * w
	end
	local u = (c - d.Settle) / (d.Period - d.Settle)
	return 1 + 0.02 * math.sin(math.pi * u), 1 + 0.05 * math.sin(math.pi * u)
end
-- a drop's squash `now`, for a hover that started at `hotSince` (and ended at `leftAt`, nil while still hot)
function Jelly.dripPose(bubble: number, hotSince: number?, leftAt: number?, now: number): (number?, number?)
	local delay = Jelly.Drip.Delay[bubble]
	if delay == nil or hotSince == nil then
		return nil, nil
	end
	local since = hotSince :: number
	local function at(t: number): (number, number)
		local a = t - since - delay
		if a < 0 then
			return 1, 1
		end
		return Jelly.dripCurve(a % Jelly.Drip.Period)
	end
	if leftAt == nil or now < leftAt then
		return at(now)
	end
	local u = jOutCubic(math.clamp((now - leftAt) / 0.3, 0, 1))
	if u >= 1 then
		return nil, nil
	end
	local sx, sy = at(leftAt)
	return jLerp(sx, 1, u), jLerp(sy, 1, u)
end
-- the droplets this drop has let go during that hover and that are still in the air (their ages)
function Jelly.dripFalls(bubble: number, hotSince: number?, leftAt: number?, now: number): { number }
	local out = {}
	local d = Jelly.Drip
	local delay = d.Delay[bubble]
	if delay == nil or hotSince == nil then
		return out
	end
	local since = hotSince :: number
	local stop = if leftAt ~= nil then math.min(now, leftAt) else now
	local n = math.max(0, math.floor((now - d.Fall - since - delay - d.Stretch) / d.Period))
	while true do
		local t0 = since + delay + n * d.Period + d.Stretch
		if t0 >= stop then
			break
		end
		if now - t0 < d.Fall and now >= t0 then
			table.insert(out, now - t0)
		end
		n += 1
	end
	return out
end
-- the falling droplet (design px below the stretched drop's tip, its alpha)
function Jelly.dripFall(age: number): (number, number)
	local d = Jelly.Drip
	return d.Speed * age + 0.5 * d.Gravity * age * age, 1 - math.clamp((age - 0.32) / 0.3, 0, 1)
end
-- idle: the jelly breathes (a 1.6 % squish every 2.2 s); its bubbles float on their own clocks
function Jelly.breathe(now: number): number
	return 0.016 * math.sin(2 * math.pi * now / 2.2)
end
function Jelly.bob(index: number, now: number): (number, number)
	local period = 1.7 + 0.27 * index
	local phase = index * 1.3
	return 1.2 * math.cos(2 * math.pi * now / (period * 1.3) + phase), 3.2 * math.sin(2 * math.pi * now / period + phase)
end
local HP_LIME = { Color3.fromRGB(218, 250, 25), Color3.fromRGB(106, 241, 5) }
local HP_RED = { Color3.fromRGB(255, 139, 122), Color3.fromRGB(255, 43, 43) }
local RUNTIME = "DeathRuntime" -- the attribute on everything this binder creates

-- The killing item's picture (the LoadoutSelect's: EquipViewV3.Images / PictureSize, 2026-10-17). Each render has its
-- own transparent margins: PICTURE_SIZE makes its content fill EquipViewV3's box for its kind (EV3_BOX); here it is
-- rescaled to this card's boxes (BOX, in KillerGun scale; guns aim up-right like the Figma blaster).
local IMAGES: { [string]: string } = {
	InkAK = "rbxassetid://111065336247886",
	InkBurstRifle = "rbxassetid://124722380147483",
	InkShotgun = "rbxassetid://130211859010797",
	InkSniper = "rbxassetid://93123389535738",
	InkPistol = "rbxassetid://107787265805588",
	InkGrenade = "rbxassetid://111038891178405",
	InkRPG = "rbxassetid://78019984292297",
	TidalSlam = "rbxassetid://124187274230405",
	InkTempest = "rbxassetid://117359846651815",
}
local PICTURE_SIZE: { [string]: Vector2 } = {
	InkAK = Vector2.new(1.259, 1.101),
	InkBurstRifle = Vector2.new(1.106, 0.968),
	InkShotgun = Vector2.new(1.211, 1.059),
	InkSniper = Vector2.new(1.27, 0.922),
	InkPistol = Vector2.new(0.829, 0.726),
	InkRPG = Vector2.new(1.264, 1.107),
	InkGrenade = Vector2.new(0.948, 0.83),
	TidalSlam = Vector2.new(0.864, 0.76),
	InkTempest = Vector2.new(0.923, 0.807),
}
-- white silhouettes of the renders for the glint (reference/deathscreen_inkshot/build/glints: each render's alpha in white)
local GLINTS: { [string]: string } = {
	InkAK = "rbxassetid://82982703161025",
	InkBurstRifle = "rbxassetid://107444224087284",
	InkShotgun = "rbxassetid://71169659075283",
	InkSniper = "rbxassetid://121108660403613",
	InkPistol = "rbxassetid://121538278476265",
	InkGrenade = "rbxassetid://137301127296157",
	InkRPG = "rbxassetid://123181570526982",
	TidalSlam = "rbxassetid://71135899141999",
	InkTempest = "rbxassetid://110998009395151",
}
local EV3_BOX: { [string]: Vector2 } = { Gun = Vector2.new(1.22, 0.7), Tall = Vector2.new(0.6, 0.8), Icon = Vector2.new(0.8, 0.76) }
local BOX: { [string]: { Size: Vector2, Rotation: number } } = {
	Gun = { Size = Vector2.new(1.0, 0.62), Rotation = -10 },
	Tall = { Size = Vector2.new(0.55, 0.74), Rotation = 8 },
	Icon = { Size = Vector2.new(0.8, 0.8), Rotation = 0 },
}

-- (V1's types for the copied drip helpers)
type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }

type Drip = {
	Image: ImageLabel,
	Ratio: UIAspectRatioConstraint?,
	RestRatio: number,
	RestSize: UDim2,
	Anchor: Vector2,
	Length: number,
	Speed: number,
	Start: number,
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number,
	RestPosition: UDim2,
	Grow: number?,
	Bulb: number,
	Key: number,
	Fall: ImageLabel?,
	FallRatio: UIAspectRatioConstraint?,
	FallAspect: number,
}

type EntrancePart = {
	Part: GuiObject,
	Role: string,
	Home: UDim2,
	HomeRotation: number,
	HomeSize: UDim2,
	Scale: UIScale?, -- nil: posed by Size (SpawnButton: UiFx owns its UIScale)
}

-- (2026-10-18) the lobby SPAWN button's parts (Jelly mode): a part's home size and place
type JellyPart = { Inst: GuiObject, Size: UDim2, Position: UDim2 }
type JellyView = {
	Blob: JellyPart,
	Body: ImageLabel?,
	Swirls: JellyPart?,
	Bubbles: { [number]: JellyPart },
	Greys: { ImageLabel }, -- the grey copies over the pictures (faded out once SPAWN can be pressed)
	Drops: { ImageLabel }, -- falling droplets (runtime)
	TitleScale: UIScale?,
	KeyHome: UDim2?,
	KeyHomeSize: UDim2?,
}

type View = {
	Gui: ScreenGui,
	Screen: GuiObject,
	Frame: GuiObject, -- the border (V1's name: the copied helpers read it)
	FloodScale: UIScale,
	Images: { ImageLabel },
	Drips: { Drip },
	Panels: { Frame },
	Feathers: { UIGradient },
	Fades: { [Instance]: number },
	Layout: string, -- "InkShot"
	BaseShade: number,
	Motion: string, -- "Splat" | "Goo"
	FullMotion: boolean,
	Hit: ImageLabel?,
	Fx: Frame?,
	Spray: InkSplat.Spray?,
	Launched: { [string]: boolean },
	-- the card
	Card: GuiObject,
	CardDesign: Vector2, -- the card's design px (attributes DesignW / DesignH), for px offsets in card scale
	CardAspect: number,
	SplatCentre: Vector2,
	Entrance: { EntrancePart },
	Splat: ImageLabel?,
	Tinted: { ImageLabel },
	Name: GuiObject?,
	Line: TextLabel?,
	Tag: GuiObject?,
	Photo: ImageLabel?,
	Glyph: GuiObject?,
	Down: GuiObject?, -- the HUD roster's "X" look (a FredokaOne TextLabel, red, dark outline)
	DownScale: UIScale?,
	Gun: GuiObject?,
	Render: ImageLabel?,
	Glint: ImageLabel?,
	GlintGradient: UIGradient?,
	Health: GuiObject?,
	Fill: GuiObject?,
	FillGradient: UIGradient?,
	FillHome: UDim2, -- the full fill (left edge kept: Figma partial bars are centre-anchored)
	Ghost: GuiObject?,
	Flash: GuiObject?,
	Button: GuiButton?,
	Face: GuiObject?,
	FaceGradient: UIGradient?,
	Shine: GuiObject?,
	ShineGradient: UIGradient?,
	ButtonLabel: GuiObject?,
	Seconds: TextLabel?,
	SecondsScale: UIScale?,
	KeyCap: GuiObject?,
	KeyText: TextLabel?,
	KeyScale: UIScale?,
	Jelly: JellyView?, -- (2026-10-18) the lobby SPAWN button; nil = the Figma face
}

export type Inspection = {
	Design: string,
	Layout: string?,
	Built: boolean,
	Flood: number,
	RespawnNow: RespawnNowState,
	Pending: boolean,
	Count: string,
	CountPhase: string, -- "Ready" (white, to the ready time) | "Auto" (lime, to the automatic spawn) | ""
	InkColor: Color3?,
	Visible: boolean,
	Drip: number?,
	ButtonText: string, -- "SPAWN" | "SPAWNING..."
	ButtonFace: string?, -- the face's middle colour as hex ("afff00" lime, "bebec4" grey)
	ReadyAt: number?,
	Avatar: string?,
	Entered: boolean?,
	Motion: string?,
	Hit: number?,
	Falling: number?,
	Droplets: number?,
	AutoText: string?, -- V1's "Auto respawn in n" words for the lime phase (RespawnGrace compatibility), else ""
	WeaponLine: string,
	Gun: { Item: string?, Kind: string?, Skin: string?, Model: boolean, Image: string },
	Health: { Shown: boolean, Fraction: number, Target: number, Low: boolean, Down: boolean, Present: boolean },
	KeyCap: boolean,
	Shine: boolean,
	-- (2026-10-18) the lobby SPAWN button: hovered, how grey (1 = all grey), droplets falling; nil = the Figma face
	Jelly: { Hover: boolean, Grey: number, Drops: number }?,
}

export type DeathScreen = {
	Design: string,
	Show: (self: DeathScreen, info: DeathInfo, now: number) -> (),
	Update: (self: DeathScreen, info: DeathInfo) -> (),
	Hide: (self: DeathScreen, instant: boolean?) -> (),
	IsShowing: (self: DeathScreen) -> boolean,
	GetTint: (self: DeathScreen) -> number,
	GetHeadline: (self: DeathScreen) -> string,
	SetHintKey: (self: DeathScreen, key: string) -> (),
	SetRespawnKey: (self: DeathScreen, key: string) -> (),
	TryRespawnNow: (self: DeathScreen, now: number?) -> boolean,
	WantsCursor: (self: DeathScreen) -> boolean,
	Inspect: (self: DeathScreen) -> Inspection,
	Step: (self: DeathScreen, frame: FrameInfo) -> (),
	Destroy: (self: DeathScreen) -> (),
	_host: Host,
	_source: () -> ScreenGui?,
	_view: View?,
	_warned: boolean,
	_shown: boolean,
	_connections: { RBXScriptConnection },
	_info: DeathInfo?,
	_headline: string,
	_line: string,
	_shownAt: number,
	_lastNow: number,
	_tint: number,
	_flood: number,
	_inkColor: Color3?,
	_countText: string,
	_countPhase: string,
	_countShown: boolean,
	_bumpAt: number,
	_pendingAt: number?,
	_pressedAt: number,
	_respawnState: RespawnNowState,
	_readyAt: number?,
	_respawning: boolean,
	_buttonText: string,
	_buttonFace: Color3?,
	_hintKey: string,
	_respawnKey: string,
	_promptShown: boolean,
	_autoText: string,
	_gun: { Item: string?, Kind: string?, Skin: string?, Model: boolean, Image: string },
	_glintAt: number?,
	_killerId: number?,
	_hp: number, -- the fraction drawn
	_hpFrom: number, -- the fraction a change started from
	_hpTarget: number,
	_hpAt: number, -- when that change started
	_hpGhostFrom: number,
	_hpGhostAt: number,
	_hpKnown: boolean,
	_hpPresent: boolean,
	_downAt: number?,
	_keyShown: boolean,
	_shine: boolean,
	_hoverHot: boolean, -- (2026-10-18) Jelly mode: the pointer / selection is on SPAWN
	_hoverSince: number,
	_hoverLeftAt: number?,
	_titleAt: number, -- when SPAWN's words last changed (the stamp)
	_splashedAt: number, -- the press that last splashed
	_grey: number,
	_jellyShine: any?, -- the UiFx.Shine on the jelly's Body
}

local DeathScreenV2 = {}
DeathScreenV2.Design = "V2"
DeathScreenV2.Layout = "InkShot"
DeathScreenV2.Images = IMAGES
DeathScreenV2.Glints = GLINTS

-- (2026-10-12) Reduced motion: Roblox's Reduce Motion setting, unless the screen's FullMotion attribute asks for all.
local function reducedFor(view: any): boolean
	return UiFx.IsReducedMotion() and not (view ~= nil and view.FullMotion == true)
end

-- The design this binder drives: a template marked Layout = "InkShot" with a SplatCard holding a SpawnButton.
function DeathScreenV2.supports(gui: ScreenGui?): boolean
	if gui == nil or gui:GetAttribute("Layout") ~= DeathScreenV2.Layout then
		return false
	end
	local screen = gui:FindFirstChild("Screen")
	local card = if screen ~= nil then screen:FindFirstChild("SplatCard", true) else nil
	return card ~= nil and card:FindFirstChild("SpawnButton") ~= nil
end

------------------------------------------------------------------------------------------------
-- Pure (spec'd): the corner number, the weapon line, the gun choice, the HP fraction
------------------------------------------------------------------------------------------------

-- The corner number at server time `serverNow` (D2 A): the seconds to the ready time (white, "Ready" phase), then the
-- seconds to the automatic spawn (lime, "Auto" phase, at least 1). Without a pending respawn: "" / "".
function DeathScreenV2.countFor(info: DeathInfo?, serverNow: number): (string, string)
	if info == nil then
		return "", ""
	end
	local readyAt = V1.readyTime(info :: any)
	if readyAt == nil then
		local target = info.DiedAt + PlayerConfig.Respawn.Time
		local left = target - serverNow
		return if left > 0 then tostring(math.ceil(left)) else "1", "Ready"
	end
	local toReady = readyAt - serverNow
	if toReady > 0 then
		return tostring(math.ceil(toReady)), "Ready"
	end
	local respawnAt = (info.RespawnAt :: number?) or readyAt
	return tostring(math.max(1, math.ceil(respawnAt - serverNow))), "Auto"
end

-- The line under the name: "Splatted by Ink Shotgun" / "Splatted into the sea" / "" (no killer).
function DeathScreenV2.lineFor(info: DeathInfo): string
	local _, weaponLine = V1.headlineFor(info :: any)
	if weaponLine == nil or weaponLine == "" then
		return ""
	end
	if info.SourceKind == "Environment" then
		return "Splatted into the sea"
	end
	return "Splatted by " .. weaponLine
end

-- The picture in the gun spot (D5 A): (item id, kind "Gun" | "Tall" | "Icon") or nil (no killer, the sea, a System
-- kill, an item with no picture and no model, e.g. Quick Melee).
function DeathScreenV2.gunFor(info: DeathInfo, hasModel: ((string) -> boolean)?): (string?, string?)
	if info.KillerName == nil or info.KillerName == "" then
		return nil, nil
	end
	local kind = info.SourceKind
	if kind == "Environment" or kind == "System" or kind == "EnemyInk" then
		return nil, nil
	end
	local special = info.SpecialId
	if special ~= nil and special ~= "" then
		if IMAGES[special] == nil then
			return nil, nil
		end
		return special, "Icon"
	end
	local item = if kind == "Bomb" then info.SubWeaponId else info.WeaponId
	if item == nil or item == "" then
		return nil, nil
	end
	if IMAGES[item] == nil and not (hasModel ~= nil and hasModel(item)) then
		return nil, nil
	end
	return item, if item == "InkGrenade" then "Tall" else "Gun"
end

-- The killer's health as a fraction (0..1) of their max (Store MaxHP defaults to 200); a splatted killer is 0.
function DeathScreenV2.healthFraction(health: KillerHealth?): number
	if health == nil then
		return 0
	end
	if not health.Alive then
		return 0
	end
	local max = if health.MaxHP > 0 then health.MaxHP else 200
	return math.clamp(health.HP / max, 0, 1)
end

