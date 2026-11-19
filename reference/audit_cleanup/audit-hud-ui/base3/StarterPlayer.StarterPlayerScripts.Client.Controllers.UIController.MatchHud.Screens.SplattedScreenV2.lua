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
	(2026-10-21) DeathScreenFinal (Figma 1025:583 redrawn; plan reference/deathscreen_final/PLAN.md, contract
	reference/deathscreen_final/build/CONTRACT.md, record build/binder/CHANGES.md): "Final" mode, picked by a
	SplatCard.LobbyButton (a SpawnButton.Blob still means Jelly, anything else Face). The card sits in the bottom centre
	without the avatar and the HP bar (their code stays for the parked templates). The numbers and curves are the child
	module FinalMotion (ds.js, the videos' engine, line for line).
	  * SPAWN: the flat face, dark lime (x 0.42) with a lime Fill growing from its left edge while it waits (D3), the word
	    at 75 % and its key line ("[SPACE]": SetRespawnKey) at 60 %; then V2's ready punch, green droplets, cue and
	    shine; hover x1.05, 3 px up, the word yellow; a press 0.93 -> 1.06 -> 1, a white flash, "SPAWNING...".
	  * LOBBY (new): lands 0.12 s after SPAWN; Locked (dimmed) until DeathInfo.LobbyLockUntil, then a pop; one press
	    (its click, or L / pad Y through MatchHud: TryLeave) asks host.RequestLeave; Leaving / Refused (a shake and the
	    reason in red for 2 s) / Gone (SPAWN pressed or the cover started) / Hidden (DeathInfo.LobbyAllowed false).
	    SetLobbyKey / SetLeave (MatchHud's LobbyLeave row) feed it.
	  * M13: the splat wiggles like jelly once it has landed, harder on impacts; its droplet bobs (SplatWiggle).
	  * M14: the border ripples: Border.Wave's strips stretch from their screen edge; the drips ride the top edge's wave
	    and a let-go drop falls straight (BorderWave = false shows the 8 tiles again).
	  Reduce Motion (FullMotion off) or the Goo style: no wave, no wiggle, SPAWN and LOBBY only fade.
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
local FinalMotion = require(script.FinalMotion) -- (2026-10-21) the Final mode's numbers and curves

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
	-- (2026-10-21) MatchHud: LOBBY's leave request (RequestLeaveMatch through its LobbyLeave row, allowed while
	-- splatted); returns whether it was sent. Missing: LOBBY refuses ("Can't now").
	RequestLeave: (() -> boolean)?,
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
	-- (2026-10-21, Final) server time LOBBY's combat lock ends (the ReadyAt time base); nil or <= DiedAt: lit at once
	LobbyLockUntil: number?,
	LobbyAllowed: boolean?, -- (2026-10-21, Final) false: no LOBBY (no way out from here); default true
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
	LobbyButton = "Lobby", -- (2026-10-21, Final) M5
}
local ENTER = { Gun = 0.225, Line = 0.32, Health = 0.44, Spawn = 0.5, Lobby = FinalMotion.LobbyEnter }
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
-- (2026-10-21, Final) the splat has landed (V1's Splat role: plan s 0.18 + its landing) when its wiggle starts (M13)
local SPLAT_LANDED = InkSplat.scaled(0.18) + InkSplat.landEnd(InkSplat.Presets.Splat)
local WELL = FinalMotion.Well :: InkSplat.Preset -- (2026-10-21, Final) LOBBY's landing (V1's SPLAT_WELL, SPAWN's)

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
	Column: number, -- (2026-10-21, M14) design px x of its centre: it rides the top edge's wave there
	Ride: number, -- (2026-10-21, M14) the wave's offset it was last placed with (design px down)
}

-- (2026-10-21, Final) one of Border.Wave's strips (M14): a slice of a tile, anchored at its screen edge
type Strip = {
	Inst: ImageLabel,
	Edge: number, -- FinalMotion.Edges: 0 top, 1 right, 2 bottom, 3 left
	Along: number, -- design px of its centre along the edge (x on the top / bottom, y on the sides)
	Depth: number, -- design px of slime from the screen edge
	Size: UDim2,
	Position: UDim2,
	Shown: number, -- the length factor it was last drawn with
}
type WaveView = {
	Frame: GuiObject,
	Strips: { Strip },
	Tiles: { GuiObject }, -- the 8 whole tiles (hidden while the strips draw the border)
	Settings: FinalMotion.Wave,
	On: boolean, -- gui BorderWave (default true)
}
-- (2026-10-21, Final) the LOBBY button
type LobbyView = {
	Button: GuiButton,
	Face: GuiObject?,
	FaceGradient: UIGradient?,
	Label: GuiObject?, -- Frame { Shadow, Text }
	Words: TextLabel?, -- Label.Text (the yellow hover word)
	Key: TextLabel?,
	KeyStroke: UIStroke?, -- on for the red refusal line
	KeyColor: Color3,
	Shine: GuiObject?,
}
type HoverRecord = FinalMotion.Hover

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
	-- (2026-10-21) "Final" (a SplatCard.LobbyButton) | "Jelly" (SpawnButton.Blob) | "Face"
	Mode: string,
	SpawnFill: GuiObject?, -- (Final, D3) the lime fill over SPAWN's dark face
	SpawnFillHome: UDim2,
	SpawnFillLeft: number, -- the face's left edge (button scale)
	SpawnFillWidth: number, -- the face's width (button scale)
	SpawnFillMin: number, -- the fill is never narrower than its height (of the face's width)
	SpawnKey: TextLabel?, -- (Final, D5) SPAWN's key line
	SpawnWords: TextLabel?, -- (Final) Label.Text: the yellow hover word
	Lobby: LobbyView?, -- (Final) LOBBY
	Wave: WaveView?, -- (Final, M14) the border's strips
	Wiggle: boolean, -- (Final, M13) gui SplatWiggle (default true)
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
	-- (2026-10-21) "Final" | "Jelly" | "Face" (nil before the screen is built); the rest is Final-only (nil otherwise)
	Mode: string?,
	SpawnFill: number?, -- SPAWN's lime fill 0..1 (1 once it can be pressed)
	SpawnKey: string?, -- SPAWN's key line text ("[SPACE]"; "" with no key, e.g. touch)
	SpawnKeyShown: boolean?, -- the key line is drawn now (not faded out after a press / once the cover started)
	SpawnHover: number?, -- 0..1
	-- LOBBY. State: "Locked" | "Lit" | "Leaving" | "Refused" | "Gone" | "Hidden"; Text: its word ("LOBBY" /
	-- "LEAVING..."); Key: the key line drawn ("[L]", the refusal text, "" when none); LockedUntil: the combat lock's end
	-- (server time) or nil; Reason (while Refused): "InCombat" (pressed during the lock, nothing sent), "NotSent"
	-- (host.RequestLeave returned false / is missing / failed) or "Leave" (MatchHud's row: SetLeave tone "refused");
	-- Hover 0..1; Shown: visible and not dried away
	Lobby: { State: string, Text: string, Key: string, LockedUntil: number?, Reason: string?, Hover: number, Shown: boolean }?,
	Wave: { Strips: number, Running: boolean, Amp: number }?, -- M14: strips found; moving now; the amplitude now (px)
	Wiggle: { Running: boolean, Squash: number }?, -- M13: moving now; the squash now (+-0.034, more on an impact)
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
	-- (2026-10-21) Final mode only (no-ops in the other modes)
	SetLobbyKey: (self: DeathScreen, key: string) -> (),
	SetLeave: (self: DeathScreen, text: string?, tone: string?) -> (),
	TryLeave: (self: DeathScreen, now: number?) -> boolean,
	_setHover: (self: DeathScreen, kind: string, hot: boolean) -> (), -- the buttons' hover (UiFx; specs)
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
	-- (2026-10-21) Final mode
	_serverOffset: number, -- the last frame's ServerNow - Now (TryLeave's lock check)
	_lobbyKey: string, -- SetLobbyKey ("L")
	_leaveText: string, -- SetLeave: MatchHud's LobbyLeave row
	_leaveTone: string, -- "" | "busy" | "refused"
	_leaveRefusedAt: number?, -- when the row's refusal appeared (the shake)
	_leavingAt: number?, -- a leave is out (TryLeave sent it, or the row is busy): SPAWN dries away
	_spawnBackAt: number?, -- a refused leave brings SPAWN back
	_refusal: { Text: string, Reason: string, At: number }?, -- the card's own refusal (the lock, nothing sent)
	_lobbyGoneAt: number?, -- SPAWN was pressed or the cover started: LOBBY dries away
	_lobbyLocked: boolean?, -- last frame's lock (nil before the first frame of a death)
	_lobbyFreeAt: number?, -- when the lock ended while shown (the pop, locked -> lit)
	_lobbyPressAt: number, -- the last LOBBY press (the press squish)
	_lobbyState: string,
	_lobbyText: string,
	_lobbyKeyText: string, -- the key line drawn
	_lobbyReason: string?,
	_lobbyHover: number,
	_lobbyShown: boolean,
	_hovers: { [string]: HoverRecord }, -- "Spawn" / "Lobby"
	_spawnHover: number,
	_spawnFill: number,
	_spawnKeyShown: boolean,
	_keyGoneAt: number?, -- SPAWN's key line fades from here (asked, or the cover started)
	_impacts: { number }, -- the wiggle's impacts (s after the splat)
	_wiggle: FinalMotion.Wiggle,
	_waveAmp: number, -- the wave's ease (0..1)
	_waveRunning: boolean,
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

-- ===== copied from SplattedScreenV1 (today's binder), unchanged except where marked =====
------------------------------------------------------------------------------------------------

local function uiScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function setTexts(container: Instance?, text: string)
	if container == nil then
		return
	end
	if container:IsA("TextLabel") then
		container.Text = text
	elseif container:IsA("TextButton") then
		container.Text = text
	end
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.Text = text
		end
	end
end

local function guiChild(parent: Instance?, name: string, recursive: boolean?): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name, recursive == true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function imageChild(parent: Instance?, name: string): ImageLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

-- A solid flood panel outside the scaled frame; its gradient fades it into the frame's edge
-- (`rotation` points from the screen edge toward the centre).
local function panel(parent: Instance, name: string, anchor: Vector2, position: UDim2, z: number, rotation: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = COLOR.BravoFallback
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = UDim2.fromScale(0, 0)
	frame.ZIndex = z
	frame.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = frame
	frame.Parent = parent
	return frame, gradient
end

local function hashUnit(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Splits a drip into a fixed top, a stretchable stem and a fixed drop (same image, ImageRect parts).
local function splitDrip(image: ImageLabel): DripParts?
	local size = image:GetAttribute("PixelSize")
	local from = image:GetAttribute("StretchFrom")
	local to = image:GetAttribute("StretchTo")
	if typeof(size) ~= "Vector2" or type(from) ~= "number" or type(to) ~= "number" then
		return nil
	end
	local width, rows = math.floor(size.X), math.floor(size.Y)
	if width <= 0 or rows <= 0 or from < 0 or to <= from or to > rows then
		return nil
	end
	local function part(name: string, offset: number, height: number): ImageLabel
		local piece = Instance.new("ImageLabel")
		piece.Name = name
		piece.BackgroundTransparency = 1
		piece.Image = image.Image
		piece.ImageColor3 = image.ImageColor3
		piece.ImageRectOffset = Vector2.new(0, offset)
		piece.ImageRectSize = Vector2.new(width, height)
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.ZIndex = image.ZIndex
		if image:GetAttribute("NoTint") == true then
			piece:SetAttribute("NoTint", true) -- (2026-10-07) a drip's Shine stays white
		end
		piece.Parent = image
		return piece
	end
	local parts: DripParts = {
		Top = part("InkTop", 0, math.max(from, 1)),
		Stem = part("InkStem", from, to - from),
		Bottom = part("InkDrop", to, rows - to),
		Rows = rows,
		From = from,
		To = to,
	}
	parts.Top.Visible = from > 0
	image.ImageTransparency = 1
	return parts
end

local function collectDrips(frame: GuiObject): { Drip }
	local drips: { Drip } = {}
	local folder = frame:FindFirstChild("Drips")
	if folder == nil then
		return drips
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	for index, image in list do
		if not image:IsA("ImageLabel") then
			continue
		end
		local ratio = image:FindFirstChildOfClass("UIAspectRatioConstraint")
		local designHeight = image:GetAttribute("DH")
		local length = if type(designHeight) == "number" then designHeight else image.Size.Y.Scale * DESIGN_H + image.Size.Y.Offset
		-- (2026-10-07) a Deathscreen drip (attribute Grow) has no aspect constraint: it stretches with the screen like
		-- the border tiles it was cut from
		local grow = image:GetAttribute("Grow")
		local start = image:GetAttribute("Start")
		local growing = type(grow) == "number" and grow > 0
		local parts = if ratio ~= nil or growing then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))
		-- (2026-10-09) the drip's own rhythm from its name (a tint picture and its "…Shine" share it), and a copy of
		-- its drop that lets go and falls (Splat motion)
		local base = string.gsub(image.Name, "Shine$", "")
		local code = 0
		for position = 1, #base do
			code = (code * 31 + string.byte(base, position)) % 1000003
		end
		table.insert(drips, {
			Image = image,
			Ratio = ratio,
			RestRatio = if ratio ~= nil then ratio.AspectRatio else 1,
			RestSize = image.Size,
			Anchor = image.AnchorPoint,
			Length = length,
			Speed = speed,
			Start = if type(start) == "number" then start else TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if growing
				then 1 + (grow :: number) / math.max(length, 1)
				elseif parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1)))
				else 1,
			Parts = parts,
			Shown = -1,
			RestPosition = image.Position,
			Grow = if growing then grow :: number else nil,
			Bulb = 1,
			Key = code / 1000003,
			Fall = nil,
			FallRatio = nil,
			FallAspect = 1,
			-- (2026-10-21, M14) its column on the top edge (the strips' Along: design px)
			Column = (image.Position.X.Scale + (0.5 - image.AnchorPoint.X) * image.Size.X.Scale) * DESIGN_W,
			Ride = 0,
		})
	end
	return drips
end

-- (2026-10-09) Each Deathscreen drip's let-go drop: a round droplet in the card's own droplet art (its tint picture
-- for a tint drip, its white highlight for a drip's Shine), so a falling drop is round, not a cut-off slice.
local FALL_WIDTH = 0.9 -- of the drip picture's width (its bulb is 0.6-0.85 of it; the droplet art fills ~93 %)
local function makeFalls(drips: { Drip }, droplet: ImageLabel?)
	if droplet == nil then
		return
	end
	local shine = droplet:FindFirstChild("Shine")
	local constraint = droplet:FindFirstChildOfClass("UIAspectRatioConstraint")
	local aspect = if constraint ~= nil and constraint.AspectRatio > 0 then constraint.AspectRatio else 29 / 30
	for _, drip in drips do
		if drip.Grow == nil or drip.Parts == nil then
			continue
		end
		local noTint = drip.Image:GetAttribute("NoTint") == true
		local art = if noTint then (if shine ~= nil and shine:IsA("ImageLabel") then shine else nil) else droplet
		if art == nil then
			continue
		end
		local piece = Instance.new("ImageLabel")
		piece.Name = drip.Image.Name .. "Fall"
		piece.Archivable = false
		piece.BackgroundTransparency = 1
		piece.Image = art.Image
		piece.ImageRectOffset = art.ImageRectOffset
		piece.ImageRectSize = art.ImageRectSize
		piece.ImageColor3 = if noTint then art.ImageColor3 else drip.Image.ImageColor3
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.AnchorPoint = Vector2.new(0.5, 0)
		piece.ZIndex = drip.Image.ZIndex
		piece.Visible = false
		piece:SetAttribute("FallOf", drip.Image.Name) -- (not a drip of its own)
		if noTint then
			piece:SetAttribute("NoTint", true)
		end
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = aspect
		ratio.DominantAxis = Enum.DominantAxis.Width
		ratio.Parent = piece
		piece.Parent = drip.Image.Parent
		drip.Fall = piece
		drip.FallRatio = ratio
		drip.FallAspect = aspect
	end
end

-- Length factor g: below 1 the drip slides up behind the frame; above 1 its stem stretches. (2026-10-09) `bulb`: the
-- size of its tip drop (default 1; 0 = it just let go), grown from the drop's top. (2026-10-21, M14) `ride`: design px
-- the whole drip moves down with the top edge's wave (default 0).
local function placeDrip(drip: Drip, g: number, bulb: number?, ride: number?)
	local tip = bulb or 1
	local down = ride or 0
	if math.abs(g - drip.Shown) < 1e-4 and math.abs(tip - drip.Bulb) < 1e-4 and math.abs(down - drip.Ride) < 1e-3 then
		return
	end
	drip.Shown = g
	drip.Bulb = tip
	drip.Ride = down
	local image = drip.Image
	image.Visible = g > 0
	if g <= 0 then
		return
	end
	local stretch = math.max(g, 1)
	image.AnchorPoint = Vector2.new(drip.Anchor.X, drip.Anchor.Y + math.max(0, 1 - g))
	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)
	-- (2026-10-07) its top stays put: a centre-anchored drip moves down by half of what it grew
	local grown = (stretch - 1) * drip.Anchor.Y
	local home = drip.RestPosition
	image.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + rest.Y.Scale * grown + down / DESIGN_H, home.Y.Offset + rest.Y.Offset * grown)
	if drip.Ratio ~= nil then
		(drip.Ratio :: UIAspectRatioConstraint).AspectRatio = drip.RestRatio / stretch
	end
	local parts = drip.Parts
	if parts ~= nil then
		local total = parts.Rows * stretch
		local top = parts.From / total
		local bottom = (parts.Rows - parts.To) / total
		parts.Top.Size = UDim2.new(1, 0, top, 1)
		parts.Stem.Position = UDim2.fromScale(0, top)
		parts.Stem.Size = UDim2.new(1, 0, 1 - top - bottom, 1)
		parts.Bottom.Position = UDim2.fromScale((1 - tip) / 2, 1 - bottom)
		parts.Bottom.Size = UDim2.fromScale(tip, bottom * tip)
		parts.Bottom.Visible = tip > 0.01
	end
end

-- (2026-10-09) A drip's let-go drop (Splat motion), `fallAge` s after it let go from a drip `reach` drawn lengths long:
-- it falls from where it hung (the drip's top stays put), stretching a little as it speeds up; gone below the screen.
-- (2026-10-21, M14) `ride`: the wave's offset (design px down) when it let go: it keeps it and falls straight.
local function placeFall(drip: Drip, fallAge: number?, reach: number, ride: number?): boolean
	local fall = drip.Fall
	local parts = drip.Parts
	if fall == nil or parts == nil then
		return false
	end
	if fallAge == nil then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local rest = drip.RestSize
	local home = drip.RestPosition
	local top = home.Y.Scale - drip.Anchor.Y * rest.Y.Scale
	local drop = rest.Y.Scale * (parts.Rows - parts.To) / parts.Rows
	local fallen, speed = DeathScreenModule.dropFall(fallAge)
	local y = top + rest.Y.Scale * reach - drop + fallen + (ride or 0) / DESIGN_H
	if y > 1.05 then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local k = math.min(1, speed / 1.2)
	fall.Position = UDim2.fromScale(home.X.Scale + (0.5 - drip.Anchor.X) * rest.X.Scale, y)
	local width = rest.X.Scale * FALL_WIDTH * (1 - 0.12 * k)
	fall.Size = UDim2.fromScale(width, width)
	local ratio = drip.FallRatio
	if ratio ~= nil then
		ratio.AspectRatio = drip.FallAspect / (1 + 0.5 * k) -- it stretches as it speeds up
	end
	if not fall.Visible then
		fall.Visible = true
	end
	return true
end

------------------------------------------------------------------------------------------------

local function fade(view: View, root: GuiObject, amount: number)
	if view.Fades[root] == amount then
		return
	end
	view.Fades[root] = amount
	Fade.apply(root, amount)
end

local function setFlood(view: View, scale: number)
	view.FloodScale.Scale = math.max(scale, 0.0005)
	local band = 0.5 - 0.5 * scale -- uncovered strip outside the frame on each side (screen fraction)
	local show = band > 0.0005
	for _, frame in view.Panels do
		if frame.Visible ~= show then
			frame.Visible = show
		end
	end
	if show then
		-- The panels reach a little into the frame and fade there, so its edge never shows.
		local middle = math.max(scale, 0)
		-- (2026-10-07) the Deathscreen frame is thin: the feather shrinks with it, so it never hazes the hole
		local feather = if view.Layout == "Deathscreen" or view.Layout == "InkShot" then GOO_FEATHER * middle else FEATHER
		local depth = band + math.min(feather, band * 1.5)
		view.Panels[1].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[2].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[3].Size = UDim2.new(depth, 2, middle, 2)
		view.Panels[4].Size = UDim2.new(depth, 2, middle, 2)
		local solid = math.clamp(band / depth, 0.001, 0.999)
		local fadeOut = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(solid, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		for _, gradient in view.Feathers do
			gradient.Transparency = fadeOut
		end
	end
end

-- (2026-10-09) Clears the Splat motion's runtime parts (a new death starts them over; the screen hides).
local function resetSplat(view: View)
	if view.Hit ~= nil then
		(view.Hit :: ImageLabel).Visible = false
	end
	if view.Spray ~= nil then
		(view.Spray :: InkSplat.Spray):Clear()
	end
	table.clear(view.Launched)
	for _, drip in view.Drips do
		placeFall(drip, nil, 1)
	end
end

-- (2026-10-09) Border drops falling right now (Inspect).
local function fallingCount(view: View): number
	local count = 0
	for _, drip in view.Drips do
		if drip.Fall ~= nil and (drip.Fall :: ImageLabel).Visible then
			count += 1
		end
	end
	return count
end

local function paint(view: View, ink: Color3)
	for _, image in view.Images do
		image.ImageColor3 = ink
	end
	local shade = view.BaseShade
	local base = Color3.new(ink.R * shade, ink.G * shade, ink.B * shade)
	for _, frame in view.Panels do
		frame.BackgroundColor3 = base
	end
end
-- ===== end of the copied V1 helpers =====

------------------------------------------------------------------------------------------------
-- (2026-10-17) The InkShot card
------------------------------------------------------------------------------------------------

local function mark(instance: Instance)
	instance:SetAttribute(RUNTIME, true)
end

local function colorSequence(colors: { Color3 }): ColorSequence
	if #colors == 2 then
		return ColorSequence.new(colors[1], colors[2])
	end
	local keys = {}
	for index, color in colors do
		table.insert(keys, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return ColorSequence.new(keys)
end

local function mixColors(a: { Color3 }, b: { Color3 }, k: number): { Color3 }
	local out = {}
	for index, color in a do
		out[index] = color:Lerp(b[index], k)
	end
	return out
end

-- LobbyController.WeaponModels (the skinned 3D render), loaded on first use: a missing lobby must not break the HUD.
local weaponModels: any = nil
local weaponModelsTried = false
local function getWeaponModels(): any
	if not weaponModelsTried then
		weaponModelsTried = true
		local controllers = script.Parent.Parent.Parent.Parent
		local lobby = controllers:FindFirstChild("LobbyController")
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, loaded = pcall(require, module)
			if ok then
				weaponModels = loaded
			end
		end
	end
	return weaponModels
end

local function hasModel(item: string): boolean
	local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
	local model = if folder ~= nil then folder:FindFirstChild(item) else nil
	return model ~= nil and model:IsA("Model")
end

local function clearIcon(render: ImageLabel)
	local models = getWeaponModels()
	if models ~= nil then
		pcall(models.icon, render, nil)
	end
	local stray = render:FindFirstChild("LobbyIcon")
	if stray ~= nil then
		stray:Destroy()
	end
end

-- The killing item's picture in the gun spot (D4 A / D5 A): the render for the default skin, a 3D model for a skin or
-- an item without a render; nil hides the spot.
local function setGun(view: View, item: string?, kind: string?, skin: string?): { Item: string?, Kind: string?, Skin: string?, Model: boolean, Image: string }
	local gun, render, glint = view.Gun, view.Render, view.Glint
	if gun == nil or render == nil then
		return { Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" }
	end
	if item == nil or kind == nil then
		gun.Visible = false
		render.Image = ""
		clearIcon(render)
		if glint ~= nil then
			glint.Image = ""
			glint.Visible = false
		end
		return { Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" }
	end
	gun.Visible = true
	local box = BOX[kind] or BOX.Gun
	local ev = EV3_BOX[kind] or EV3_BOX.Gun
	local skinned = kind ~= "Icon" and skin ~= nil and skin ~= "" and skin ~= "Default"
	local picture = IMAGES[item]
	local size = box.Size
	local fitted = PICTURE_SIZE[item]
	if fitted ~= nil and not skinned and picture ~= nil then
		size = Vector2.new(fitted.X * box.Size.X / ev.X, fitted.Y * box.Size.Y / ev.Y)
	end
	render.Size = UDim2.fromScale(size.X, size.Y)
	render.Position = UDim2.fromScale(0.5, 0.5)
	render.Rotation = box.Rotation
	render.ScaleType = Enum.ScaleType.Fit
	local model = skinned or picture == nil
	if model then
		render.Image = ""
		local models = getWeaponModels()
		if models ~= nil then
			local ok = pcall(models.icon, render, item, if skinned then skin else nil, 0)
			local icon = if ok then render:FindFirstChildWhichIsA("ViewportFrame") else nil
			if icon ~= nil then
				mark(icon)
			end
		end
	else
		clearIcon(render)
		render.Image = picture :: string
	end
	if glint ~= nil then
		local white = if not model then GLINTS[item] else nil
		glint.Image = white or ""
		glint.Size = render.Size
		glint.Position = render.Position
		glint.Rotation = render.Rotation
		glint.ScaleType = render.ScaleType
		glint.Visible = false
	end
	return { Item = item, Kind = kind, Skin = skin, Model = model, Image = render.Image }
end

local function build(gui: ScreenGui): View?
	local screen = guiChild(gui, "Screen")
	local frame = guiChild(screen, "Border")
	local cardInstance = if screen ~= nil then screen:FindFirstChild("SplatCard", true) else nil
	if screen == nil or frame == nil or cardInstance == nil or not cardInstance:IsA("GuiObject") then
		return nil
	end
	local card = cardInstance :: GuiObject
	local screenObject = screen :: GuiObject

	-- Ink (V1, unchanged): the border scales about the screen centre; its drips; the flood panels for the Goo style
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local drips = collectDrips(frame)
	makeFalls(drips, imageChild(card, "Droplet"))
	local images: { ImageLabel } = {}
	for _, descendant in frame:GetDescendants() do
		if descendant:IsA("ImageLabel") and descendant:GetAttribute("NoTint") ~= true then
			table.insert(images, descendant)
		end
	end
	local shadeAttribute = frame:GetAttribute("BaseShade")
	local baseShade = if type(shadeAttribute) == "number" then shadeAttribute else BASE_SHADE
	local z = frame.ZIndex + 1
	local panels: { Frame } = {}
	local feathers: { UIGradient } = {}
	local floodPanels: { { Name: string, Anchor: Vector2, Position: UDim2, Rotation: number } } = {
		{ Name = "FloodTop", Anchor = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Rotation = 90 },
		{ Name = "FloodBottom", Anchor = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Rotation = 270 },
		{ Name = "FloodLeft", Anchor = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Rotation = 0 },
		{ Name = "FloodRight", Anchor = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Rotation = 180 },
	}
	for _, spec in floodPanels do
		local made, gradient = panel(screenObject, spec.Name, spec.Anchor, spec.Position, z, spec.Rotation)
		table.insert(panels, made)
		table.insert(feathers, gradient)
	end

	-- the card: art painted with the killer's ink, each part's role and home for the entrance
	local tinted: { ImageLabel } = {}
	for _, descendant in card:GetDescendants() do
		if descendant:IsA("ImageLabel") and descendant:GetAttribute("InkTint") == true then
			table.insert(tinted, descendant)
		end
	end
	local entrance: { EntrancePart } = {}
	for _, piece in card:GetChildren() do
		if piece:IsA("GuiObject") then
			local role = if SPLAT_PARTS[piece.Name] then "Splat" else (CARD_ROLES :: any)[piece.Name] or "Card"
			table.insert(entrance, {
				Part = piece,
				Role = role,
				Home = piece.Position,
				HomeRotation = piece.Rotation,
				HomeSize = piece.Size,
				-- SPAWN is posed by Size: UiFx owns its UIScale (hover / press); (2026-10-21) so is LOBBY
				Scale = if role == "Spawn" or role == "Lobby" then nil else uiScale(piece, "EnterScale"),
			})
		end
	end
	local splat = imageChild(card, "Splat")
	local splatCentre = if splat ~= nil then Vector2.new(splat.Position.X.Scale, splat.Position.Y.Scale) else Vector2.new(0.5, 0.5)
	local designW, designH = card:GetAttribute("DesignW"), card:GetAttribute("DesignH")
	local cardDesign = Vector2.new(if type(designW) == "number" then designW else 821, if type(designH) == "number" then designH else 411)
	local cardAspect = cardDesign.X / cardDesign.Y
	local aspect = card:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectRatio > 0 then
		cardAspect = aspect.AspectRatio
	end

	-- the avatar, the killer-down X
	local well = guiChild(card, "AvatarWell")
	local clip = guiChild(well, "AvatarClip")
	local down = guiChild(well, "KillerDown")
	-- the gun spot
	local gun = guiChild(card, "KillerGun")
	local glint = imageChild(gun, "Glint")
	-- the HP bar (a Figma partial bar: its full box is kept, the binder sets Size and Position from the left edge)
	local health = guiChild(card, "KillerHealth")
	local fill = guiChild(health, "Fill")
	-- SPAWN
	local buttonInstance = card:FindFirstChild("SpawnButton")
	local button: GuiButton? = if buttonInstance ~= nil and buttonInstance:IsA("GuiButton") then buttonInstance else nil
	if button ~= nil then
		button.AutoButtonColor = false
		button.Selectable = false -- gamepads press A (Jump) instead of selecting it
	end
	local face = guiChild(button, "Face")
	local shine = guiChild(button, "Shine")
	local seconds = textChild(button, "Seconds")
	local keyCap = guiChild(button, "KeyCap")
	local keyText = textChild(keyCap, "Key")
	if keyText == nil and keyCap ~= nil then
		local found = keyCap:FindFirstChild("Key", true)
		keyText = if found ~= nil and found:IsA("TextLabel") then found else nil
	end
	-- (2026-10-21) a LOBBY button next to SPAWN: the Final mode (it wins over a Blob)
	local lobbyInstance = card:FindFirstChild("LobbyButton")
	local lobbyButton: GuiButton? = if lobbyInstance ~= nil and lobbyInstance:IsA("GuiButton") then lobbyInstance else nil
	-- (2026-10-18) the lobby SPAWN button (Jelly mode): its jelly, bubbles, grey copies and a few falling droplets
	local jelly: JellyView? = nil
	local blob = guiChild(button, "Blob")
	if blob ~= nil and lobbyButton == nil then
		local function part(inst: GuiObject): JellyPart
			return { Inst = inst, Size = inst.Size, Position = inst.Position }
		end
		local greys: { ImageLabel } = {}
		for _, descendant in blob:GetDescendants() do
			if descendant.Name == "Grey" and descendant:IsA("ImageLabel") then
				table.insert(greys, descendant)
			end
		end
		local bubbles: { [number]: JellyPart } = {}
		for index = 1, 6 do
			local bubble = guiChild(blob, "Bubble" .. index)
			if bubble ~= nil then
				bubbles[index] = part(bubble)
			end
		end
		local drops: { ImageLabel } = {}
		local source = imageChild(blob, "Bubble5") or imageChild(blob, "Bubble6")
		if source ~= nil then
			for index = 1, JELLY_DROPS do
				local drop = Instance.new("ImageLabel")
				drop.Name = "Drop" .. index
				drop.AnchorPoint = Vector2.new(0.5, 0.5)
				drop.BackgroundTransparency = 1
				drop.Image = source.Image
				drop.ScaleType = source.ScaleType
				drop.ZIndex = source.ZIndex
				drop.Visible = false
				drop.Parent = blob
				mark(drop)
				table.insert(drops, drop)
			end
		end
		local swirls = guiChild(blob, "Swirls")
		local labelPart = guiChild(button, "Label")
		jelly = {
			Blob = part(blob),
			Body = imageChild(blob, "Body"),
			Swirls = if swirls ~= nil then part(swirls) else nil,
			Bubbles = bubbles,
			Greys = greys,
			Drops = drops,
			TitleScale = if labelPart ~= nil then uiScale(labelPart, "StampScale") else nil,
			KeyHome = if keyCap ~= nil then keyCap.Position else nil,
			KeyHomeSize = if keyCap ~= nil then keyCap.Size else nil,
		}
	end
	local line = textChild(card, "WeaponLine")
	if line == nil then
		local found = card:FindFirstChild("WeaponLine")
		local text = if found ~= nil then found:FindFirstChild("Text") else nil
		line = if text ~= nil and text:IsA("TextLabel") then text else nil
	end

	-- (2026-10-21) Final: SPAWN's Fill and key line, LOBBY, the border's strips (M14)
	local mode = if lobbyButton ~= nil then "Final" elseif jelly ~= nil then "Jelly" else "Face"
	local lobby: LobbyView? = nil
	local spawnFill: GuiObject? = nil
	local spawnKey: TextLabel? = nil
	local spawnWords: TextLabel? = nil
	local fillLeft, fillWidth, fillMin = 0, 1, 0
	local wave: WaveView? = nil
	if lobbyButton ~= nil then
		lobbyButton.AutoButtonColor = false
		lobbyButton.Selectable = false -- gamepads press Y (MatchHud), as A respawns
		local lobbyFace = guiChild(lobbyButton, "Face")
		local lobbyLabel = guiChild(lobbyButton, "Label")
		local lobbyKey = textChild(lobbyButton, "Key")
		local lobbyShine = guiChild(lobbyButton, "Shine")
		if lobbyShine ~= nil then
			lobbyShine.Visible = false -- (no sweep on LOBBY: ds.js drawLobbyFinal)
		end
		lobby = {
			Button = lobbyButton,
			Face = lobbyFace,
			FaceGradient = if lobbyFace ~= nil then lobbyFace:FindFirstChildOfClass("UIGradient") else nil,
			Label = lobbyLabel,
			Words = textChild(lobbyLabel, "Text"),
			Key = lobbyKey,
			KeyStroke = if lobbyKey ~= nil then lobbyKey:FindFirstChildOfClass("UIStroke") else nil,
			KeyColor = if lobbyKey ~= nil then lobbyKey.TextColor3 else WHITE,
			Shine = lobbyShine,
		}
		spawnFill = guiChild(button, "Fill")
		spawnKey = textChild(button, "Key")
		spawnWords = textChild(guiChild(button, "Label"), "Text")
		if spawnFill ~= nil then
			spawnFill.Visible = false
		end
		if face ~= nil then
			fillLeft = face.Position.X.Scale - face.Size.X.Scale * face.AnchorPoint.X
			fillWidth = face.Size.X.Scale
		end
		if button ~= nil then
			-- never narrower than its height (its rounded end keeps its shape): the face's design aspect
			local w = button.Size.X.Scale * cardDesign.X * fillWidth
			local h = button.Size.Y.Scale * cardDesign.Y * (if face ~= nil then face.Size.Y.Scale else 1)
			fillMin = if w > 0 then math.clamp(h / w, 0, 1) else 0
		end
		local waveFrame = guiChild(frame, "Wave")
		if waveFrame ~= nil then
			local settings = table.clone(FinalMotion.Wave) :: any
			for name in FinalMotion.Wave do
				local value = waveFrame:GetAttribute(name)
				if type(value) == "number" then
					settings[name] = value
				end
			end
			local strips: { Strip } = {}
			for _, child in waveFrame:GetChildren() do
				if not child:IsA("ImageLabel") then
					continue
				end
				local edge = FinalMotion.Edges[child:GetAttribute("Edge") :: any]
				local along, depth = child:GetAttribute("Along"), child:GetAttribute("Depth")
				if edge ~= nil and type(along) == "number" and type(depth) == "number" then
					table.insert(strips, {
						Inst = child,
						Edge = edge,
						Along = along,
						Depth = depth,
						Size = child.Size,
						Position = child.Position,
						Shown = 1,
					})
				end
			end
			local tiles: { GuiObject } = {}
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") and string.match(child.Name, "^TileR%dC%d$") ~= nil then
					table.insert(tiles, child)
				end
			end
			-- BorderWave = false (or no strips): the 8 whole tiles draw the border again, still
			local on = gui:GetAttribute("BorderWave") ~= false and #strips > 0
			waveFrame.Visible = on
			for _, tile in tiles do
				tile.Visible = not on
			end
			wave = { Frame = waveFrame, Strips = strips, Tiles = tiles, Settings = settings :: FinalMotion.Wave, On = on }
		end
	end

	-- the Splat motion's runtime parts (V1): the hit over everything, the droplets between the border and the card
	local motionStyle = if gui:GetAttribute("MotionStyle") == "Goo" then "Goo" else "Splat"
	local fullMotion = gui:GetAttribute("FullMotion") == true
	local hit: ImageLabel? = nil
	local fx: Frame? = nil
	if motionStyle == "Splat" then
		local old = screenObject:FindFirstChild("InkHit")
		if old ~= nil then
			old:Destroy()
		end
		local made = Instance.new("ImageLabel")
		made.Name = "InkHit"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.Image = InkSplat.Art.Splats[1]
		made.ImageTransparency = 1
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.ZIndex = 1000
		made.Visible = false
		made.Parent = screenObject
		mark(made)
		hit = made
		fx = InkSplat.layer(screenObject, "InkFx", z)
		mark(fx :: Frame)
	end

	local view: View = {
		Gui = gui,
		Screen = screenObject,
		Frame = frame,
		FloodScale = uiScale(frame, "FloodScale"),
		Images = images,
		Drips = drips,
		Panels = panels,
		Feathers = feathers,
		Fades = {},
		Layout = "InkShot",
		BaseShade = baseShade,
		Motion = motionStyle,
		FullMotion = fullMotion,
		Hit = hit,
		Fx = fx,
		Spray = if fx ~= nil then InkSplat.Spray.new(fx) else nil,
		Launched = {},
		Card = card,
		CardDesign = cardDesign,
		CardAspect = cardAspect,
		SplatCentre = splatCentre,
		Entrance = entrance,
		Splat = splat,
		Tinted = tinted,
		Name = guiChild(card, "KillerName"),
		Line = line,
		Tag = guiChild(card, "SplattedBy"),
		Photo = imageChild(clip, "Photo"),
		Glyph = guiChild(clip, "Glyph"),
		Down = down,
		DownScale = if down ~= nil then uiScale(down, "StampScale") else nil,
		Gun = gun,
		Render = imageChild(gun, "Render"),
		Glint = glint,
		GlintGradient = if glint ~= nil then glint:FindFirstChildOfClass("UIGradient") else nil,
		Health = health,
		Fill = fill,
		FillGradient = if fill ~= nil then fill:FindFirstChildOfClass("UIGradient") else nil,
		FillHome = if fill ~= nil then fill.Size else UDim2.fromScale(1, 1),
		Ghost = guiChild(health, "Ghost"),
		Flash = guiChild(fill, "Flash"),
		Button = button,
		Face = face,
		FaceGradient = if face ~= nil then face:FindFirstChildOfClass("UIGradient") else nil,
		Shine = shine,
		ShineGradient = if shine ~= nil then shine:FindFirstChildOfClass("UIGradient") else nil,
		ButtonLabel = guiChild(button, "Label"),
		Seconds = seconds,
		SecondsScale = if seconds ~= nil then uiScale(seconds, "BumpScale") else nil,
		KeyCap = keyCap,
		KeyText = keyText,
		KeyScale = if keyCap ~= nil then uiScale(keyCap, "PopScale") else nil,
		Jelly = jelly,
		Mode = mode,
		SpawnFill = spawnFill,
		SpawnFillHome = if spawnFill ~= nil then spawnFill.Size else UDim2.fromScale(1, 1),
		SpawnFillLeft = fillLeft,
		SpawnFillWidth = fillWidth,
		SpawnFillMin = fillMin,
		SpawnKey = spawnKey,
		SpawnWords = spawnWords,
		Lobby = lobby,
		Wave = wave,
		Wiggle = gui:GetAttribute("SplatWiggle") ~= false,
	}
	for _, item in entrance do
		Fade.capture(item.Part)
	end
	if shine ~= nil then
		shine.Visible = false
	end
	if keyCap ~= nil then
		keyCap.Visible = false
	end
	if down ~= nil then
		down.Visible = false
	end
	if glint ~= nil then
		glint.Visible = false
	end
	return view
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

-- (V1's stepSplat, unchanged except that RESPAWN NOW's green droplets leave from the SPAWN button) The Splat motion:
-- the hit, the drips' cycles and let-go drops, and the droplets, `t` s after the splat.
local function stepSplat(self: DeathScreen, view: View, t: number, now: number, reduced: boolean)
	local ink = self._inkColor or WHITE
	local hit = view.Hit
	if hit ~= nil then
		local scale, alpha = DeathScreenModule.splatHit(t, reduced)
		local shown = alpha > 0.002
		if hit.Visible ~= shown then
			hit.Visible = shown
		end
		if shown then
			local size = view.Gui.AbsoluteSize
			local side = math.sqrt(size.X * size.X + size.Y * size.Y) / 2 / SPLAT_HIT_VALLEY * 1.04 * scale
			hit.Size = UDim2.fromOffset(side, side)
			hit.ImageColor3 = ink
			hit.ImageTransparency = 1 - alpha
		end
	end
	-- (2026-10-21, M14) Final: each drip rides the top edge's wave at its column; a let-go drop keeps the offset it had
	-- when it let go and falls straight
	local wave = view.Wave
	local settings = if wave ~= nil then wave.Settings else nil
	local riding = wave ~= nil and wave.On and not reduced
	local ease = if riding then FinalMotion.waveEase(t, settings) else 0
	for _, drip in view.Drips do
		if reduced or drip.Grow == nil or drip.Parts == nil then
			placeDrip(drip, 1)
			placeFall(drip, nil, 1)
		else
			local length, bulb, fallAge, reach = DeathScreenModule.dripCycle(t, drip.Start, drip.Key)
			local ride = if ease > 0 then ease * FinalMotion.waveAt(0, drip.Column, t, settings) else 0
			local fallRide = 0
			if riding and fallAge ~= nil then
				local released = t - fallAge
				local k = FinalMotion.waveEase(released, settings)
				if k > 0 then
					fallRide = k * FinalMotion.waveAt(0, drip.Column, released, settings)
				end
			end
			placeDrip(drip, length, bulb, ride)
			placeFall(drip, fallAge, reach, fallRide)
		end
	end
	local spray, fx = view.Spray, view.Fx
	if spray == nil or fx == nil then
		return
	end
	local origin = fx.AbsolutePosition
	local size = fx.AbsoluteSize
	local launched = view.Launched
	if not launched.Glass and t >= InkSplat.scaled(SPLAT_GLASS_AT) and size.X > 0 then
		launched.Glass = true
		local across = size.X * 0.415
		spray:Launch(now, size / 2, across, ink, {
			Count = SPLAT_GLASS_COUNT,
			Start = 1,
			Distance = { -0.06, -0.17 },
			Size = { 12, 30 },
			Squash = size.Y * 0.37 / across,
			Hold = 99, -- they stick to the glass until the respawn
			Drag = 16,
		}, reduced)
	end
	local splat = view.Splat
	if not launched.Card and t >= InkSplat.scaled(SPLAT_CARD_DROPS_AT) and splat ~= nil then
		launched.Card = true
		local centre = splat.AbsolutePosition + splat.AbsoluteSize / 2 - origin
		spray:Launch(now, centre, splat.AbsoluteSize.X * 0.42, ink, { Count = 8, Distance = { 0.12, 0.5 }, Size = { 12, 26 }, Hold = 0.45 }, reduced)
	end
	local button = view.Button
	if self._readyAt ~= nil and not launched.Ready and button ~= nil then
		launched.Ready = true
		-- (2026-10-21, Final) none once a LOBBY press took SPAWN away
		if self._leavingAt == nil then
			local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - origin
			spray:Launch(now, centre, button.AbsoluteSize.X * 0.4, READY_GREEN, {
				Count = 4,
				Arc = math.pi,
				Direction = -math.pi / 2,
				Distance = { 0.1, 0.4 },
				Size = { 10, 18 },
				Hold = 0.3,
			}, reduced)
		end
	end
	spray:Step(now)
end

-- The weapon line, the name, the tag, the headshot, the paint and the gun for `info` (Show and Update).
local function applyInfo(self: DeathScreen, info: DeathInfo)
	local nameLine = V1.headlineFor(info :: any)
	self._headline = nameLine
	local line = DeathScreenV2.lineFor(info)
	self._line = line
	self._killerId = if info.KillerName ~= nil and info.KillerName ~= "" then info.KillerId else nil
	local view = self._view
	if view == nil then
		return
	end
	local ink = info.Color
	paint(view, ink)
	self._inkColor = ink
	setTexts(view.Name, nameLine)
	local lineLabel = view.Line
	if lineLabel ~= nil then
		setTexts(lineLabel, line)
		lineLabel.Visible = line ~= ""
	end
	if view.Tag ~= nil then
		view.Tag.Visible = nameLine ~= "Splatted!"
	end
	for _, image in view.Tinted do
		image.ImageColor3 = ink -- white art: exactly the killer's ink
	end
	local photo = view.Photo
	if photo ~= nil then
		local userId = info.KillerUserId
		local headshot = if type(userId) == "number" and userId > 0
			then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(userId))
			else ""
		photo.Image = headshot
		photo.Visible = headshot ~= ""
		if view.Glyph ~= nil then
			(view.Glyph :: GuiObject).Visible = headshot == ""
		end
	end
	local item, kind = DeathScreenV2.gunFor(info, hasModel)
	local current = self._gun
	if current.Item ~= item or current.Kind ~= kind or current.Skin ~= info.KillerSkin then
		self._gun = setGun(view, item, kind, info.KillerSkin)
	end
	if view.Health ~= nil then
		(view.Health :: GuiObject).Visible = self._killerId ~= nil
	end
end

-- Shows / hides the screen through the host (UiScreens) only when that changes (V1).
local function setShown(self: DeathScreen, shown: boolean, instant: boolean?)
	if self._shown == shown then
		return
	end
	self._shown = shown
	local setter = self._host.SetShown
	if setter ~= nil then
		setter(shown, instant)
	else
		local view = self._view
		if view ~= nil then
			view.Gui.Enabled = shown
		end
	end
end

-- (2026-10-21, Final) a button's hover / held press from UiFx (UiFx itself keeps still: the binder draws M8)
local function watchHover(self: DeathScreen, handle: any, kind: string)
	if handle.StateChanged == nil then
		return
	end
	table.insert(
		self._connections,
		(handle.StateChanged :: any):Connect(function(visual: string)
			self:_setHover(kind, visual == "Hot" or visual == "Pressed")
		end)
	)
end

local function ensureView(self: DeathScreen): View?
	if self._view ~= nil then
		return self._view
	end
	local gui = self._source()
	if gui == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreenV2: the designer's SplattedScreen is not bound; the splatted screen is off")
		end
		return nil
	end
	local ok, built = pcall(build, gui)
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreenV2: the screen could not be used: " .. tostring(built))
		end
		return nil
	end
	local view = built :: View
	self._view = view
	local button = view.Button
	if button ~= nil then
		-- V1's press cues: confirm when it respawns, the error cue while it waits; UiFx gives the hover / press scale
		-- (2026-10-18) Jelly mode: UiFx keeps still and the binder plays the lobby's hover / press, as LobbyScreen.Hud
		-- (2026-10-21) so does the Final mode (M8, M9)
		local jelly = view.Jelly ~= nil
		local final = view.Mode == "Final"
		local options: any = if jelly or final
			then { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = false, HoverSound = false }
			else { Sound = false, HoverSound = false }
		local handle = UiFx.Button(button, options)
		if final then
			watchHover(self, handle, "Spawn")
		end
		if jelly and (handle :: any).StateChanged ~= nil then
			table.insert(
				self._connections,
				((handle :: any).StateChanged :: any):Connect(function(visual: string)
					local hot = visual == "Hot" or visual == "Pressed"
					if hot == self._hoverHot then
						return
					end
					self._hoverHot = hot
					if hot then
						self._hoverSince = self._lastNow
						self._hoverLeftAt = nil
					else
						self._hoverLeftAt = self._lastNow
					end
				end)
			)
		end
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				if self:TryRespawnNow(nil) then
					UiFx.PlaySound(UiFx.Sounds.Confirm)
				elseif self._info ~= nil and self._respawnState == "Waiting" then
					UiFx.PlaySound(UiFx.Sounds.Error)
				end
			end)
		)
	end
	-- (2026-10-21, Final) LOBBY: a click / tap is the same press as L or pad Y (TryLeave plays the cues)
	local lobby = view.Lobby
	if lobby ~= nil then
		local handle = UiFx.Button(lobby.Button, {
			HoverScale = 1,
			PressScale = 1,
			SelectionRing = false,
			Sound = false,
			HoverSound = false,
		} :: any)
		watchHover(self, handle, "Lobby")
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				self:TryLeave(nil)
			end)
		)
	end
	self:SetRespawnKey(self._respawnKey)
	self:SetLobbyKey(self._lobbyKey)
	return view
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

local NO_GUN = table.freeze({ Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" })

local function resetDeath(self: DeathScreen)
	self._pendingAt = nil
	self._pressedAt = -math.huge
	self._countShown = false
	self._countText = ""
	self._countPhase = ""
	self._bumpAt = -math.huge
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._readyAt = nil
	self._respawning = false
	self._promptShown = false
	self._autoText = ""
	self._glintAt = nil
	self._hp = 0
	self._hpFrom = 0
	self._hpTarget = 0
	self._hpAt = -math.huge
	self._hpGhostFrom = 0
	self._hpGhostAt = -math.huge
	self._hpKnown = false
	self._hpPresent = false
	self._downAt = nil
	self._keyShown = false
	self._shine = false
	self._titleAt = -math.huge
	self._splashedAt = -math.huge
	self._grey = 1
	if self._jellyShine ~= nil then
		self._jellyShine:Destroy()
		self._jellyShine = nil
	end
	-- (2026-10-21) Final: LOBBY, SPAWN's fill / key line, the wiggle's impacts, the wave
	self._leaveText = ""
	self._leaveTone = ""
	self._leaveRefusedAt = nil
	self._leavingAt = nil
	self._spawnBackAt = nil
	self._refusal = nil
	self._lobbyGoneAt = nil
	self._lobbyLocked = nil
	self._lobbyFreeAt = nil
	self._lobbyPressAt = -math.huge
	self._lobbyState = "Hidden" -- (_lobbyText stays: it is what the label shows)
	self._lobbyKeyText = ""
	self._lobbyReason = nil
	self._lobbyHover = 0
	self._lobbyShown = false
	self._spawnHover = 0
	self._spawnFill = 0
	self._spawnKeyShown = false
	self._keyGoneAt = nil
	table.clear(self._impacts)
	self._wiggle = FinalMotion.Still
	self._waveAmp = 0
	self._waveRunning = false
end

-- `source` returns the screen to drive in place (MatchHud: the UiScreens clone; specs: a detached copy).
function DeathScreenV2.new(host: Host, source: () -> ScreenGui?): DeathScreen
	local self = {
		Design = "V2",
		Show = DeathScreenV2.Show,
		Update = DeathScreenV2.Update,
		Hide = DeathScreenV2.Hide,
		IsShowing = function(self: DeathScreen): boolean
			return self._info ~= nil
		end,
		GetTint = function(self: DeathScreen): number
			return self._tint
		end,
		GetHeadline = function(self: DeathScreen): string
			return self._headline
		end,
		SetHintKey = DeathScreenV2.SetHintKey,
		SetRespawnKey = DeathScreenV2.SetRespawnKey,
		TryRespawnNow = DeathScreenV2.TryRespawnNow,
		SetLobbyKey = DeathScreenV2.SetLobbyKey,
		SetLeave = DeathScreenV2.SetLeave,
		TryLeave = DeathScreenV2.TryLeave,
		_setHover = DeathScreenV2._setHover,
		WantsCursor = function(self: DeathScreen): boolean
			return self._promptShown
		end,
		Inspect = DeathScreenV2.Inspect,
		Step = DeathScreenV2.Step,
		Destroy = DeathScreenV2.Destroy,
		_host = host,
		_source = source,
		_view = nil,
		_warned = false,
		_shown = false,
		_connections = {},
		_info = nil,
		_headline = "",
		_line = "",
		_shownAt = -math.huge,
		_lastNow = 0,
		_tint = 0,
		_flood = OFF_SCREEN,
		_inkColor = nil,
		_countText = "",
		_countPhase = "",
		_countShown = false,
		_bumpAt = -math.huge,
		_pendingAt = nil,
		_pressedAt = -math.huge,
		_respawnState = "Hidden",
		_readyAt = nil,
		_respawning = false,
		_buttonText = "",
		_buttonFace = nil,
		_hintKey = "",
		_respawnKey = Catalog.key("KeyboardMouse", "Jump"),
		_promptShown = false,
		_autoText = "",
		_gun = NO_GUN,
		_glintAt = nil,
		_killerId = nil,
		_hp = 0,
		_hpFrom = 0,
		_hpTarget = 0,
		_hpAt = -math.huge,
		_hpGhostFrom = 0,
		_hpGhostAt = -math.huge,
		_hpKnown = false,
		_hpPresent = false,
		_downAt = nil,
		_keyShown = false,
		_shine = false,
		_hoverHot = false,
		_hoverSince = -math.huge,
		_hoverLeftAt = nil,
		_titleAt = -math.huge,
		_splashedAt = -math.huge,
		_grey = 1,
		_jellyShine = nil,
		_serverOffset = 0,
		_lobbyKey = "L", -- KeyHints' Lobby fallback; MatchHud writes the real one (SetLobbyKey)
		_leaveText = "",
		_leaveTone = "",
		_leaveRefusedAt = nil,
		_leavingAt = nil,
		_spawnBackAt = nil,
		_refusal = nil,
		_lobbyGoneAt = nil,
		_lobbyLocked = nil,
		_lobbyFreeAt = nil,
		_lobbyPressAt = -math.huge,
		_lobbyState = "Hidden",
		_lobbyText = FinalMotion.Texts.Lobby,
		_lobbyKeyText = "",
		_lobbyReason = nil,
		_lobbyHover = 0,
		_lobbyShown = false,
		_hovers = {
			Spawn = { Hot = false, Since = -math.huge, LeftAt = nil },
			Lobby = { Hot = false, Since = -math.huge, LeftAt = nil },
		},
		_spawnHover = 0,
		_spawnFill = 0,
		_spawnKeyShown = false,
		_keyGoneAt = nil,
		_impacts = {},
		_wiggle = FinalMotion.Still,
		_waveAmp = 0,
		_waveRunning = false,
	} :: DeathScreen
	ensureView(self)
	return self
end

function DeathScreenV2.Show(self: DeathScreen, info: DeathInfo, now: number)
	self._info = info
	self._shownAt = now
	self._lastNow = now
	resetDeath(self)
	local view = ensureView(self)
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		for _, drip in view.Drips do
			placeDrip(drip, 0)
		end
		resetSplat(view)
		table.clear(view.Fades)
		if view.Down ~= nil then
			(view.Down :: GuiObject).Visible = false
		end
		if view.Photo ~= nil then
			(view.Photo :: ImageLabel).ImageColor3 = WHITE
		end
		if view.Glint ~= nil then
			(view.Glint :: ImageLabel).Visible = false
		end
		if view.Shine ~= nil then
			(view.Shine :: GuiObject).Visible = false
		end
		if view.KeyCap ~= nil then
			(view.KeyCap :: GuiObject).Visible = false
		end
	end
	applyInfo(self, info)
end

function DeathScreenV2.Update(self: DeathScreen, info: DeathInfo)
	if self._info == nil then
		return
	end
	self._info = info
	applyInfo(self, info) -- the gun picture is only redone when the item / skin changes; the HP bar keeps its state
end

-- Gone (`instant`: no fade, the respawn cover hides the swap).
function DeathScreenV2.Hide(self: DeathScreen, instant: boolean?)
	self._info = nil
	resetDeath(self)
	setShown(self, false, instant)
	local view = self._view
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		resetSplat(view)
	end
end

-- No Super Jump hint on this design (D9): kept for MatchHud, which writes the map key on every device change.
function DeathScreenV2.SetHintKey(self: DeathScreen, key: string)
	self._hintKey = key
end

function DeathScreenV2.SetRespawnKey(self: DeathScreen, key: string)
	self._respawnKey = key
	local view = self._view
	if view == nil then
		return
	end
	if view.KeyText ~= nil then
		(view.KeyText :: TextLabel).Text = key
	end
	-- (2026-10-21, Final D5) the key line under the word: "[SPACE]" ("[A]", "[CROSS]"); "" (touch) hides it
	local line = view.SpawnKey
	if line ~= nil then
		local text = FinalMotion.keyLine(key)
		line.Text = text
		line.Visible = text ~= ""
	end
	-- (2026-10-18) the lobby's key cap is square: a longer key ("SPACE") widens it
	local jelly = view.Jelly
	local cap = view.KeyCap
	if jelly ~= nil and cap ~= nil and jelly.KeyHomeSize ~= nil then
		local wide = if (utf8.len(key) or #key) > 2 then JELLY_WIDE_KEY else 1
		local home = jelly.KeyHomeSize :: UDim2
		cap.Size = UDim2.new(home.X.Scale * wide, home.X.Offset, home.Y.Scale, home.Y.Offset)
		local ratio = cap:FindFirstChildOfClass("UIAspectRatioConstraint")
		if ratio ~= nil then
			ratio.AspectRatio = wide
		end
	end
end

-- (2026-10-21, Final M13) Something hit the card at `at` (Step clock): the splat wobbles harder for a moment.
local function addImpact(self: DeathScreen, at: number)
	local t = at - self._shownAt
	local impacts = self._impacts
	for index = #impacts, 1, -1 do
		if t - impacts[index] > FinalMotion.Wiggle.BurstLife then
			table.remove(impacts, index)
		end
	end
	table.insert(impacts, t)
end

-- RESPAWN NOW (SPAWN click / tap, or the Jump input through MatchHud:TryRespawnNow): true when a request left (V1).
function DeathScreenV2.TryRespawnNow(self: DeathScreen, now: number?): boolean
	if self._info == nil or self._respawnState ~= "Ready" then
		return false
	end
	local at = now or self._lastNow
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and at - pendingAt < PENDING_TIMEOUT then
		return false
	end
	local request = self._host.RequestRespawnNow
	if request == nil then
		return false
	end
	local canRespawn = self._host.CanRespawn
	if canRespawn ~= nil and not canRespawn() then
		return false -- the respawn transition is already under way
	end
	if self._leavingAt ~= nil then
		return false -- (2026-10-21, Final) LOBBY was pressed: SPAWN stood down
	end
	self._pendingAt = at
	self._pressedAt = at
	-- (2026-10-21, Final) LOBBY dries away; the splat wobbles (M9, M13)
	self._lobbyGoneAt = at
	addImpact(self, at)
	local ok, err = pcall(function()
		request()
	end)
	if not ok then
		warn("[UIController] RESPAWN NOW request failed: " .. tostring(err))
	end
	return true
end

-- (2026-10-21, Final) A refusal on LOBBY's key line (red, 2 s): a shake, the error cue, an impact on the splat.
local function refuseLeave(self: DeathScreen, text: string, reason: string, at: number)
	self._refusal = { Text = text, Reason = reason, At = at }
	addImpact(self, at)
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- (2026-10-21, Final D8 / D11) LOBBY's key line: "[L]" ("[Y]" on a pad); "" (touch) hides it.
function DeathScreenV2.SetLobbyKey(self: DeathScreen, key: string)
	self._lobbyKey = key
	local view = self._view
	local lobby = if view ~= nil then view.Lobby else nil
	if lobby ~= nil and lobby.Key ~= nil and self._lobbyState ~= "Refused" then
		local text = FinalMotion.keyLine(key)
		lobby.Key.Text = text
		self._lobbyKeyText = text
	end
end

-- (2026-10-21, Final) MatchHud's LobbyLeave row, every frame while splatted (LobbyLeave.label): tone "busy" = a leave
-- is out ("LEAVING..."); "refused" = its reason in red on the key line ("In combat", "Wait a sec", "Can't now"), with a
-- shake when it appears; anything else = nothing to show. Once a leave is out only a refusal takes it back.
function DeathScreenV2.SetLeave(self: DeathScreen, text: string?, tone: string?)
	local kind = FinalMotion.tone(tone)
	local words = if type(text) == "string" then text else ""
	local wasRefused = self._leaveTone == "refused"
	local changed = words ~= self._leaveText
	self._leaveText = words
	self._leaveTone = kind
	local view = self._view
	if self._info == nil or view == nil or view.Lobby == nil then
		return
	end
	local now = self._lastNow
	if kind == "refused" then
		if not wasRefused or changed then
			self._leaveRefusedAt = now
			addImpact(self, now)
		end
		if self._leavingAt ~= nil then
			self._leavingAt = nil -- the leave was refused: SPAWN comes back
			self._spawnBackAt = now
		end
	elseif kind == "busy" and self._leavingAt == nil and self._lobbyGoneAt == nil then
		self._leavingAt = now -- a leave is out (e.g. sent from the HUD just before the splat)
	end
end

-- (2026-10-21, Final) The LOBBY press (its click / tap; L and pad Y through MatchHud), `now` on the Step clock (as
-- TryRespawnNow). During the combat lock (DeathInfo.LobbyLockUntil): a shake, the error cue, "IN COMBAT" in red for
-- 2 s, nothing sent. Lit: host.RequestLeave(); sent -> "LEAVING...", SPAWN and its number dry away (true); not sent
-- or no host call -> refused "Can't now" (false). Ignored once SPAWN was pressed, the cover started or a leave is out.
function DeathScreenV2.TryLeave(self: DeathScreen, now: number?): boolean
	local view = self._view
	local info = self._info
	if view == nil or view.Lobby == nil or info == nil or info.LobbyAllowed == false then
		return false
	end
	if self._leavingAt ~= nil or self._lobbyGoneAt ~= nil or self._pendingAt ~= nil or self._respawning then
		return false
	end
	local at = now or self._lastNow
	self._lobbyPressAt = at
	local lockUntil = FinalMotion.lockUntil(info :: any)
	if lockUntil ~= nil and at + self._serverOffset < lockUntil then
		refuseLeave(self, FinalMotion.Texts.InCombat, "InCombat", at)
		return false
	end
	local request = self._host.RequestLeave
	local sent = false
	if request ~= nil then
		local ok, result = pcall(request)
		if not ok then
			warn("[UIController] LOBBY leave request failed: " .. tostring(result))
		end
		sent = ok and result == true
	end
	if not sent then
		refuseLeave(self, FinalMotion.Texts.CantNow, "NotSent", at)
		return false
	end
	self._leavingAt = at
	self._refusal = nil
	addImpact(self, at)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	return true
end

-- (2026-10-21, Final) A button's hover from UiFx (Hot / Pressed), "Spawn" or "Lobby"; specs call it directly.
function DeathScreenV2._setHover(self: DeathScreen, kind: string, hot: boolean)
	local record = self._hovers[kind]
	if record == nil or record.Hot == hot then
		return
	end
	record.Hot = hot
	if hot then
		record.Since = self._lastNow
		record.LeftAt = nil
	else
		record.LeftAt = self._lastNow
	end
end

function DeathScreenV2.Inspect(self: DeathScreen): Inspection
	local view = self._view
	local firstDrip = if view ~= nil then view.Drips[1] else nil
	local entered = nil
	if view ~= nil and #view.Entrance > 0 then
		local last = DeathScreenModule.entranceEnd(view.Motion)
		last = math.max(last, InkSplat.scaled(ENTER.Spawn) + InkSplat.landEnd(InkSplat.Presets.Panel))
		if view.Lobby ~= nil then
			last = math.max(last, InkSplat.scaled(ENTER.Lobby) + InkSplat.landEnd(WELL)) -- (2026-10-21) LOBBY lands last
		end
		entered = self._lastNow - self._shownAt >= last
	end
	local gun = self._gun
	-- (2026-10-21) the Final mode's parts (nil in the other modes)
	local final = view ~= nil and view.Mode == "Final"
	local wave = if view ~= nil then view.Wave else nil
	return {
		Design = "V2",
		Layout = if view ~= nil then view.Layout else nil,
		Built = view ~= nil,
		Flood = self._flood,
		RespawnNow = self._respawnState,
		Pending = self._pendingAt ~= nil,
		Count = self._countText,
		CountPhase = self._countPhase,
		InkColor = self._inkColor,
		Visible = view ~= nil and self._shown,
		Drip = if firstDrip ~= nil then math.max(firstDrip.Shown, 0) else nil,
		ButtonText = self._buttonText,
		ButtonFace = if self._buttonFace ~= nil then (self._buttonFace :: Color3):ToHex() else nil,
		ReadyAt = self._readyAt,
		Avatar = if view ~= nil and view.Photo ~= nil then (view.Photo :: ImageLabel).Image else nil,
		Entered = entered,
		Motion = if view ~= nil then view.Motion else nil,
		Hit = if view ~= nil and view.Hit ~= nil and (view.Hit :: ImageLabel).Visible
			then 1 - (view.Hit :: ImageLabel).ImageTransparency
			else (if view ~= nil and view.Hit ~= nil then 0 else nil),
		Falling = if view ~= nil then fallingCount(view) else nil,
		Droplets = if view ~= nil and view.Spray ~= nil then (view.Spray :: InkSplat.Spray):Count() else nil,
		AutoText = self._autoText,
		WeaponLine = self._line,
		Gun = { Item = gun.Item, Kind = gun.Kind, Skin = gun.Skin, Model = gun.Model, Image = gun.Image },
		Health = {
			Shown = view ~= nil and view.Health ~= nil and (view.Health :: GuiObject).Visible,
			Fraction = math.floor(self._hp * 1000 + 0.5) / 1000,
			Target = math.floor(self._hpTarget * 1000 + 0.5) / 1000,
			Low = self._hpTarget > 0 and self._hpTarget <= HEALTH_LOW,
			Down = self._downAt ~= nil,
			Present = self._hpPresent,
		},
		KeyCap = self._keyShown,
		Shine = self._shine,
		Jelly = if view ~= nil and view.Jelly ~= nil
			then {
				Hover = self._hoverHot,
				Grey = self._grey,
				Drops = (function(): number
					local n = 0
					for _, drop in (view.Jelly :: JellyView).Drops do
						if drop.Visible then
							n += 1
						end
					end
					return n
				end)(),
			}
			else nil,
		Mode = if view ~= nil then view.Mode else nil,
		SpawnFill = if final then math.floor(self._spawnFill * 1000 + 0.5) / 1000 else nil,
		SpawnKey = if final and view ~= nil and view.SpawnKey ~= nil then (view.SpawnKey :: TextLabel).Text else nil,
		SpawnKeyShown = if final then self._spawnKeyShown else nil,
		SpawnHover = if final then math.floor(self._spawnHover * 1000 + 0.5) / 1000 else nil,
		Lobby = if final
			then {
				State = self._lobbyState,
				Text = self._lobbyText,
				Key = self._lobbyKeyText,
				LockedUntil = if self._info ~= nil then FinalMotion.lockUntil(self._info :: any) else nil,
				Reason = self._lobbyReason,
				Hover = math.floor(self._lobbyHover * 1000 + 0.5) / 1000,
				Shown = self._lobbyShown,
			}
			else nil,
		Wave = if final and wave ~= nil
			then {
				Strips = #wave.Strips,
				Running = self._waveRunning,
				Amp = math.floor(self._waveAmp * wave.Settings.Amp * 1000 + 0.5) / 1000,
			}
			else nil,
		Wiggle = if final
			then { Running = self._wiggle.Running, Squash = math.floor(self._wiggle.Squash * 10000 + 0.5) / 10000 }
			else nil,
	}
end

------------------------------------------------------------------------------------------------
-- Step
------------------------------------------------------------------------------------------------

type Pose = { Scale: number, X: number, Y: number, Rotation: number, Alpha: number, Travel: number }

-- A card part's pose `t` s after the splat. V1's roles keep V1's motion (V1.cardMotion, either style); SPAWN takes the
-- countdown well's; the new parts (PLAN M2-M4) land in the Splat style and fade with the card in the Goo style.
local function roleMotion(view: View, role: string, t: number, reduced: boolean): Pose
	local style = view.Motion
	-- (2026-10-21, Final) the Goo style gives SPAWN and LOBBY plain fades (K16); LOBBY lands 0.12 s after SPAWN,
	-- turning in from the other side (M5)
	if view.Mode == "Final" and (role == "Spawn" or role == "Lobby") then
		local pose: Pose = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = 1, Travel = 1 }
		if style == "Goo" then
			local delay = if role == "Lobby" then FinalMotion.GooLobbyDelay else 0
			pose.Alpha = (DeathScreenModule.cardMotion("Countdown", t - delay, reduced, style) :: any).Alpha
			return pose
		end
		if role == "Spawn" then
			return DeathScreenModule.cardMotion("Countdown", t, reduced, style) :: any
		end
		local land = InkSplat.land(t - InkSplat.scaled(ENTER.Lobby), WELL, 1, nil, reduced)
		pose.Scale, pose.Rotation, pose.Alpha = land.Scale, land.Rotation, land.Alpha
		return pose
	end
	if role == "Spawn" then
		return DeathScreenModule.cardMotion("Countdown", t, reduced, style) :: any
	elseif role ~= "Gun" and role ~= "Line" and role ~= "Health" then
		return DeathScreenModule.cardMotion(role, t, reduced, style) :: any
	end
	local pose: Pose = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = 1, Travel = 1 }
	if style == "Goo" then
		pose.Alpha = (DeathScreenModule.cardMotion("Card", t, reduced, style) :: any).Alpha
		return pose
	end
	local at = InkSplat.scaled(ENTER[role])
	local u = t - at
	if role == "Line" then
		if reduced then
			pose.Alpha = InkSplat.land(u, InkSplat.Presets.Panel, 1, nil, true).Alpha
		else
			local k = math.clamp(u / InkSplat.scaled(LINE_RISE), 0, 1)
			local rise = 1 - (1 - k) ^ 3
			pose.Y = LINE_RISE_PX / view.CardDesign.Y * (1 - rise)
			pose.Alpha = if u <= 0 then 0 else rise
		end
		return pose
	end
	if role == "Health" then
		local land = InkSplat.land(u, InkSplat.Presets.Panel, 1, nil, reduced)
		pose.Scale, pose.Rotation, pose.Alpha = land.Scale, land.Rotation, land.Alpha
		return pose
	end
	-- the gun: slides in from the right while it lands, then kicks once as it hits (recoil) and settles
	local land = InkSplat.land(u, GUN, -1, nil, reduced)
	pose.Scale, pose.Rotation, pose.Alpha = land.Scale, land.Rotation, land.Alpha
	if not reduced then
		local slide = GUN_SLIDE * (1 - Easing.outCubic(math.clamp(u / InkSplat.scaled(GUN_SLIDE_TIME), 0, 1)))
		local kickAge = u - InkSplat.scaled(GUN.Hit)
		local kick, turn = 0, 0
		if kickAge >= 0 and kickAge < GUN_KICK_TIME then
			local e = (1 - kickAge / GUN_KICK_TIME) ^ 2
			kick, turn = GUN_KICK * e, -GUN_KICK_TURN * e
		end
		pose.X = (slide - kick) / view.CardDesign.X
		pose.Rotation += turn
	end
	return pose
end

-- (2026-10-21, Final) a button's pose on top of its entrance: scale, design px offsets, alpha
type ButtonPose = { Scale: number, X: number, Y: number, Alpha: number }

-- The card part by part (V1's stepEntrance): places, turns, scales and fades each part from its authored place; the
-- splat group turns and scales about the splat's centre. SPAWN is scaled by Size (`spawnScale` adds the ready punch).
-- (2026-10-21, Final) `poses`: SPAWN's / LOBBY's hover, press, shake and dry; `wiggle` (M13): the splat group
-- squashes and stretches about the splat's centre (each part's size along its own axes) and sways; the droplet bobs.
local function stepEntrance(
	self: DeathScreen,
	view: View,
	t: number,
	reduced: boolean,
	spawnScale: number,
	poses: { [string]: ButtonPose }?,
	wiggle: FinalMotion.Wiggle?
)
	local centre = view.SplatCentre
	local aspect = view.CardAspect
	local design = view.CardDesign
	for _, item in view.Entrance do
		local motion = roleMotion(view, item.Role, t, reduced)
		local part = item.Part
		local home = item.Home
		local x, y = home.X.Scale, home.Y.Scale
		local rotation = item.HomeRotation + motion.Rotation
		local pose = if poses ~= nil then poses[item.Role] else nil
		if item.Role == "Splat" then
			local sx, sy, turn = 1, 1, 0
			if wiggle ~= nil then
				sx, sy, turn = wiggle.SX, wiggle.SY, wiggle.Rotation
				rotation += turn
				local phi = math.rad(item.HomeRotation)
				local c2, s2 = math.cos(phi) ^ 2, math.sin(phi) ^ 2
				local fx, fy = sx * c2 + sy * s2, sx * s2 + sy * c2
				local size = item.HomeSize
				local sized = UDim2.new(size.X.Scale * fx, size.X.Offset * fx, size.Y.Scale * fy, size.Y.Offset * fy)
				if part.Size ~= sized then
					part.Size = sized
				end
			end
			local ox, oy = (x - centre.X) * motion.Scale * aspect * sx, (y - centre.Y) * motion.Scale * sy
			local angle = math.rad(motion.Rotation + turn)
			local cos, sin = math.cos(angle), math.sin(angle)
			x = centre.X + (ox * cos - oy * sin) / aspect
			y = centre.Y + ox * sin + oy * cos
		elseif item.Role == "Droplet" then
			x = centre.X + (x - centre.X) * motion.Travel
			y = centre.Y + (y - centre.Y) * motion.Travel
			if wiggle ~= nil then
				x += wiggle.DX / design.X
				y += wiggle.DY / design.Y
			end
		end
		if pose ~= nil then
			x += pose.X / design.X
			y += pose.Y / design.Y
		end
		local position = UDim2.new(x + motion.X, home.X.Offset, y + motion.Y, home.Y.Offset)
		if part.Position ~= position then
			part.Position = position
		end
		if part.Rotation ~= rotation then
			part.Rotation = rotation
		end
		local scale = item.Scale
		if scale ~= nil then
			scale.Scale = math.max(0.001, motion.Scale)
		else
			local s = math.max(0.001, motion.Scale * (if item.Role == "Spawn" then spawnScale else 1) * (if pose ~= nil then pose.Scale else 1))
			local size = item.HomeSize
			local sized = UDim2.new(size.X.Scale * s, size.X.Offset * s, size.Y.Scale * s, size.Y.Offset * s)
			if part.Size ~= sized then
				part.Size = sized
			end
		end
		local amount = 1 - motion.Alpha * (if pose ~= nil then pose.Alpha else 1)
		if view.Fades[part] ~= amount then
			fade(view, part, amount)
			if item.Role == "Spawn" and view.ButtonLabel ~= nil then
				view.Fades[view.ButtonLabel :: GuiObject] = nil -- the label's own dim goes on top again (stepButton)
			end
			if item.Role == "Spawn" and view.Jelly ~= nil then
				for _, grey in (view.Jelly :: JellyView).Greys do
					view.Fades[grey] = nil -- (2026-10-18) the grey look goes on top again (stepButton)
				end
			end
			-- (2026-10-21, Final) so do the key lines' and LOBBY's word's dims (stepButton, stepLobby)
			if item.Role == "Spawn" and view.SpawnKey ~= nil then
				view.Fades[view.SpawnKey :: TextLabel] = nil
			end
			local lobby = view.Lobby
			if item.Role == "Lobby" and lobby ~= nil then
				if lobby.Label ~= nil then
					view.Fades[lobby.Label :: GuiObject] = nil
				end
				if lobby.Key ~= nil then
					view.Fades[lobby.Key :: TextLabel] = nil
				end
			end
		end
	end
end

-- V1's ready punch (InkSplat.punch 1.12 with the Splat motion; 1.14 -> 1 in 0.35 s with the Goo one), on SPAWN's Size.
local function readyPunch(self: DeathScreen, view: View, now: number, reduced: boolean): number
	local readyAt = self._readyAt
	if readyAt == nil then
		return 1
	end
	if view.Motion == "Splat" then
		return InkSplat.punch(now - readyAt, 1.12, reduced)
	end
	local k = Easing.progress(now, readyAt, 0.35)
	return if k < 1 then Easing.lerp(1.14, 1, Easing.outBack(k, 2.2)) else 1
end

-- SPAWN (PLAN §6.4, M6-M9): grey while it waits, lime once ready, a shine every 2 s, the key cap, the words.
local function stepButton(self: DeathScreen, view: View, state: RespawnNowState, respawning: boolean, now: number, reduced: boolean)
	local readyAt = self._readyAt
	local ready = state == "Ready" or respawning
	local blend = if ready then (if readyAt ~= nil then math.clamp((now - readyAt) / READY_BLEND, 0, 1) else 1) else 0
	local final = view.Mode == "Final"
	-- (2026-10-21, Final D3) dark lime while it waits (a lime Fill grows over it), not the 10-17 grey
	local colors = mixColors(if final then FinalMotion.DarkLime else FACE_GREY, FACE_LIME, blend)
	local press = Easing.progress(now, self._pressedAt, PRESS_TIME)
	if press < 1 then
		colors = mixColors(colors, { WHITE, WHITE, WHITE }, 0.6 * (1 - press))
	end
	self._buttonFace = colors[2]
	if view.FaceGradient ~= nil then
		(view.FaceGradient :: UIGradient).Color = colorSequence(colors)
	end
	-- (2026-10-18) Jelly mode: the grey copies over the lobby button fade out as it turns ready (with its entrance fade)
	local jelly = view.Jelly
	self._grey = 1 - blend
	if jelly ~= nil then
		local entering = view.Fades[view.Button :: any] or 0
		local amount = 1 - (1 - entering) * (1 - blend) -- all grey while it waits (blend 0), gone once lime (blend 1)
		for _, grey in jelly.Greys do
			fade(view, grey, amount)
		end
	end
	-- the words: "SPAWN", "SPAWNING..." once asked or once the respawn is under way (V1's "Respawning...")
	local text = if respawning then "SPAWNING..." else "SPAWN"
	if text ~= self._buttonText then
		if self._buttonText ~= "" then
			self._titleAt = now -- (Jelly) the lobby title stamps when its words change
		end
		self._buttonText = text
		setTexts(view.ButtonLabel, text)
	end
	local label = view.ButtonLabel
	if label ~= nil then
		local entering = view.Fades[view.Button :: any] or 0
		local dim = if state ~= "Ready" and not respawning then LABEL_WAIT else 0
		fade(view, label, 1 - (1 - entering) * (1 - dim))
	end
	-- the press area works only when ready (V1); (2026-10-21, Final) not once a LOBBY press took it away
	if view.Button ~= nil then
		(view.Button :: GuiButton).Active = state == "Ready" and not respawning and self._leavingAt == nil
	end
	-- (2026-10-21, Final D3 / D5 / M8) the Fill grows from the face's left edge while it waits (full width until the
	-- face has turned lime, so it never dips dark); the key line at 60 % while it waits, fading once asked / under way;
	-- the word turns yellow while hovered
	if final then
		local fill = view.SpawnFill
		local fraction = if ready then 1 else self._spawnFill
		if fill ~= nil then
			local on = not ready or blend < 1
			if fill.Visible ~= on then
				fill.Visible = on
			end
			if on then
				local width = view.SpawnFillWidth * math.max(fraction, view.SpawnFillMin)
				local home = view.SpawnFillHome
				local sized = UDim2.new(width, 0, home.Y.Scale, home.Y.Offset)
				if fill.Size ~= sized then
					fill.Size = sized
				end
				local position = UDim2.new(view.SpawnFillLeft + width / 2, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
				if fill.Position ~= position then
					fill.Position = position
				end
			end
		end
		local key = view.SpawnKey
		local keyShown = false
		if key ~= nil then
			if respawning and self._keyGoneAt == nil then
				self._keyGoneAt = if self._pendingAt ~= nil then self._pendingAt :: number else now
			end
			local gone = if self._keyGoneAt ~= nil then Easing.progress(now, self._keyGoneAt :: number, FinalMotion.KeyFade) else 0
			keyShown = key.Text ~= "" and gone < 1
			if key.Visible ~= keyShown then
				key.Visible = keyShown
			end
			local entering = view.Fades[view.Button :: any] or 0
			local dim = if ready then 0 else FinalMotion.Dim.SpawnKey
			fade(view, key, 1 - (1 - entering) * (1 - dim) * (1 - gone))
		end
		self._spawnKeyShown = keyShown
		local words = view.SpawnWords
		if words ~= nil then
			local color = WHITE:Lerp(FinalMotion.Hover.Yellow, math.clamp(self._spawnHover, 0, 1))
			if words.TextColor3 ~= color then
				words.TextColor3 = color
			end
		end
	end
	-- the key cap (Jump) pops onto the left end once SPAWN can be pressed
	local keyCap = view.KeyCap
	local keyShown = keyCap ~= nil and self._respawnKey ~= "" and state == "Ready" and not respawning and readyAt ~= nil
	if jelly ~= nil and keyCap ~= nil and self._respawnKey ~= "" and readyAt ~= nil and now - self._pressedAt < 0.22 then
		keyShown = true -- (2026-10-18) the lobby key cap sinks under the press before it goes
	end
	self._keyShown = keyShown
	if keyCap ~= nil then
		if keyCap.Visible ~= keyShown then
			keyCap.Visible = keyShown
		end
		if keyShown and view.KeyScale ~= nil then
			local pop = InkSplat.land((now - (readyAt :: number)) * KEYCAP_SPEED, InkSplat.Presets.Dot, 1, nil, reduced)
			view.KeyScale.Scale = math.max(0.001, pop.Scale)
		end
	end
	-- the shine: the lobby SPAWN's sweep, a 0.8 s pass every 2 s while it can be pressed
	local shine = view.Shine
	local shineOn = false
	if shine ~= nil then
		if state == "Ready" and not respawning and readyAt ~= nil and not reduced then
			local since = now - readyAt - SHINE_AFTER
			if since >= 0 then
				local p = (since % SHINE_EVERY) / SHINE_PASS
				if p < 1 then
					shineOn = true
					if view.ShineGradient ~= nil then
						(view.ShineGradient :: UIGradient).Offset = Vector2.new(-1 + 2 * p, 0)
					end
				end
			end
		end
		if shine.Visible ~= shineOn then
			shine.Visible = shineOn
		end
	end
	self._shine = shineOn
end

-- (2026-10-18) Jelly mode: how hovered the lobby button is (0 .. ~1.1), only while it can be pressed (a hover that
-- started before that counts from the ready time)
local function jellyHover(self: DeathScreen, now: number, reduced: boolean, live: boolean): number
	if reduced or not live or (not self._hoverHot and self._hoverLeftAt == nil) then
		return 0
	end
	local since = math.max(self._hoverSince, self._readyAt or -math.huge)
	return math.min(Jelly.hover(self._hoverHot, since, self._hoverLeftAt or now, now), 1.15)
end

local function setPartSize(p: JellyPart, sx: number, sy: number)
	local b = p.Size
	local size = UDim2.new(b.X.Scale * sx, b.X.Offset * sx, b.Y.Scale * sy, b.Y.Offset * sy)
	if p.Inst.Size ~= size then
		p.Inst.Size = size
	end
end

local function setPartOffset(p: JellyPart, dx: number, dy: number)
	local position = p.Position + UDim2.fromOffset(math.floor(dx * 10 + 0.5) / 10, math.floor(dy * 10 + 0.5) / 10)
	if p.Inst.Position ~= position then
		p.Inst.Position = position
	end
end

-- (2026-10-18) The lobby SPAWN button's motion (LobbyScreen.Hud's SPAWN step): once it can be pressed (`live`) it
-- breathes, its bubbles float, its swirls drift and a shine passes every 2 s; hovered, it wobbles, pushes its side
-- bubbles out, turns its title yellow and drips its two lower drops; a press sinks the key cap and splashes lime.
local function stepJelly(self: DeathScreen, view: View, jelly: JellyView, now: number, reduced: boolean, live: boolean, hover: number)
	local button = view.Button
	if button == nil then
		return
	end
	local k = button.AbsoluteSize.X / JELLY_DESIGN_W -- screen px per lobby design px
	local calm = not reduced
	local idle = if calm and live then 1 else 0
	local since = math.max(self._hoverSince, self._readyAt or -math.huge)
	-- the drops drip only for a hover (one still on, or one that ended and is easing back)
	local hovered = self._hoverHot or self._hoverLeftAt ~= nil
	local hotSince: number? = if hovered and since > -1e8 then since else nil
	-- the jelly breathes; hovered, it wobbles
	local breathe = idle * Jelly.breathe(now)
	local wobble = if calm and live and self._hoverHot then Jelly.wobble(now - since, 0.06, 2.6, 6) else 0
	setPartSize(jelly.Blob, (1 + breathe) * (1 + wobble), (1 - breathe) * (1 - wobble))
	-- the bubbles float; hovered, the side ones push out and the two under it drip
	local blob = jelly.Blob.Inst
	for index, p in jelly.Bubbles do
		local under = index == 5 or index == 6
		local weight = idle * (if under then 1 - math.clamp(hover, 0, 1) else 1)
		local bx, by = Jelly.bob(index, now)
		local ox, oy = bx * weight, by * weight
		local hang = 0
		if under then
			local sx, sy = nil, nil
			if calm and live then
				sx, sy = Jelly.dripPose(index, hotSince, self._hoverLeftAt, now)
			end
			local fy = sy or 1
			setPartSize(p, sx or 1, fy)
			-- the top stays tucked under the jelly: the centre moves down by half the growth (screen px)
			hang = p.Size.Y.Scale * blob.AbsoluteSize.Y * (fy - 1) / 2
		elseif hover > 0 then
			local v = (p.Inst.AbsolutePosition + p.Inst.AbsoluteSize / 2) - (blob.AbsolutePosition + blob.AbsoluteSize / 2)
			if v.Magnitude > 0 then
				v = v.Unit
				ox += v.X * 7 * hover
				oy += v.Y * 7 * hover
			end
		end
		setPartOffset(p, ox * k, oy * k + hang)
	end
	if jelly.Swirls ~= nil then
		setPartOffset(jelly.Swirls :: JellyPart, 2.2 * idle * math.sin(2 * math.pi * now / 5.3) * k, 1.2 * idle * math.cos(2 * math.pi * now / 4.1) * k)
	end
	-- the title: yellow while hovered (kept with reduced motion), a stamp when its words change
	local label = view.ButtonLabel
	local words = if label ~= nil then label:FindFirstChild("Text") else nil
	if words ~= nil and words:IsA("TextLabel") then
		local mix = if calm then math.clamp(hover, 0, 1) else (if live and self._hoverHot then 1 else 0)
		local color = WHITE:Lerp(JELLY_YELLOW, mix)
		if words.TextColor3 ~= color then
			words.TextColor3 = color
		end
	end
	if jelly.TitleScale ~= nil then
		local age = now - self._titleAt
		local stamp = if calm and age >= 0 and age < 3
			then math.max(0.001, InkSplat.land(age * InkSplat.TimeScale, InkSplat.Presets.Stamp, 1).Scale)
			else 1
		;(jelly.TitleScale :: UIScale).Scale = stamp
	end
	-- the key cap sinks under a press
	local cap = view.KeyCap
	if cap ~= nil and jelly.KeyHome ~= nil then
		local sink = if calm then Jelly.keySink(now - self._pressedAt) else 0
		local position = (jelly.KeyHome :: UDim2) + UDim2.fromOffset(0, math.floor(40 * sink * k + 0.5) / 10)
		if cap.Position ~= position then
			cap.Position = position
		end
	end
	-- the two lower drops' droplets, falling while it's hovered
	local used = 0
	if calm and live and hotSince ~= nil then
		for _, index in { 5, 6 } do
			local source = jelly.Bubbles[index]
			if source == nil then
				continue
			end
			for _, age in Jelly.dripFalls(index, hotSince, self._hoverLeftAt, now) do
				local drop = jelly.Drops[used + 1]
				if drop == nil then
					break
				end
				used += 1
				local fallY, alpha = Jelly.dripFall(age)
				local base, size = source.Position, source.Size
				local tipY = base.Y.Scale + size.Y.Scale * (Jelly.Drip.Length - 0.5 - 0.22)
				drop.Position = UDim2.new(base.X.Scale, 0, tipY, fallY * k)
				drop.Size = UDim2.new(size.X.Scale * 0.6, 0, size.Y.Scale * 0.62 * (1 + 0.25 * math.clamp(age / 0.2, 0, 1)), 0)
				drop.ImageTransparency = 1 - alpha
				drop.Visible = true
			end
		end
	end
	for index = used + 1, #jelly.Drops do
		local drop = jelly.Drops[index]
		if drop.Visible then
			drop.Visible = false
		end
	end
	-- the shine: the lobby SPAWN's band (UiFx.Shine over Body's ShineMask), a 0.8 s pass every 2 s while it works
	local shineOn = calm and live
	if shineOn and self._jellyShine == nil then
		local body = jelly.Body
		local mask = if body ~= nil then body:GetAttribute("ShineMask") else nil
		if body ~= nil and type(mask) == "string" and mask ~= "" then
			local options = table.clone(JELLY_SHINE) :: any
			options.Mask = mask
			self._jellyShine = UiFx.Shine(body, options)
		end
	elseif not shineOn and self._jellyShine ~= nil then
		self._jellyShine:Destroy()
		self._jellyShine = nil
	end
	self._shine = self._jellyShine ~= nil
	-- a press splashes lime from the jelly (the lobby's deploy splash)
	if self._pressedAt > self._splashedAt and now - self._pressedAt < 0.5 then
		self._splashedAt = self._pressedAt
		local spray, fx = view.Spray, view.Fx
		if calm and spray ~= nil and fx ~= nil then
			local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - fx.AbsolutePosition
			spray:Launch(now, centre, button.AbsoluteSize.X * 0.45, JELLY_INK, {
				Count = 10,
				Distance = { 0.2, 0.6 },
				Size = { 14, 26 },
				Squash = 0.55,
				Hold = 0.3,
			}, reduced)
		end
	end
end

-- The corner number: each change stamps (V1: from x1.45, the first one with SPAWN's landing); white, then lime.
local function stepCount(self: DeathScreen, view: View, text: string, phase: string, now: number, reduced: boolean, respawning: boolean)
	if text ~= self._countText or phase ~= self._countPhase then
		self._countText = text
		self._countPhase = phase
		if view.Seconds ~= nil then
			(view.Seconds :: TextLabel).Text = text
			;(view.Seconds :: TextLabel).TextColor3 = if phase == "Auto" then DIGIT_LIME else DIGIT_WHITE
		end
		if self._countShown then
			self._bumpAt = now
		end
		self._countShown = true
	end
	local scale = view.SecondsScale
	if scale ~= nil then
		local stampAt = math.max(self._bumpAt, self._shownAt + InkSplat.scaled(ENTER.Spawn))
		local stamp = InkSplat.Presets.Stamp
		local s = if now - stampAt < InkSplat.landEnd(stamp)
			then math.max(0.001, InkSplat.land(now - stampAt, stamp, 1, 1.45, reduced).Scale)
			else 1
		if respawning then
			-- the number fades as SPAWNING... takes over
			local k = Easing.progress(now, if self._pendingAt ~= nil then self._pendingAt :: number else now, PRESS_TIME)
			s *= 1 - 0.3 * k
		end
		scale.Scale = s
	end
	local seconds = view.Seconds
	if seconds ~= nil then
		local hidden = respawning and (now - (self._pendingAt or now)) >= PRESS_TIME
		if seconds.Visible == hidden then
			seconds.Visible = not hidden
		end
	end
	-- V1's "Auto respawn in n" words for the lime phase (Inspect, RespawnGrace)
	self._autoText = if phase == "Auto" and not respawning then string.format("Auto respawn in %s", text) else ""
end

-- The gun's glint (M2): a white band across a white copy of the render, once, just after it lands.
local function stepGlint(self: DeathScreen, view: View, t: number, reduced: boolean)
	local glint = view.Glint
	if glint == nil or glint.Image == "" or reduced or view.Motion ~= "Splat" then
		if glint ~= nil and glint.Visible then
			glint.Visible = false
		end
		return
	end
	local start = InkSplat.scaled(ENTER.Gun) + InkSplat.landEnd(GUN) + GLINT_AFTER
	local p = (t - start) / GLINT_TIME
	local on = p >= 0 and p < 1
	if glint.Visible ~= on then
		glint.Visible = on
	end
	if on and view.GlintGradient ~= nil then
		(view.GlintGradient :: UIGradient).Offset = Vector2.new(-1 + 2 * p, 0)
	end
end

-- The killer's HP bar (PLAN §6.3, M4-M5): live from host.KillerHealth; it fills in once it has landed, drains behind a
-- white ghost, turns red and pulses at 25 % or less; a splatted killer empties it, greys the picture and stamps the X.
local function stepHealth(self: DeathScreen, view: View, t: number, now: number, reduced: boolean)
	local bar = view.Health
	local id = self._killerId
	local reader = self._host.KillerHealth
	local data: KillerHealth? = nil
	if id ~= nil and reader ~= nil then
		local ok, value = pcall(reader, id)
		if ok then
			data = value
		end
	end
	local present = data ~= nil and data.Present
	self._hpPresent = present
	if bar ~= nil then
		local shown = id ~= nil and present
		if bar.Visible ~= shown then
			bar.Visible = shown
		end
	end
	if data == nil then
		return
	end
	-- the target and its changes (the drain starts at the change, the ghost keeps the old value 0.5 s)
	local target = DeathScreenV2.healthFraction(data)
	if not self._hpKnown then
		self._hpKnown = true
		self._hpTarget = target
		self._hpFrom = target
		self._hp = target
		self._hpAt = -math.huge
	elseif target ~= self._hpTarget then
		self._hpFrom = self._hp
		if target < self._hpTarget then
			self._hpGhostFrom = math.max(self._hp, self._hpGhostFrom * (1 - Easing.progress(now, self._hpGhostAt, HEALTH_GHOST)))
			self._hpGhostAt = now
		end
		self._hpTarget = target
		self._hpAt = now
	end
	local k = Easing.progress(now, self._hpAt, HEALTH_DRAIN)
	self._hp = Easing.lerp(self._hpFrom, self._hpTarget, Easing.outCubic(k))
	-- the fill grows in from empty once the bar has landed
	local grow = if reduced then 1 else Easing.outCubic(math.clamp((t - InkSplat.scaled(ENTER.Health) - HEALTH_FILL_AFTER) / HEALTH_FILL_TIME, 0, 1))
	local shown = self._hp * grow
	local home = view.FillHome
	local left = 0.5 - home.X.Scale / 2 -- the full fill is centred in the bar; its left edge stays put
	local fill = view.Fill
	if fill ~= nil then
		local width = home.X.Scale * shown
		fill.Visible = width > 0.002
		fill.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
		fill.Position = UDim2.fromScale(left + width / 2, 0.5)
	end
	local low = self._hpTarget > 0 and self._hpTarget <= HEALTH_LOW
	if view.FillGradient ~= nil then
		(view.FillGradient :: UIGradient).Color = colorSequence(if low then HP_RED else HP_LIME)
	end
	if view.Flash ~= nil then
		local pulse = if low and not reduced then HEALTH_PULSE * (0.5 - 0.5 * math.cos(now * 2 * math.pi * HEALTH_PULSE_HZ)) else 0
		;(view.Flash :: GuiObject).BackgroundTransparency = 1 - pulse
	end
	local ghost = view.Ghost
	if ghost ~= nil then
		local age = Easing.progress(now, self._hpGhostAt, HEALTH_GHOST)
		local width = home.X.Scale * self._hpGhostFrom * grow
		local on = age < 1 and width > shown * home.X.Scale + 0.002
		ghost.Visible = on
		if on then
			ghost.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
			ghost.Position = UDim2.fromScale(left + width / 2, 0.5)
			ghost.BackgroundTransparency = 1 - 0.85 * (1 - age)
		end
	end
	-- the killer splatted while you watch: the picture greys, the X stamps (after the avatar has landed)
	local down = not data.Alive
	if down and self._downAt == nil then
		self._downAt = math.max(now, self._shownAt + InkSplat.scaled(0.44) + 0.2)
	elseif not down then
		self._downAt = nil
	end
	local downAt = self._downAt
	local photo = view.Photo
	if photo ~= nil then
		local g = if downAt ~= nil then Easing.progress(now, downAt, DOWN_GREY) else 0
		photo.ImageColor3 = WHITE:Lerp(DOWN_SHADE, g)
	end
	local x = view.Down
	if x ~= nil then
		local on = downAt ~= nil and now >= downAt + DOWN_STAMP_AFTER
		if x.Visible ~= on then
			x.Visible = on
		end
		if on and view.DownScale ~= nil then
			local stamp = InkSplat.land((now - (downAt :: number) - DOWN_STAMP_AFTER) * DOWN_STAMP_SPEED, InkSplat.Presets.Stamp, 1, nil, reduced)
			view.DownScale.Scale = math.max(0.001, stamp.Scale)
		end
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-21) The Final mode: LOBBY, the border's wave (PLAN §6.4, M5, M7-M11, M14)
------------------------------------------------------------------------------------------------

local WHITES = { WHITE, WHITE, WHITE }

-- LOBBY's state this frame, and its pose on top of its landing (the pop, hover, press squish, refusal shake, dry).
-- `calm`: full motion (no Reduce Motion, the Splat style); otherwise only its colours and words change.
local function stepLobbyState(self: DeathScreen, info: DeathInfo, now: number, serverNow: number, calm: boolean): ButtonPose
	local texts = FinalMotion.Texts
	local lockUntil = FinalMotion.lockUntil(info :: any)
	local locked = lockUntil ~= nil and serverNow < lockUntil
	if self._lobbyLocked == true and not locked then
		self._lobbyFreeAt = now -- the lock ended while shown: it pops and lights up
	end
	self._lobbyLocked = locked
	-- the cover started without a leave of ours (the automatic respawn): LOBBY dries away
	if self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then
		self._lobbyGoneAt = now
	end
	-- the refusal on the key line: MatchHud's row first (SetLeave), else the card's own (2 s)
	local refusal: string? = nil
	local reason: string? = nil
	local refusedAt: number? = nil
	if self._leaveTone == "refused" then
		refusal = if self._leaveText ~= "" then self._leaveText else texts.CantNow
		reason, refusedAt = "Leave", self._leaveRefusedAt
	else
		local own = self._refusal
		if own ~= nil and now - own.At < FinalMotion.Refused.Hold then
			refusal, reason, refusedAt = own.Text, own.Reason, own.At
		end
	end
	local state = if info.LobbyAllowed == false
		then "Hidden"
		elseif self._lobbyGoneAt ~= nil then "Gone"
		elseif self._leavingAt ~= nil then "Leaving"
		elseif refusal ~= nil then "Refused"
		elseif locked then "Locked"
		else "Lit"
	self._lobbyState = state
	self._lobbyReason = if state == "Refused" then reason else nil
	self._lobbyKeyText = if state == "Refused"
		then refusal :: string
		elseif state == "Leaving" or state == "Hidden" then ""
		else FinalMotion.keyLine(self._lobbyKey)
	-- hover (M8): once it is lit, not while leaving or going
	local hoverable = not locked and (state == "Lit" or state == "Refused")
	self._lobbyHover = if hoverable then FinalMotion.hover(self._hovers.Lobby, now, self._lobbyFreeAt) else 0
	local pose: ButtonPose = { Scale = 1, X = 0, Y = 0, Alpha = 1 }
	if calm then
		local hover = self._lobbyHover
		pose.Scale = (1 + FinalMotion.Hover.Grow * hover) * Jelly.press(now - self._lobbyPressAt)
		if self._lobbyFreeAt ~= nil then
			pose.Scale *= InkSplat.punch((now - (self._lobbyFreeAt :: number)) * InkSplat.TimeScale, FinalMotion.LobbyPop)
		end
		pose.Y = -FinalMotion.Hover.Lift * hover
		if refusedAt ~= nil then
			pose.X = FinalMotion.shake(now - refusedAt)
		end
	end
	if state == "Gone" then
		local dry = InkSplat.dry((now - (self._lobbyGoneAt :: number)) * InkSplat.TimeScale, not calm)
		pose.Scale *= dry.Scale
		pose.Alpha = dry.Alpha
	end
	self._lobbyShown = state ~= "Hidden" and pose.Alpha > 0.001
	return pose
end

-- LOBBY's look (after the entrance, whose fade its word and key line dim on top of): the face locked (x 0.62) -> lit,
-- lighter while hovered, a white flash on the leave press; "LOBBY" / "LEAVING..."; the key line or the red refusal.
local function drawLobby(self: DeathScreen, view: View, lobby: LobbyView, now: number)
	local state = self._lobbyState
	local button = lobby.Button
	local shown = state ~= "Hidden"
	if button.Visible ~= shown then
		button.Visible = shown
	end
	button.Active = state == "Lit" or state == "Locked" or state == "Refused"
	local locked = self._lobbyLocked == true
	local free = if locked then 0 elseif self._lobbyFreeAt ~= nil then math.clamp((now - (self._lobbyFreeAt :: number)) / FinalMotion.Blend, 0, 1) else 1
	local colors = mixColors(FinalMotion.LockedFace, FinalMotion.LobbyFace, free)
	local hover = self._lobbyHover
	if hover > 0 then
		colors = mixColors(colors, WHITES, FinalMotion.Hover.White * hover)
	end
	if self._leavingAt ~= nil then
		local k = Easing.progress(now, self._leavingAt :: number, FinalMotion.Flash.Time)
		if k < 1 then
			colors = mixColors(colors, WHITES, FinalMotion.Flash.Amount * (1 - k))
		end
	end
	if lobby.FaceGradient ~= nil then
		(lobby.FaceGradient :: UIGradient).Color = colorSequence(colors)
	end
	-- the words
	local word = if state == "Leaving" then FinalMotion.Texts.Leaving else FinalMotion.Texts.Lobby
	if word ~= self._lobbyText then
		self._lobbyText = word
		setTexts(lobby.Label, word)
	end
	local entering = view.Fades[button :: any] or 0
	if lobby.Label ~= nil then
		local dim = FinalMotion.Dim.LobbyWord * (1 - free)
		fade(view, lobby.Label :: GuiObject, 1 - (1 - entering) * (1 - dim))
	end
	if lobby.Words ~= nil then
		local mix = if state == "Leaving" then 0 else math.clamp(hover, 0, 1)
		local color = WHITE:Lerp(FinalMotion.Hover.Yellow, mix)
		if (lobby.Words :: TextLabel).TextColor3 ~= color then
			(lobby.Words :: TextLabel).TextColor3 = color
		end
	end
	-- the key line: "[L]" (dim while locked), or the refusal in red with its outline
	local key = lobby.Key
	if key ~= nil then
		local text = self._lobbyKeyText
		local red = state == "Refused"
		if text ~= "" and key.Text ~= text then
			key.Text = text
		end
		local visible = text ~= ""
		if key.Visible ~= visible then
			key.Visible = visible
		end
		local color = if red then FinalMotion.Refused.Color else lobby.KeyColor
		if key.TextColor3 ~= color then
			key.TextColor3 = color
		end
		local stroke = lobby.KeyStroke
		if stroke ~= nil and stroke.Enabled ~= red then
			stroke.Enabled = red
		end
		local dim = if red then 0 else FinalMotion.Dim.LobbyKey * (1 - free)
		fade(view, key, 1 - (1 - entering) * (1 - dim))
	end
end

-- M14: each strip's length from the wave at its place (anchored at its screen edge, so the slime's inner edge moves by
-- the wave there; FinalMotion.stripOffset keeps the junctions between the strip groups still); `still` (Reduce
-- Motion, the Goo style): home.
local function stepWave(self: DeathScreen, wave: WaveView, t: number, still: boolean)
	local settings = wave.Settings
	local ease = if wave.On and not still then FinalMotion.waveEase(t, settings) else 0
	self._waveAmp = ease
	self._waveRunning = ease > 0
	if not wave.On then
		return
	end
	for _, strip in wave.Strips do
		local offset = if ease > 0 then ease * FinalMotion.stripOffset(strip.Edge, strip.Along, strip.Depth, t, settings) else 0
		local f = FinalMotion.stretch(strip.Depth, offset)
		if math.abs(f - strip.Shown) < 1e-4 then
			continue
		end
		strip.Shown = f
		local size, home = strip.Size, strip.Position
		if strip.Edge == 0 or strip.Edge == 2 then
			local h = size.Y.Scale
			local dy = h * (f - 1) / 2 * (if strip.Edge == 0 then 1 else -1)
			strip.Inst.Size = UDim2.new(size.X.Scale, size.X.Offset, h * f, size.Y.Offset)
			strip.Inst.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + dy, home.Y.Offset)
		else
			local w = size.X.Scale
			local dx = w * (f - 1) / 2 * (if strip.Edge == 3 then 1 else -1)
			strip.Inst.Size = UDim2.new(w * f, size.X.Offset, size.Y.Scale, size.Y.Offset)
			strip.Inst.Position = UDim2.new(home.X.Scale + dx, home.X.Offset, home.Y.Scale, home.Y.Offset)
		end
	end
end

function DeathScreenV2.Step(self: DeathScreen, frame: FrameInfo)
	local info = self._info
	local view = self._view
	if info == nil then
		setShown(self, false)
		return
	end
	local now = frame.Now
	self._lastNow = now
	self._serverOffset = frame.ServerNow - now -- (2026-10-21) TryLeave's lock check between frames
	local t = now - self._shownAt
	self._tint = Easing.progress(t, 0, 0.3)
	local hudVisible = self._host.IsHudVisible
	local visible = hudVisible == nil or hudVisible()

	-- RESPAWN NOW from the server clock (V1's rules; the server decides)
	local state: RespawnNowState = DeathScreenModule.respawnNowState(info :: any, frame.ServerNow)
	local previous = self._respawnState
	self._respawnState = state
	if state == "Ready" and previous == "Waiting" and self._readyAt == nil then
		self._readyAt = now -- it just turned ready: the punch, the droplets, the cue
		-- (2026-10-21, Final) not once a LOBBY press took SPAWN away; the splat wobbles (M13)
		if self._leavingAt == nil then
			if visible and view ~= nil then
				UiFx.PlaySound(READY_SOUND)
			end
			addImpact(self, now)
		end
	end
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and now - pendingAt >= PENDING_TIMEOUT then
		self._pendingAt = nil
	end
	local canRespawn = self._host.CanRespawn
	local respawning = self._pendingAt ~= nil or (canRespawn ~= nil and not canRespawn())
	if respawning and state == "Hidden" and self._promptShown then
		state = "Ready"
		self._respawnState = state
	end
	self._respawning = respawning
	self._promptShown = state ~= "Hidden"

	-- the border: the Splat style's slam (or the Goo style's goo), as V1
	local readyTarget = DeathScreenModule.readyTime(info :: any)
	local total = if readyTarget ~= nil then math.max(0.5, readyTarget - info.DiedAt) else PlayerConfig.Respawn.Time
	local reduced = reducedFor(view)
	local splatStyle = view ~= nil and view.Motion == "Splat"
	local scale = if splatStyle then DeathScreenModule.splatFrame(t, reduced) else DeathScreenModule.gooScale(t, total)
	self._flood = scale
	local countText, countPhase = DeathScreenV2.countFor(info, frame.ServerNow)
	if view == nil then
		self._countText = countText
		self._countPhase = countPhase
		return
	end

	setShown(self, visible)
	setFlood(view, scale)
	if splatStyle then
		stepSplat(self, view, t, now, reduced)
	else
		for _, drip in view.Drips do
			local grow = drip.Grow
			placeDrip(drip, if grow ~= nil
				then DeathScreenModule.gooDripLength(t, drip.Start, total, grow, drip.Length)
				else DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
		end
	end

	-- the card part by part (V1's timing), SPAWN, its number, the gun's glint, the HP bar
	view.Card.Visible = t > (if view.Motion == "Goo" then 0.18 else InkSplat.scaled(0.18))
	-- (2026-10-18) Jelly mode: the lobby button's hover growth and press squish ride on SPAWN's size with the punch
	local jelly = view.Jelly
	local live = state == "Ready" and not respawning
	local hover = if jelly ~= nil then jellyHover(self, now, reduced, live) else 0
	local spawnScale = readyPunch(self, view, now, reduced)
	if jelly ~= nil and not reduced then
		spawnScale *= (1 + JELLY_HOVER_GROW * hover) * Jelly.press(now - self._pressedAt)
	end
	-- (2026-10-21) Final: SPAWN's fill, hover and press (it dries away for a leave and keeps its words), LOBBY's state
	-- and pose, the splat's wiggle (M13) and the border's wave (M14); full motion only without Reduce Motion and Goo
	local final = view.Mode == "Final"
	local buttonRespawning = respawning
	local poses: { [string]: ButtonPose }? = nil
	local wiggle: FinalMotion.Wiggle? = nil
	if final then
		local calm = not reduced and splatStyle
		if self._leavingAt ~= nil then
			buttonRespawning = false
		end
		local spawnReady = state == "Ready" or buttonRespawning
		self._spawnFill = if spawnReady
			then 1
			else FinalMotion.fillFor(info.DiedAt, readyTarget, frame.ServerNow, PlayerConfig.Respawn.Time)
		local spawnLive = live and self._leavingAt == nil
		self._spawnHover = if spawnLive then FinalMotion.hover(self._hovers.Spawn, now, self._readyAt) else 0
		local spawnPose: ButtonPose = { Scale = 1, X = 0, Y = 0, Alpha = 1 }
		if calm then
			spawnScale *= (1 + FinalMotion.Hover.Grow * self._spawnHover) * Jelly.press(now - self._pressedAt)
			spawnPose.Y = -FinalMotion.Hover.Lift * self._spawnHover
		else
			spawnScale = 1 -- (the Goo style's ready punch too: SPAWN only fades)
		end
		if self._leavingAt ~= nil then
			local dry = InkSplat.dry((now - (self._leavingAt :: number)) * InkSplat.TimeScale, not calm)
			spawnPose.Scale, spawnPose.Alpha = dry.Scale, dry.Alpha
		elseif self._spawnBackAt ~= nil then
			spawnPose.Alpha = math.clamp((now - (self._spawnBackAt :: number)) / FinalMotion.Back, 0, 1)
		end
		poses = { Spawn = spawnPose }
		if view.Lobby ~= nil then
			(poses :: any).Lobby = stepLobbyState(self, info, now, frame.ServerNow, calm)
		end
		self._wiggle = if calm and view.Wiggle then FinalMotion.wiggle(t, SPLAT_LANDED, self._impacts) else FinalMotion.Still
		wiggle = self._wiggle
		if view.Wave ~= nil then
			-- (2026-11-12, audit client_ui_hud#11) not while the screen is off (MatchHud hides it under the open map or a menu):
			-- about 500 strip writes a frame nobody sees; the strips are placed from the wave's current spot when it shows again
			if view.Gui.Enabled then
				stepWave(self, view.Wave :: WaveView, t, not calm)
			end
		end
	end
	stepEntrance(self, view, t, reduced, spawnScale, poses, wiggle)
	stepButton(self, view, state, buttonRespawning, now, reduced)
	if jelly ~= nil then
		stepJelly(self, view, jelly, now, reduced, live, hover)
	end
	if final and view.Lobby ~= nil then
		drawLobby(self, view, view.Lobby :: LobbyView, now)
	end
	stepCount(self, view, countText, countPhase, now, reduced, buttonRespawning)
	stepGlint(self, view, t, reduced)
	stepHealth(self, view, t, now, reduced)
end

function DeathScreenV2.Destroy(self: DeathScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	setShown(self, false)
	local view = self._view
	if view ~= nil then
		if view.Spray ~= nil then
			(view.Spray :: InkSplat.Spray):Destroy()
		end
		if view.Render ~= nil then
			clearIcon(view.Render :: ImageLabel)
		end
		for _, descendant in view.Gui:GetDescendants() do
			if descendant:GetAttribute(RUNTIME) == true then
				descendant:Destroy()
			end
		end
		Fade.forget(view.Gui)
		self._view = nil
	end
	self._info = nil
	self._promptShown = false
end

return DeathScreenV2
