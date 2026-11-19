"""Applies the matchmaking (mm-tp) edits to ReplicatedFirst.LoadingScreen (the core): before/LoadingScreen.lua ->
code/LoadingScreen.lua. Every edit is an exact string that must occur once (the multi_edit rule), so a re-run on a
changed source fails loudly instead of guessing.  python3 patch_core.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent
src = (ROOT / "before" / "LoadingScreen.lua").read_text()

EDITS = [
    # 1. the header: the new API
    (
        """	(which also takes "Tap" and "Shoot" for v2's easter eggs). LoadingScreen.Style() / .TemplateName().
	Owner: loading screen build, 2026-10-10.
]]""",
        """	(which also takes "Tap" and "Shoot" for v2's easter eggs). LoadingScreen.Style() / .TemplateName().
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md) the trip to a match
	server and back. V2 screens take options.Variant: "Teleport" (the teleport screen, Client.UI.TeleportScreen: never the
	join's screen, no events), "Match" (arriving on a match server: the stages Join, Boot, Save, Roster, Pictures) or
	"Return" (arriving back on a lobby server); options.Hint (the TeleportData) and options.Arriving (the copy
	TeleportService:GetArrivingTeleportGui() returned: the new screen takes over from it). No Variant = today's join.
	  LoadingScreen.StartArrival(options) -> Screen?   a new join's screen once the last one is gone (the Studio trip)
	  LoadingScreen.NewTeleport(options) -> Screen?    a V2 screen in the Teleport variant (nil: Style V1 / no parts)
	  LoadingScreen.SetRoster(roster)   .Variant() -> string?   .ReleaseRevealBlur()   .Started : RBXScriptSignal
	  LoadingScreen.MatchStages; Progress.new(stages?) (each state keeps its own stage list)
	DevBridge adds "Teleport" { Hint?, Phase? }, "Arrive" { Variant?, Hint?, Hold? } and "Roster" <roster>.
	Owner: loading screen build, 2026-10-10.
]]""",
    ),
    # 2. the Match variant's stages + the state keeps its own list
    (
        """LoadingScreen.Stages = Stages

export type StageState = { Fraction: number, Done: boolean, TimedOut: boolean, ActiveAt: number?, DoneAt: number? }
export type ProgressState = { Stages: { [string]: StageState }, Late: string?, LateUntil: number }""",
        """LoadingScreen.Stages = Stages

-- (2026-10-20, matchmaking) arriving on a match server (Variant "Match"): no lobby; the Roster stage waits for the
-- match's players (LoadingController reports it from MatchRosterReady / MatchRosterExpected; the server fills the
-- empty seats with bots after its 20 s wait, so 25 s at most)
local MatchStages: { StageSpec } = {
	{ Name = "Join", Weight = 0.25, Timeout = nil, Status = "Joining the match..." },
	{ Name = "Boot", Weight = 0.15, Timeout = 30, Status = "Starting up..." },
	{ Name = "Save", Weight = 0.25, Timeout = 20, Status = "Fetching your save...", Late = "Your save is taking a while..." },
	{ Name = "Roster", Weight = 0.20, Timeout = 25, Status = "Waiting for players..." },
	{ Name = "Pictures", Weight = 0.15, Timeout = 6, Status = "Loading..." },
}
LoadingScreen.MatchStages = MatchStages

export type StageState = { Fraction: number, Done: boolean, TimedOut: boolean, ActiveAt: number?, DoneAt: number? }
export type ProgressState = { Stages: { [string]: StageState }, Late: string?, LateUntil: number, Specs: { StageSpec }? }""",
    ),
    (
        """function Progress.new(): ProgressState
	local state: ProgressState = { Stages = {}, Late = nil, LateUntil = -math.huge }
	for _, spec in Stages do""",
        """-- (2026-10-20) `stages`: the list this state follows (default Stages; the Match variant passes MatchStages)
function Progress.new(stages: { StageSpec }?): ProgressState
	local specs = stages or Stages
	local state: ProgressState = { Stages = {}, Late = nil, LateUntil = -math.huge, Specs = specs }
	for _, spec in specs do""",
    ),
    (
        """	local timedOut = {}
	local before = true
	for _, spec in Stages do""",
        """	local timedOut = {}
	local before = true
	for _, spec in state.Specs or Stages do""",
    ),
    (
        """	local total = 0
	for _, spec in Stages do
		total += spec.Weight * state.Stages[spec.Name].Fraction""",
        """	local total = 0
	for _, spec in state.Specs or Stages do
		total += spec.Weight * state.Stages[spec.Name].Fraction""",
    ),
    (
        """function Progress.complete(state: ProgressState): boolean
	for _, spec in Stages do""",
        """function Progress.complete(state: ProgressState): boolean
	for _, spec in state.Specs or Stages do""",
    ),
    (
        """		return state.Late :: string
	end
	for _, spec in Stages do""",
        """		return state.Late :: string
	end
	for _, spec in state.Specs or Stages do""",
    ),
    # 3. the options the variants take (documented in V2)
    (
        """	Rare: boolean?,
	TemplateV2: ScreenGui?,
}""",
        """	Rare: boolean?,
	TemplateV2: ScreenGui?,
	-- (2026-10-20, matchmaking; V2 only) see LoadingScreen.V2's header
	Variant: string?, -- nil (the join) | "Teleport" | "Match" | "Return"
	Hint: { [string]: any }?, -- the TeleportData (display only)
	Arriving: ScreenGui?, -- GetArrivingTeleportGui()'s copy: the new screen takes over from it
	MinSeconds: number?,
}""",
    ),
    # 4. the Started signal
    (
        """LoadingScreen.Beat = beatEvent.Event -- (beat: "Burst" | "Zoom") the outro's hits, for sounds (LoadingController)
""",
        """LoadingScreen.Beat = beatEvent.Event -- (beat: "Burst" | "Zoom") the outro's hits, for sounds (LoadingController)
-- (2026-10-20, matchmaking) a new join's screen became current (Start, StartArrival): LoadingController attaches to it
local startedEvent = Instance.new("BindableEvent")
LoadingScreen.Started = startedEvent.Event
""",
    ),
    # 5. CORE: the Match stages; newScreen: a V1 fallback drops an arriving copy (V1 can't take over from it)
    (
        """CORE.ReducedMotion = reducedMotion -- (2026-10-12) v2 follows the core's switch (HonorReducedMotion)""",
        """CORE.ReducedMotion = reducedMotion -- (2026-10-12) v2 follows the core's switch (HonorReducedMotion)
CORE.MatchStages = MatchStages -- (2026-10-20, matchmaking) the Match variant's stages""",
    ),
    (
        """		return (require(module) :: any).new(options, CORE)
	end
	return LoadingScreen.new(options)
end""",
        """		return (require(module) :: any).new(options, CORE)
	end
	local screen = LoadingScreen.new(options)
	-- (2026-10-20, matchmaking) v1 has no arrival look: its own screen covers, the arriving copy goes
	local arriving = if options ~= nil then options.Arriving else nil
	if arriving ~= nil then
		pcall(function()
			(arriving :: ScreenGui):Destroy()
		end)
	end
	return screen
end""",
    ),
    # 6. DevBridge: Teleport / Arrive / Roster
    (
        """		elseif command == "Destroy" then
			if current ~= nil then
				(current :: Screen):Destroy()
			end
			return true
		end
		error("LoadingScreen.DevBridge: unknown command " .. tostring(command), 2)""",
        """		elseif command == "Destroy" then
			if current ~= nil then
				(current :: Screen):Destroy()
			end
			return true
		elseif command == "Teleport" then
			-- (2026-10-20, matchmaking) a teleport screen in PlayerGui (a preview: Destroy it from the result's Gui)
			local screen = LoadingScreen.NewTeleport({ Hint = args.Hint, Dev = args.Dev })
			if screen ~= nil and args.Phase == "Joining" then
				(screen :: any):SetSolid(true)
			end
			return screen
		elseif command == "Arrive" then
			-- (2026-10-20, matchmaking) an arrival screen whose stages are all done after Hold s (default 2.5)
			local old = current
			if old ~= nil and not old:IsDone() then
				old:Destroy()
			end
			current = nil
			local screen = LoadingScreen.StartArrival({
				Variant = if args.Variant == "Return" then "Return" else "Match",
				Hint = if type(args.Hint) == "table" then args.Hint else { Kind = args.Variant or "Match" },
				Fake = tonumber(args.Hold) or 2.5,
				Watch = false,
				Dev = args.Dev,
			})
			return screen ~= nil
		elseif command == "Roster" then
			LoadingScreen.SetRoster(args)
			return LoadingScreen.Inspect()
		end
		error("LoadingScreen.DevBridge: unknown command " .. tostring(command), 2)""",
    ),
    # 7. Start fires Started; the new entry points
    (
        """	local screen = newScreen(options)
	current = screen
	installDevBridge()
	return screen
end""",
        """	local screen = newScreen(options)
	current = screen
	installDevBridge()
	startedEvent:Fire()
	return screen
end

-- (2026-10-20, matchmaking) A new join's screen while this client is already in (the Studio trip's arrival on the
-- simulated match server, or back in the lobby): allowed once the last screen is gone. Same options as Start
-- (Variant "Match" / "Return", Hint, Arriving). Returns it, or nil while a screen is still up.
function LoadingScreen.StartArrival(options: Options?): Screen?
	if current ~= nil and not (current :: Screen):IsDone() then
		return nil
	end
	local screen = newScreen(options)
	current = screen
	installDevBridge()
	startedEvent:Fire()
	return screen
end

-- (2026-10-20, matchmaking) The teleport screen's look (Client.UI.TeleportScreen): a V2 screen in the Teleport variant,
-- never the join's screen (no Revealing / Done / Beat). nil when Style is V1 or the template has no teleport parts.
function LoadingScreen.NewTeleport(options: Options?): Screen?
	if LoadingScreen.Style() ~= "V2" then
		return nil
	end
	local template = script.Parent:FindFirstChild("LoadingGuiV2")
	if template == nil or template:GetAttribute("TeleportParts") == nil then
		return nil
	end
	local o: { [string]: any } = table.clone((options or {}) :: any)
	o.Variant = "Teleport"
	local module = script:FindFirstChild("V2") :: ModuleScript
	return (require(module) :: any).new(o, CORE)
end

-- (2026-10-20, matchmaking) The current screen's variant: "Match" / "Return" / nil (a join)
function LoadingScreen.Variant(): string?
	local screen = current :: any
	return if screen ~= nil and not screen:IsDone() then screen.Variant else nil
end

-- (2026-10-20, matchmaking) The match's seats for the Match variant's roster (LoadingController, every 0.2 s)
function LoadingScreen.SetRoster(roster: { [string]: any })
	local screen = current :: any
	if screen ~= nil and type(screen.SetRoster) == "function" then
		screen:SetRoster(roster)
	end
end

-- (2026-10-20, matchmaking) The Match variant's reveal leaves the world blurred (14) for the Equip frame; the match flow
-- ends that blur once the frame's own blur is up (it clears by itself after V2.T.MatchBlurHold otherwise)
function LoadingScreen.ReleaseRevealBlur()
	local Lighting = game:GetService("Lighting")
	local blur = Lighting:FindFirstChild("LoadingRevealBlur")
	if blur == nil or not blur:IsA("BlurEffect") or blur:GetAttribute("Releasing") == true then
		return
	end
	blur:SetAttribute("Releasing", true)
	-- eased out, not cut: the Equip frame's own blur holds the world under it
	local tween = game:GetService("TweenService"):Create(blur, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Size = 0 })
	tween.Completed:Connect(function()
		blur:Destroy()
	end)
	tween:Play()
end""",
    ),
]

for old, new in EDITS:
    count = src.count(old)
    assert count == 1, f"expected once, found {count}: {old[:80]!r}"
    src = src.replace(old, new)

(ROOT / "code" / "LoadingScreen.lua").write_text(src)
print("code/LoadingScreen.lua", len(src.encode()), "bytes")
