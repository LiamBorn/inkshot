--!strict
--[[
	EmoteConfig — the match emotes (2026-10-14, GameplayNew HUD build, emote session; reference/gameplay_new/PLAN.md
	D9 ★A: a 6-emote wheel on B / hold d-pad down / touch EMOTE). Data plus small pure rules shared by
	EmoteService (the server's checks), EmoteController (the wheel, the playback and its cancels) and
	Shared/Characters/EmotePoser (the poses every puppet plays).

	Replication: the server writes the Player attributes Emote (an emote name; absent = none) and EmoteAt (server time,
	workspace:GetServerTimeNow()). Every client plays it on that player's puppet (CharacterVisualController:SetEmote)
	until EmoteAt + Duration, or until the server clears it (a stop request, a death, squid form, a hit, leaving the
	round). The one request is RequestEmote { Index } (1..#Emotes = play, 0 = stop).
	Owner: GameplayNew emote session, 2026-10-14 (reference/gameplay_new_live/emote/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

export type EmoteName = "Wave" | "Cheer" | "Dance" | "Point" | "Laugh" | "Salute"
export type Emote = { Name: string, Duration: number } -- Name: an EmoteName

-- What the server reads to decide (EmoteService) and the client reads before it sends (EmoteController).
export type StartContext = {
	Index: any, -- the request's Index
	Deployed: boolean, -- Player attribute Deployed
	Alive: boolean, -- the combatant record's Alive
	State: number?, -- the record's State (CharacterState.Id)
	Phase: string?, -- ReplicatedStorage MatchPhase
	Now: number, -- seconds (any clock the caller also used for LastStart)
	LastStart: number?, -- when this player's previous emote started (same clock)
}

export type KeepContext = {
	Deployed: boolean,
	Alive: boolean,
	State: number?,
	Hit: boolean, -- HP went down since the emote started
}

local ID = CharacterState.Id

local EmoteConfig = {}

-- Wheel order: option i sits at -90° + (i - 1) × 60° (1 on top, then clockwise), the preview's layout.
-- stylua: ignore
EmoteConfig.Emotes = table.freeze({
	table.freeze({ Name = "Wave", Duration = 2.4 }),
	table.freeze({ Name = "Cheer", Duration = 2.2 }),
	table.freeze({ Name = "Dance", Duration = 4.8 }),
	table.freeze({ Name = "Point", Duration = 1.8 }),
	table.freeze({ Name = "Laugh", Duration = 2.6 }),
	table.freeze({ Name = "Salute", Duration = 2.2 }),
}) :: { Emote }

EmoteConfig.Request = "RequestEmote" -- Networking/Remotes (ClientToServer, owner EmoteService)
EmoteConfig.StopIndex = 0 -- RequestEmote { Index = 0 }: stop the emote that plays
EmoteConfig.Attributes = table.freeze({
	Emote = "Emote", -- Player attribute: the emote name (nil = none)
	EmoteAt = "EmoteAt", -- Player attribute: server time it started
})

EmoteConfig.MinInterval = 1 -- seconds between two emote starts of one player (the server refuses sooner ones)
-- Match phases an emote may start in (MatchPhase attribute); the round-end show and the lobby have their own poses.
EmoteConfig.Phases = table.freeze({ Intro = true, Playing = true, FinalPhase = true }) :: { [string]: boolean }
-- Forms: an emote starts on the ground in kid form and keeps playing through a hop or a step into enemy ink;
-- squid form, a roll, a special, a Super Jump, a death... end it.
EmoteConfig.StartStates = table.freeze({ [ID.KidGround] = true }) :: { [number]: boolean }
EmoteConfig.KeepStates = table.freeze({ [ID.KidGround] = true, [ID.KidAir] = true, [ID.KidEnemyInk] = true }) :: { [number]: boolean }
EmoteConfig.ClockSkew = 0.5 -- seconds an EmoteAt may lie in the future (server vs client clock) and still play

-- Playback on the puppet (EmotePoser): the pose eases in and out over these seconds.
EmoteConfig.FadeIn = 0.2
EmoteConfig.FadeOut = 0.25

-- The local player while emoting (EmoteController)
EmoteConfig.CameraKey = "Emote" -- CameraController boom key; CameraConfig.FirstPerson.ThirdPersonBoomKeys has it,
EmoteConfig.CameraBoom = 1.5 -- so the emote plays in third person, the camera this many studs further back
EmoteConfig.MoveCancel = 0.15 -- a move input at least this long (stick / keys, 0..1) ends the emote

-- The wheel (EmoteController/EmoteWheel): design px at 1920 × 1080, scaled like the HUD (AnchorPoint 0.5, 0.5).
-- reference/gameplay_new/preview: src/gameplay.js "wheel", stage.css `.wheel`.
EmoteConfig.Wheel = table.freeze({
	ScreenName = "EmoteWheel", -- a runtime ScreenGui in PlayerGui (not a StarterGui.UI template)
	DisplayOrder = 12, -- above the match HUD (8) and its combat text (9), under the map (20), overlays (22+), menus (40)
	DesignWidth = 1920,
	DesignHeight = 1080,
	RadiusX = 205,
	RadiusY = 175,
	OptionWidth = 150,
	OptionHeight = 64,
	OptionCorner = 18,
	OptionGap = 10, -- between the key cap and the name
	HubSize = 184,
	CapSize = 26,
	CapCorner = 4,
	HubTextSize = 30,
	OptionTextSize = 24,
	CapTextSize = 16,
	HubStroke = 3, -- the text outline (the preview's 6 px text-stroke, half of it outside)
	OptionStroke = 2.5,
	Fill = Color3.new(0, 0, 0),
	FillTransparency = 0.2, -- black 80 %
	PickedFill = Color3.fromRGB(30, 30, 30),
	PickedFillTransparency = 0.1,
	Ring = Color3.fromRGB(110, 110, 110),
	RingTransparency = 0.3,
	RingThickness = 2,
	HubRingThickness = 3,
	PickedRing = Color3.new(1, 1, 1),
	PickedRingThickness = 4,
	FocusRingTransparency = 0.45, -- hover / stick focus: a softer white ring
	Outline = Color3.fromRGB(10, 7, 18), -- #0a0712
	CapTop = Color3.new(1, 1, 1),
	CapBottom = Color3.fromRGB(222, 218, 240), -- #dedaf0
	CapOutline = Color3.new(0, 0, 0),
	CapOutlineThickness = 2,
	PopSeconds = 0.16, -- open: ×0.7 -> 1 on a back ease, fading in; close: back to ×0.7, fading out
	PopFrom = 0.7,
	CloseDelay = 0.35, -- the wheel closes this long after a pick (the white ring shows meanwhile)
	StickDeadzone = 0.5, -- right stick: a direction past this picks the nearest option (pad A plays it)
	Priority = 3120, -- ContextActionService priority of its keys while open (InputConfig 3000, EquipController 3100)
})

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

function EmoteConfig.isIndex(index: any): boolean
	return type(index) == "number" and index == index and index % 1 == 0 and index >= 1 and index <= #EmoteConfig.Emotes
end

function EmoteConfig.byIndex(index: any): Emote?
	return if EmoteConfig.isIndex(index) then EmoteConfig.Emotes[index] else nil
end

function EmoteConfig.byName(name: any): Emote?
	for _, emote in EmoteConfig.Emotes do
		if emote.Name == name then
			return emote
		end
	end
	return nil
end

function EmoteConfig.indexOf(name: any): number?
	for index, emote in EmoteConfig.Emotes do
		if emote.Name == name then
			return index
		end
	end
	return nil
end

-- Option `index`'s centre in design px from the wheel's centre (screen axes: x right, y down).
function EmoteConfig.optionOffset(index: number): Vector2
	local wheel = EmoteConfig.Wheel
	local angle = -math.pi / 2 + (index - 1) * 2 * math.pi / #EmoteConfig.Emotes
	return Vector2.new(math.cos(angle) * wheel.RadiusX, math.sin(angle) * wheel.RadiusY)
end

-- The option a stick points at (stick axes: x right, y UP, as Thumbstick2 reports them), nil inside the deadzone.
function EmoteConfig.optionAt(stick: Vector2, deadzone: number?): number?
	if stick.Magnitude < (deadzone or EmoteConfig.Wheel.StickDeadzone) then
		return nil
	end
	local count = #EmoteConfig.Emotes
	local step = 2 * math.pi / count
	-- screen angle (y down) measured from the top option, clockwise
	local angle = math.atan2(-stick.Y, stick.X) + math.pi / 2
	local slot = math.floor(angle / step + 0.5) % count
	return slot + 1
end

local function outBack(x: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end
EmoteConfig.outBack = outBack

-- The wheel's look `elapsed` seconds after it was told to open (open = true) or close: its scale and opacity (0..1).
function EmoteConfig.pop(elapsed: number, open: boolean): (number, number)
	local wheel = EmoteConfig.Wheel
	local u = math.clamp(elapsed / wheel.PopSeconds, 0, 1)
	local from = wheel.PopFrom
	if open then
		return from + (1 - from) * outBack(u), u
	end
	return from + (1 - from) * (1 - u), 1 - u
end

-- How much of the pose shows `elapsed` seconds into an emote of `duration` seconds (eases in and out).
function EmoteConfig.weight(elapsed: number, duration: number): number
	if elapsed < 0 or elapsed >= duration then
		return 0
	end
	local fadeIn = math.clamp(elapsed / EmoteConfig.FadeIn, 0, 1)
	local fadeOut = math.clamp((duration - elapsed) / EmoteConfig.FadeOut, 0, 1)
	local w = math.min(fadeIn, fadeOut)
	return w * w * (3 - 2 * w)
end

-- The emote a pair of replicated attributes means at `now` (server time), and the seconds into it; nil when none,
-- unknown, or over.
function EmoteConfig.active(name: any, at: any, now: number): (Emote?, number)
	local emote = EmoteConfig.byName(name)
	if emote == nil or type(at) ~= "number" or at ~= at then
		return nil, 0
	end
	local elapsed = now - at
	if elapsed < -EmoteConfig.ClockSkew or elapsed >= emote.Duration then
		return nil, 0
	end
	return emote, math.max(elapsed, 0)
end

-- Why an emote may NOT start (nil = it may). Reasons: "BadIndex", "NotDeployed", "Dead", "Phase", "Form", "TooSoon".
function EmoteConfig.startRefusal(ctx: StartContext): string?
	if not EmoteConfig.isIndex(ctx.Index) then
		return "BadIndex"
	elseif ctx.Deployed ~= true then
		return "NotDeployed"
	elseif ctx.Alive ~= true then
		return "Dead"
	elseif ctx.Phase == nil or EmoteConfig.Phases[ctx.Phase] ~= true then
		return "Phase"
	elseif ctx.State == nil or EmoteConfig.StartStates[ctx.State] ~= true then
		return "Form"
	elseif ctx.LastStart ~= nil and ctx.Now - ctx.LastStart < EmoteConfig.MinInterval then
		return "TooSoon"
	end
	return nil
end

-- Why a playing emote must END now (nil = it keeps playing). Reasons: "NotDeployed", "Dead", "Form", "Hit".
function EmoteConfig.endReason(ctx: KeepContext): string?
	if ctx.Deployed ~= true then
		return "NotDeployed"
	elseif ctx.Alive ~= true then
		return "Dead"
	elseif ctx.State == nil or EmoteConfig.KeepStates[ctx.State] ~= true then
		return "Form"
	elseif ctx.Hit then
		return "Hit"
	end
	return nil
end

return table.freeze(EmoteConfig)
