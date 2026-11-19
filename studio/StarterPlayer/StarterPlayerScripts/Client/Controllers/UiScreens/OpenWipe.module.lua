--!strict
--[[
	OpenWipe — (2026-10-13, user request: "Whenever a user is opening a UI frame have the same spawning into a match
	effect/animation go on a players screen when opening up a UI Frame ... make sure to include the exact
	effect/animation"; reference video and notes in reference/ui_frame_open) opening a menu plays the lobby SPAWN's
	wipe: Client/UI/SplatWipe (the respawn's splat wipe), the very module LobbyController.startSplatter plays on SPAWN.
	The player's ink lands over the screen, the screen being opened is put up under the cover, the cover holds for a
	beat, then the splat-shaped hole blasts open on it. Same timings (InkSplat.TimeScale), same ink (LobbyController's
	inkColor: the team's ink in a round, else the paint owner's, else the lobby lime), same covered beat before the
	release (LobbyController's CAMERA_SETTLE, 0.35 s), same splat-in / splat-clear cues.

	UiScreens:Show uses it for the screens whose ScreenPolicy rule has OpenWipe = true (unless the caller asks for a
	transition of its own or passes Wipe = false: going back, re-shows; Wipe = true forces it):
	  OpenWipe.CanOpen(screen) -> boolean    the wipe would play now (switch on, the InkSplatterScreen has
	                                         Screen.SplatWipe, no other transition on it: the deploy / respawn /
	                                         match-end wipe already hides the swap, the screen then just shows)
	  OpenWipe.Open(screen, onCovered, onReveal?, options?) -> boolean   onCovered: put the screen up (covered);
	                                         onReveal: the hole starts opening. Several opens during one cover share
	                                         it (each screen goes up at that cover); an open while the hole is
	                                         already opening starts a new wipe. Both callbacks always run once,
	                                         even when another transition cancels the wipe.
	  OpenWipe.IsPlaying()   OpenWipe.Inspect()   OpenWipe.Stop()   OpenWipe.inkColor()   OpenWipe.style()
	  OpenWipe.GetHandle() -> SplatWipe.Handle?   the running wipe (specs step a Manual one)
	  options { Color, Manual (specs: StepAt drives it), Hold (real s covered before the reveal), Sound (false: no cues),
	            Speed (the wipe's pace; default the Speed attribute) }
	  OpenWipe.speed()   OpenWipe.coverTime() -> real s until covered at that pace (the crate wipe times itself by it)
	Attributes on this module (live switches, read at each open):
	  Enabled  false = the menus open with their old fade / pop again (rollback)
	  Style    "Full" (default) = the whole SPAWN wipe; "Reveal" = only the part in the reference clip: the screen
	           starts covered in ink and the hole blasts open (SplatWipe Skip = coverTime())
	  Hold     real seconds fully covered before the hole opens (default 0.1; 0.35 before 2026-11-06, as on SPAWN)
	  Speed    (2026-11-06, user: "Opening should be a lot quicker"; reference/wipe_speed) how many times faster than
	           SPAWN's old pace the wipe plays (default 3: about 0.8 s from click to open instead of 2.5 s);
	           Speed 1 + Hold 0.35 = the old pace (rollback)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local UiFolder = script.Parent.Parent.Parent.UI
local GooWipe = require(UiFolder.GooWipe)
local InkSplatter = require(UiFolder.InkSplatter)
local SplatWipe = require(UiFolder.SplatWipe)
local UiFx = require(UiFolder.UiFx)

type Callback = () -> ()

export type Options = {
	Color: Color3?,
	Manual: boolean?,
	Hold: number?,
	Sound: boolean?,
	Speed: number?, -- (2026-11-06) the wipe's pace (default: the Speed attribute, else OpenWipe.Speed)
}

export type Style = "Full" | "Reveal"

type Run = {
	Handle: SplatWipe.Handle,
	Covered: { Callback },
	Reveal: { Callback },
	IsCovered: boolean,
	Revealing: boolean,
	Opens: number,
	Style: Style,
}

local OpenWipe = {}

OpenWipe.Hold = 0.1 -- real s covered before the hole opens (2026-11-06; was 0.35, LobbyController's CAMERA_SETTLE)
OpenWipe.Speed = 3 -- (2026-11-06) the wipe plays this many times faster than SPAWN's old pace (the Speed attribute wins)
OpenWipe.LobbyInk = Color3.fromRGB(178, 240, 44) -- LobbyController.Common.LobbyInk (the SPAWN plate's lime)

local run: Run? = nil
local counts = { Played = 0, Shared = 0 }
local lastSkip: string? = nil

function OpenWipe.IsEnabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end

function OpenWipe.style(): Style
	return if script:GetAttribute("Style") == "Reveal" then "Reveal" else "Full"
end

local function holdFor(options: Options?): number
	local given = if options ~= nil then options.Hold else nil
	if type(given) == "number" then
		return math.max(0, given)
	end
	local value = script:GetAttribute("Hold")
	return if type(value) == "number" and value >= 0 then value else OpenWipe.Hold
end

-- (2026-11-06) The wipe's pace: the caller's Speed, else the Speed attribute, else OpenWipe.Speed.
local function speedFor(options: Options?): number
	local given = if options ~= nil then options.Speed else nil
	if type(given) == "number" and given > 0 then
		return given
	end
	local value = script:GetAttribute("Speed")
	return if type(value) == "number" and value > 0 then value else OpenWipe.Speed
end

function OpenWipe.speed(): number
	return speedFor(nil)
end

-- Real seconds from an open until the screen is covered, at the current pace.
function OpenWipe.coverTime(): number
	return SplatWipe.coverTime(OpenWipe.speed())
end

-- The SPAWN wipe's ink (LobbyController's inkColor): the local combatant's team ink, else its paint owner's, else lime.
function OpenWipe.inkColor(): Color3
	local player = Players.LocalPlayer
	local id = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil and id ~= nil then folder:FindFirstChild(tostring(id)) else nil
	if record ~= nil then
		local teamId = record:GetAttribute(Keys.CombatantAttributes.TeamId)
		if type(teamId) == "number" and teamId > 0 then
			local color = UiFx.TeamColor(teamId)
			if color ~= nil then
				return color
			end
		end
		local owner = record:GetAttribute(Keys.CombatantAttributes.PaintOwnerId)
		if type(owner) == "number" and owner > 0 then
			local color = UiFx.PaintOwnerColor(owner)
			if color ~= nil then
				return color
			end
		end
	end
	return OpenWipe.LobbyInk
end

local function runAll(list: { Callback })
	local copy = table.clone(list)
	table.clear(list)
	for _, callback in copy do
		local ok, problem = pcall(callback)
		if not ok then
			warn("[OpenWipe] " .. tostring(problem))
		end
	end
end

local function live(current: Run?): boolean
	return current ~= nil and not current.Handle:IsDone()
end

-- Another transition owns the InkSplatterScreen (SPAWN's wipe, the respawn's, the match end's, the old splatter).
local function busy(): boolean
	if live(run) then
		return false
	end
	return SplatWipe.IsPlaying() or InkSplatter.IsPlaying() or GooWipe.IsPlaying()
end

function OpenWipe.CanOpen(screen: ScreenGui?): boolean
	if not OpenWipe.IsEnabled() then
		lastSkip = "Off"
		return false
	end
	if live(run) then
		return true
	end
	if not SplatWipe.Supports(screen) then
		lastSkip = "NoWipe"
		return false
	end
	if busy() then
		lastSkip = "Busy"
		return false
	end
	return true
end

local function start(screen: ScreenGui, options: Options?): Run
	local style = OpenWipe.style()
	local handle = SplatWipe.Play({
		Color = (if options ~= nil then options.Color else nil) or OpenWipe.inkColor(),
		Screen = screen,
		Manual = if options ~= nil then options.Manual else nil,
		Sound = if options ~= nil then options.Sound else nil,
		Skip = if style == "Reveal" then SplatWipe.coverTime() else nil,
		Speed = speedFor(options),
	})
	local fresh: Run = {
		Handle = handle,
		Covered = {},
		Reveal = {},
		IsCovered = false,
		Revealing = false,
		Opens = 0,
		Style = style,
	}
	local hold = holdFor(options)
	local function reveal()
		if fresh.Revealing then
			return
		end
		fresh.Revealing = true
		handle:Release()
		runAll(fresh.Reveal)
	end
	local function covered()
		if fresh.IsCovered then
			return
		end
		fresh.IsCovered = true
		runAll(fresh.Covered)
		-- as on SPAWN: covered, a beat, then the hole blasts open
		if hold <= 0 then
			reveal()
		else
			task.delay(hold, function()
				if not handle:IsDone() then
					reveal()
				end
			end)
		end
	end
	handle.Covered:Connect(covered)
	handle.Done:Connect(function(_completed: boolean)
		-- done, or cancelled by another transition (it covers the swap): nothing may wait on it
		fresh.IsCovered = true
		fresh.Revealing = true
		runAll(fresh.Covered)
		runAll(fresh.Reveal)
		if run == fresh then
			run = nil
		end
	end)
	run = fresh
	counts.Played += 1
	if handle:IsCovered() and not fresh.IsCovered then
		-- covered inside Play (the Reveal style starts covered): Covered fired before it was connected
		task.defer(covered)
	end
	return fresh
end

function OpenWipe.Open(screen: ScreenGui?, onCovered: Callback, onReveal: Callback?, options: Options?): boolean
	if not OpenWipe.CanOpen(screen) then
		return false
	end
	local current = run
	if current == nil or current.Handle:IsDone() or current.Revealing then
		-- a new wipe (one whose hole is already opening is cut short: SplatWipe plays one at a time)
		current = start(screen :: ScreenGui, options)
	else
		counts.Shared += 1
	end
	local target = current :: Run
	target.Opens += 1
	if onReveal ~= nil then
		table.insert(target.Reveal, onReveal)
	end
	if target.IsCovered then
		runAll({ onCovered }) -- covered and holding: up at once, the hole opens on it
	else
		table.insert(target.Covered, onCovered)
	end
	return true
end

function OpenWipe.IsPlaying(): boolean
	return live(run)
end

-- The running wipe's SplatWipe handle (specs step a Manual one with StepAt).
function OpenWipe.GetHandle(): SplatWipe.Handle?
	local current = run
	return if current ~= nil and live(current) then current.Handle else nil
end

function OpenWipe.Stop()
	local current = run
	if current ~= nil then
		current.Handle:Cancel()
	end
end

function OpenWipe.Inspect(): { [string]: any }
	local current = run
	return {
		Enabled = OpenWipe.IsEnabled(),
		Style = OpenWipe.style(),
		Hold = holdFor(nil),
		Speed = speedFor(nil),
		CoverTime = OpenWipe.coverTime(),
		Playing = live(current),
		Phase = if current ~= nil then current.Handle:GetPhase() else nil,
		Opens = if current ~= nil then current.Opens else 0,
		Played = counts.Played,
		Shared = counts.Shared,
		LastSkip = lastSkip,
	}
end

return OpenWipe
