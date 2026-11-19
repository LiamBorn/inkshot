--!strict
-- Live check of the death goo burst (FXConfig recipe DeathBurst -> ShotVfx:GooBurst; reference/death_vfx/PLAN.md).
-- Use: set MODE, then paste the whole file into execute_luau on the CLIENT datamodel during a playtest you started,
-- deployed (Watch: in a bot round). It returns a plain-text report and never errors: failed reads and anything off are
-- listed under "problems". Read-only apart from Play's bursts: it never calls SetTier, Freeze or ClearTrace (ClearTrace
-- also zeroes the Played / Skipped counts).
-- MODE "Watch" (default) holds the call for WATCH_SECONDS and measures the round as it plays:
--   * frame time from RenderStepped dt (Heartbeat if RenderStepped won't connect): frames, p50 / p95 / max ms;
--   * peaks of live goo bits (against the tier's goo budget), impact globs, drips and carried trails: ShotVfx:GetStats()
--     through WeaponController DevBridge "State".Renderer.Vfx, read every SAMPLE_EVERY s, not every frame (the Invoke
--     costs), each read with an FXController "Trace" poll;
--   * deltas: FXController "Stats" Played / Skipped .DeathBurst (skipped = past the FX tier's EffectDistance), then the
--     renderer's GooBursts (only bursts within Lod.Thin = 150 studs of the camera: farther ones draw no goo and are not
--     counted), GooThinned (past 70 studs, or the tier's MaxBursts already showing), GooSpawned (goo bits = heads +
--     beads, checked against EXPECT) and BlobsSpawned (impact globs: shots; the new DeathBurst throws none, the old one
--     9 + a ring of 16);
--   * each DeathBurst the trace saw, by distance from the camera (the trace keeps 256 entries, Studio only);
--   * Fallbacks (should be none) and both tiers.
-- MODE "Play": FXController DevBridge "Play" "DeathBurst" every PLAY_EVERY s for PLAY_SECONDS, CHEST_LIFT over the floor
--   hit ~PLAY_DISTANCE studs ahead of the camera (the floor ray only sees Workspace.ActiveMap, or anything but your
--   character without one), on the floor's normal, in your team's ink. The first burst plays and is checked (goo
--   bursts +1, bits, impact globs +0) before the call returns "playing for N s: capture now"; the rest play on a
--   task.spawn thread that measures like Watch, then prints its report to the output (get_console_output) and keeps it
--   in _G.DeathLiveCheckPlay.Report for a later execute_luau (`return _G.DeathLiveCheckPlay.Report`, the way
--   run_suite_bg collects; nil = still playing). A second Play is refused while one runs.
-- What Play can't show: FXController:Play forwards only Color (or OwnerId / CombatantId), Normal, Direction, Radius,
--   Scale, Silent, Local and Volume. It drops AltColor, GroundAt, Airborne and CameraSafe, so a Play burst is one-tone
--   (the strings in the victim's ink need a real kill: splat a bot), never camera-safe (needs your own death) and never
--   airborne; its ripple finds the floor through FXController's own ground probe. (It drops Critical too, but the
--   DeathBurst recipe is Critical itself: no frame-budget culling either way.)
-- Also: FXController "SetTier" doesn't reach the goo (the renderer's ShotVfx follows the GraphicsQuality setting and the
--   Roblox graphics level, re-read every 2 s). A failing PlayInkGoo is only logged at Debug level by FXController's
--   playInk: here it shows as DeathBurst played nearby with goo bursts +0. Real deaths in the window count too.
local MODE = "Watch" -- "Watch" | "Play"
local WATCH_SECONDS = 20 -- keep it under ~25: a longer execute_luau call times out (see run_suite_bg)
local PLAY_SECONDS = 12
local PLAY_EVERY = 1.2 -- seconds between Play bursts (one is gone in ~0.95 s)
local PLAY_DISTANCE = 14 -- studs ahead of the camera, level (stops 1.5 short of a wall)
local CHEST_LIFT = 2.8 -- studs over the floor hit: a standing victim's chest
local PLAY_TAIL = 1.2 -- Play: seconds still measured after the plays stop
local SAMPLE_EVERY = 0.25 -- seconds between renderer stats reads
local FLOOR_REACH = 60 -- studs the Play floor ray looks down
local LOD_FULL, LOD_THIN = 70, 150 -- ShotVfxConfig.GooBursts.Death.Lod (studs from the camera): full goo / thin / none
-- by the renderer's tier (ShotVfxConfig 2026-10-09, GooBursts.Death x Quality[tier].Goo): goo bits in a full burst
-- (strings x (head + beads)), in a thinned one (half the strings), and the live goo budget (Goo.MaxLive)
local EXPECT: { [string]: { number } } = {
	High = { 84, 42, 260 }, -- 12 x 7, 6 x 7 (MaxLive 260 since the preview: three full bursts fit)
	Medium = { 40, 20, 140 }, -- 8 x 5, 4 x 5
	Low = { 15, 9, 60 }, -- 5 x 3, 3 x 3
}
local FALLBACK_INK = Color3.fromHex("#ff8a14") -- Play's ink when yours can't be found (not deployed)
local PLAY_KEY = "DeathLiveCheckPlay" -- the _G slot of a Play run: { Running, Until, Report }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
if player == nil then
	return "no LocalPlayer: run this with execute_luau on the Client datamodel of a running playtest"
end
if MODE ~= "Watch" and MODE ~= "Play" then
	return ('MODE must be "Watch" or "Play" (got %q)'):format(MODE)
end
local me = player :: Player
local G = _G :: any

-- failed reads: one line per label, with a count
type Failure = { Count: number, Error: string }
local failures: { [string]: Failure } = {}
local failureOrder: { string } = {}
local resets: { string } = {}

local function fail(label: string, problem: any)
	local entry = failures[label]
	if entry ~= nil then
		entry.Count += 1
	else
		failures[label] = { Count = 1, Error = tostring(problem) }
		table.insert(failureOrder, label)
	end
end

local function bridge(controller: string): BindableFunction?
	local scripts = me:FindFirstChild("PlayerScripts")
	local client = if scripts ~= nil then scripts:FindFirstChild("Client") else nil
	local controllers = if client ~= nil then client:FindFirstChild("Controllers") else nil
	local module = if controllers ~= nil then controllers:FindFirstChild(controller) else nil
	local found = if module ~= nil then module:FindFirstChild("DevBridge") else nil
	if found ~= nil and found:IsA("BindableFunction") then
		return found :: BindableFunction
	end
	return nil
end

-- Every DevBridge call goes through here: a failure is noted under `label` and gives nil.
local function invoke(controller: string, label: string, command: string, a: any?, b: any?): any
	local found = bridge(controller)
	if found == nil then
		fail(label, controller .. " has no DevBridge (Studio playtest clients only)")
		return nil
	end
	local target = found :: BindableFunction
	local ok, result = pcall(function(): any
		return target:Invoke(command, a, b)
	end)
	if not ok then
		fail(label, result)
		return nil
	end
	return result
end

local function num(stats: any, key: string): number?
	if type(stats) ~= "table" then
		return nil
	end
	local value = stats[key]
	return if type(value) == "number" then value else nil
end

-- How much a counter grew (nil when a read is missing); one that went down was reset mid-window: count from the reset.
local function grew(before: number?, after: number?, label: string): number?
	if before ~= nil and after ~= nil then
		if after < before then
			table.insert(resets, label)
			return after
		end
		return after - before
	end
	return nil
end

local function show(value: number?): string
	return if value ~= nil then "+" .. tostring(value) else "n/a"
end

local function vec(v: Vector3): string
	return ("(%.1f, %.1f, %.1f)"):format(v.X, v.Y, v.Z)
end

local function join(list: any): string
	local parts: { string } = {}
	if type(list) == "table" then
		for _, item in list do
			table.insert(parts, tostring(item))
		end
	end
	return table.concat(parts, ", ")
end

-- the renderer's ShotVfx before its first use (ProjectileRenderer makes it lazily): every counter 0
local NO_VFX = table.freeze({ Goo = 0, GooSpawned = 0, GooBursts = 0, GooThinned = 0, BlobsSpawned = 0, Blobs = 0, Drips = 0, Carried = 0 })

-- ShotVfx:GetStats() through WeaponController's DevBridge "State" (nil: the read failed).
local function readVfx(): any
	local state = invoke("WeaponController", "WeaponController State", "State")
	if type(state) ~= "table" then
		return nil
	end
	local renderer = state.Renderer
	if type(renderer) ~= "table" then
		fail("WeaponController State", "no Renderer stats in it")
		return nil
	end
	return if type(renderer.Vfx) == "table" then renderer.Vfx else NO_VFX
end

local function readFx(): any
	local stats = invoke("FXController", "FXController Stats", "Stats")
	return if type(stats) == "table" then stats else nil
end

-- DeathBurst in FXController stats' Played / Skipped (nil: no stats; no key: never counted, 0).
local function deathCount(stats: any, map: string): number?
	if type(stats) ~= "table" or type(stats[map]) ~= "table" then
		return nil
	end
	local value = stats[map].DeathBurst
	return if type(value) == "number" then value else 0
end

------------------------------------------------------------------------------------------------
-- The measured window
------------------------------------------------------------------------------------------------

type Death = { At: number, Position: Vector3, Distance: number? }

local startedAt = os.clock()
local frames: { number } = {}
local frameSource = "RenderStepped"
local frameConnection: RBXScriptConnection? = nil
local fx0: any = nil
local vfx0: any = nil
local peaks: { [string]: number } = { Goo = 0, Blobs = 0, Drips = 0, Carried = 0 }
local deaths: { Death } = {}
local traceRead = false -- a Trace poll answered
local playThread: thread? = nil -- Play's background thread, once spawned

local function notePeaks(vfx: any)
	if type(vfx) ~= "table" then
		return
	end
	for key, best in peaks do
		local value = num(vfx, key)
		if value ~= nil and value > best then
			peaks[key] = value
		end
	end
end

-- New DeathBurst entries of FXController's trace since the window opened, each with its distance from the camera now.
local function pollTrace()
	local list = invoke("FXController", "FXController Trace", "Trace", SAMPLE_EVERY + 1)
	local now = os.clock()
	if type(list) ~= "table" then
		return
	end
	traceRead = true
	local camera = workspace.CurrentCamera
	local eye: Vector3? = if camera ~= nil then camera.CFrame.Position else nil
	for _, entry in list do
		if type(entry) == "table" and entry.Effect == "DeathBurst" and typeof(entry.Position) == "Vector3" and type(entry.Ago) == "number" then
			local at = now - entry.Ago
			local position = entry.Position :: Vector3
			local seen = at < startedAt - 0.05 -- from before the window
			if not seen then
				for _, death in deaths do
					if death.Position == position and math.abs(death.At - at) < 0.1 then
						seen = true
						break
					end
				end
			end
			if not seen then
				table.insert(deaths, {
					At = at,
					Position = position,
					Distance = if eye ~= nil then (position - eye).Magnitude else nil,
				})
			end
		end
	end
end

local function sample()
	notePeaks(readVfx())
	pollTrace()
end

-- Opens the window: the before reads and the frame timer (it disconnects itself `seconds` + 10 s on, should the run
-- thread die before finish).
local function begin(seconds: number)
	startedAt = os.clock()
	fx0 = readFx()
	vfx0 = readVfx()
	notePeaks(vfx0)
	local hardStop = startedAt + seconds + 10
	local function onFrame(dt: number)
		table.insert(frames, dt)
		local connection = frameConnection
		if connection ~= nil and os.clock() > hardStop then
			connection:Disconnect()
		end
	end
	local ok, connection = pcall(function(): RBXScriptConnection
		return RunService.RenderStepped:Connect(onFrame)
	end)
	if not ok then
		fail("RenderStepped (frames timed on Heartbeat instead)", connection)
		frameSource = "Heartbeat"
		ok, connection = pcall(function(): RBXScriptConnection
			return RunService.Heartbeat:Connect(onFrame)
		end)
	end
	if ok then
		frameConnection = connection
	else
		fail("frame timer", connection)
	end
end

------------------------------------------------------------------------------------------------
-- Play
------------------------------------------------------------------------------------------------

-- Your team's ink, as FXController finds it: Combatants.<your id>.PaintOwnerId -> PaintOwners.<owner> (else the team's
-- Color, else FALLBACK_INK).
local function teamInk(): (Color3, string)
	local id = me:GetAttribute("CombatantId")
	local combatants = ReplicatedStorage:FindFirstChild("Combatants")
	local record = if type(id) == "number" and combatants ~= nil then combatants:FindFirstChild(tostring(id)) else nil
	if record ~= nil then
		local owner = record:GetAttribute("PaintOwnerId")
		local owners = ReplicatedStorage:FindFirstChild("PaintOwners")
		local value = if type(owner) == "number" and owner > 0 and owners ~= nil then owners:FindFirstChild(tostring(owner)) else nil
		if value ~= nil and value:IsA("Color3Value") then
			return (value :: Color3Value).Value, "PaintOwners." .. tostring(owner)
		end
		local team = record:GetAttribute("TeamId")
		local teams = ReplicatedStorage:FindFirstChild("Teams")
		local folder = if type(team) == "number" and teams ~= nil then teams:FindFirstChild(tostring(team)) else nil
		local color = if folder ~= nil then folder:GetAttribute("Color") else nil
		if typeof(color) == "Color3" then
			return color :: Color3, "Teams." .. tostring(team) .. " Color"
		end
	end
	return FALLBACK_INK, "fallback: no combatant ink (not deployed?)"
end

-- The floor ~PLAY_DISTANCE studs ahead of the camera (level, short of a wall): its point, its normal, what the ray saw.
local function floorAhead(): (Vector3?, Vector3?, string)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil, nil, "no camera"
	end
	local frame = camera.CFrame
	local ahead = Vector3.new(frame.LookVector.X, 0, frame.LookVector.Z)
	if ahead.Magnitude < 0.05 then
		ahead = Vector3.new(frame.UpVector.X, 0, frame.UpVector.Z) -- looking straight down: the screen's top is ahead
	end
	if ahead.Magnitude < 1e-3 then
		return nil, nil, "the camera has no level forward"
	end
	ahead = ahead.Unit
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local map = workspace:FindFirstChild("ActiveMap")
	local seen = "ActiveMap"
	if map ~= nil then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
	else
		seen = "any part (no ActiveMap)"
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = {}
		local character = me.Character
		if character ~= nil then
			table.insert(exclude, character)
		end
		params.FilterDescendantsInstances = exclude
	end
	local eye = frame.Position
	local reach = PLAY_DISTANCE
	local wall = workspace:Raycast(eye, ahead * PLAY_DISTANCE, params)
	if wall ~= nil then
		reach = math.max(wall.Distance - 1.5, 0)
	end
	local hit = workspace:Raycast(eye + ahead * reach, Vector3.new(0, -FLOOR_REACH, 0), params)
	if hit == nil then
		return nil, nil, ("no floor within %g studs under the point %.0f studs ahead (%s)"):format(FLOOR_REACH, reach, seen)
	end
	return hit.Position, hit.Normal, seen
end

local playCount = { Shown = 0, Culled = 0, Failed = 0, NoFloor = 0 }

-- One DeathBurst through FXController's DevBridge "Play" (Position, Normal, Color: Play would drop AltColor). Returns a
-- line for the report and Play's answer (true shown, false culled or FXController not started, nil failed / no floor).
local function playOnce(ink: Color3): (string, any)
	local floor, normal, seen = floorAhead()
	if floor == nil then
		playCount.NoFloor += 1
		return "no burst: " .. seen, nil
	end
	local at = (floor :: Vector3) + Vector3.new(0, CHEST_LIFT, 0)
	local shown = invoke("FXController", "FXController Play", "Play", "DeathBurst", { Position = at, Normal = normal, Color = ink })
	if shown == true then
		playCount.Shown += 1
	elseif shown == false then
		playCount.Culled += 1
	else
		playCount.Failed += 1
	end
	local character = me.Character
	local apart = if character ~= nil
		then ("%.1f studs from your character"):format((character:GetPivot().Position - at).Magnitude)
		else "no character"
	return ("Play -> %s at %s (floor normal %s via %s; %s)"):format(tostring(shown), vec(at), vec(normal or Vector3.yAxis), seen, apart), shown
end

-- Samples every SAMPLE_EVERY s until `untilAt`; with `ink`, also plays a DeathBurst every PLAY_EVERY s before `playUntil`.
local function run(untilAt: number, ink: Color3?, playUntil: number)
	local nextSample = os.clock() + SAMPLE_EVERY
	local nextPlay = if ink ~= nil then startedAt + PLAY_EVERY else math.huge
	while os.clock() < untilAt do
		task.wait(math.max(math.min(nextSample, nextPlay, untilAt) - os.clock(), 0))
		local now = os.clock()
		if now >= nextPlay then
			if ink ~= nil and now < playUntil then
				playOnce(ink)
				nextPlay = math.max(nextPlay + PLAY_EVERY, now + PLAY_EVERY / 2) -- no catch-up bursts after a hitch
			else
				nextPlay = math.huge
			end
		end
		if now >= nextSample then
			sample()
			nextSample = now + SAMPLE_EVERY
		end
	end
end

------------------------------------------------------------------------------------------------
-- Report
------------------------------------------------------------------------------------------------

local function percentile(sorted: { number }, share: number): number
	return sorted[math.clamp(math.ceil(share * #sorted), 1, #sorted)]
end

local function tierOf(vfx: any): string?
	return if type(vfx) == "table" and type(vfx.Tier) == "string" then vfx.Tier else nil
end

-- Closes the window (frame timer off, the after reads) and writes the report.
local function finish(title: string, extra: { string }): string
	local connection = frameConnection
	if connection ~= nil then
		connection:Disconnect()
		frameConnection = nil
	end
	local elapsed = math.max(os.clock() - startedAt, 1e-3)
	local fx1 = readFx()
	local vfx1 = readVfx()
	notePeaks(vfx1)
	pollTrace()
	local lines = { title }
	for _, line in extra do
		table.insert(lines, line)
	end

	if #frames > 0 then
		local sorted = table.clone(frames)
		table.sort(sorted)
		table.insert(lines, ("frames (%s dt): %d in %.1f s (%.0f fps): p50 %.1f ms, p95 %.1f ms, max %.1f ms"):format(
			frameSource,
			#sorted,
			elapsed,
			#sorted / elapsed,
			percentile(sorted, 0.5) * 1000,
			percentile(sorted, 0.95) * 1000,
			sorted[#sorted] * 1000
		))
	else
		table.insert(lines, ("frames (%s dt): none recorded"):format(frameSource))
	end

	local played = grew(deathCount(fx0, "Played"), deathCount(fx1, "Played"), "Played")
	local skipped = grew(deathCount(fx0, "Skipped"), deathCount(fx1, "Skipped"), "Skipped")
	local near, mid, far = 0, 0, 0
	for _, death in deaths do
		local distance = death.Distance
		if distance ~= nil then
			if distance <= LOD_FULL then
				near += 1
			elseif distance <= LOD_THIN then
				mid += 1
			else
				far += 1
			end
		end
	end
	local traced = if traceRead
		then ("trace saw %d: %d within %g studs of the camera, %d at %g-%g (thin goo), %d past %g (no goo)"):format(
			#deaths, near, LOD_FULL, mid, LOD_FULL, LOD_THIN, far, LOD_THIN)
		else "trace n/a"
	-- the plays: FXController's Played count, else the trace's
	local plays = if played ~= nil then played elseif traceRead then #deaths else nil
	table.insert(lines, ("DeathBurst: played %s, skipped %s (past the FX tier's EffectDistance); %s"):format(show(played), show(skipped), traced))

	local bursts = grew(num(vfx0, "GooBursts"), num(vfx1, "GooBursts"), "GooBursts")
	local thinned = grew(num(vfx0, "GooThinned"), num(vfx1, "GooThinned"), "GooThinned")
	local bits = grew(num(vfx0, "GooSpawned"), num(vfx1, "GooSpawned"), "GooSpawned")
	local blobs = grew(num(vfx0, "BlobsSpawned"), num(vfx1, "BlobsSpawned"), "BlobsSpawned")
	local tierName = tierOf(vfx1)
	local expect = if tierName ~= nil then EXPECT[tierName] else nil
	local check = ""
	if expect ~= nil and bursts ~= nil and thinned ~= nil and bits ~= nil and bursts > 0 then
		local wanted = (bursts - thinned) * expect[1] + thinned * expect[2]
		check = (" (%s: %d full x %d + %d thin x %d = %d%s)"):format(
			tostring(tierName), bursts - thinned, expect[1], thinned, expect[2], wanted, if wanted == bits then "" else ": MISMATCH")
	end
	table.insert(lines, ("goo: bursts %s (thinned %s), bits %s%s; impact globs spawned %s"):format(show(bursts), show(thinned), show(bits), check, show(blobs)))
	table.insert(lines, ("live peaks (read every %g s): goo bits %d%s, impact globs %d, drips %d, trails carried %d"):format(
		SAMPLE_EVERY, peaks.Goo, if expect ~= nil then (" of %d budget"):format(expect[3]) else "", peaks.Blobs, peaks.Drips, peaks.Carried))

	local fallbacks = if type(vfx1) == "table" then vfx1.Fallbacks else nil
	local fallbackText = if type(fallbacks) ~= "table" then "n/a" elseif #fallbacks == 0 then "none" else join(fallbacks) .. " (should be none)"
	local fxTier = if type(fx1) == "table" then tostring(fx1.Tier) else "n/a"
	table.insert(lines, ("fallbacks: %s | tiers: fx %s, renderer (goo) %s"):format(fallbackText, fxTier, tierName or "n/a"))

	local problems: { string } = {}
	for _, label in failureOrder do
		local entry = failures[label]
		table.insert(problems, ("%s failed %dx: %s"):format(label, entry.Count, entry.Error))
	end
	if type(vfx1) == "table" and vfx1 ~= NO_VFX and vfx1.GooBursts == nil then
		table.insert(problems, "the renderer's stats have no GooBursts: the live ShotVfx has no goo burst (an InkSync / Rojo overwrite?)")
	end
	if plays ~= nil and plays > 0 and bursts == 0 and (near + mid > 0 or not traceRead) then
		table.insert(problems, ("DeathBurst played (%s within %g studs) with goo bursts +0: no Goo line in the live DeathBurst, or PlayInkGoo fails (FXController logs that at Debug only)"):format(
			if traceRead then tostring(near + mid) else "?", LOD_THIN))
	end
	if #resets > 0 then
		table.insert(problems, "counters went down mid-window (" .. table.concat(resets, ", ") .. "): a ClearTrace or a renderer restart; those count from the reset")
	end
	if tierName ~= nil and type(fx1) == "table" and fx1.Tier ~= tierName then
		table.insert(problems, ("tiers differ (fx %s, renderer %s): a SetTier override? the goo follows the renderer's tier"):format(tostring(fx1.Tier), tostring(tierName)))
	end
	if plays == 0 then
		table.insert(lines, 'note: no DeathBurst in the window: watch longer, closer to a fight, or use MODE = "Play"')
	end
	table.insert(lines, "problems: " .. (if #problems > 0 then table.concat(problems, "; ") else "none"))
	return table.concat(lines, "\n")
end

-- The first Play burst, checked at once: did the goo burst, with the tier's bits, and no loose impact globs?
local function firstVerdict(vfxFirst: any): string
	local bursts = grew(num(vfx0, "GooBursts"), num(vfxFirst, "GooBursts"), "GooBursts")
	local thinned = grew(num(vfx0, "GooThinned"), num(vfxFirst, "GooThinned"), "GooThinned")
	local bits = grew(num(vfx0, "GooSpawned"), num(vfxFirst, "GooSpawned"), "GooSpawned")
	local blobs = grew(num(vfx0, "BlobsSpawned"), num(vfxFirst, "BlobsSpawned"), "BlobsSpawned")
	local tierName = tierOf(vfxFirst)
	local expect = if tierName ~= nil then EXPECT[tierName] else nil
	local text = ("goo bursts %s (thinned %s), bits %s%s, impact globs %s"):format(
		show(bursts),
		show(thinned),
		show(bits),
		if expect ~= nil then (" (%s full burst: %d)"):format(tostring(tierName), expect[1]) else "",
		show(blobs)
	)
	if bursts == 0 then
		text ..= ": NO GOO (no Goo line in the live DeathBurst, or PlayInkGoo fails: FXController logs that at Debug only)"
	end
	return text
end

------------------------------------------------------------------------------------------------
-- Main
------------------------------------------------------------------------------------------------

local function main(): string
	local previous = G[PLAY_KEY]
	local playing = type(previous) == "table" and previous.Running == true and type(previous.Until) == "number" and os.clock() < previous.Until
	if MODE == "Play" then
		if playing then
			return ("a Play run is still going (%.0f s left): wait, then collect it with `return _G.%s.Report`"):format(previous.Until - os.clock(), PLAY_KEY)
		end
		local ink, inkSource = teamInk()
		local header = ("death_live_check Play: DeathBurst every %g s for %g s, ~%g studs ahead of the camera at chest height (+%g), ink #%s (%s)"):format(
			PLAY_EVERY, PLAY_SECONDS, PLAY_DISTANCE, CHEST_LIFT, ink:ToHex(), inkSource)
		G[PLAY_KEY] = { Running = true, Until = os.clock() + PLAY_SECONDS + PLAY_TAIL + 5, Report = nil }
		begin(PLAY_SECONDS + PLAY_TAIL)
		local first, shown = playOnce(ink)
		local verdict = "nothing to check (no burst shown)"
		if shown == true then
			local vfxFirst = readVfx()
			notePeaks(vfxFirst)
			verdict = firstVerdict(vfxFirst)
		end
		playThread = task.spawn(function()
			local ran, problem = pcall(run, startedAt + PLAY_SECONDS + PLAY_TAIL, ink, startedAt + PLAY_SECONDS)
			if not ran then
				fail("play loop", problem)
			end
			local counts = ("plays: %d shown, %d culled (Play returned false), %d failed, %d without a floor"):format(
				playCount.Shown, playCount.Culled, playCount.Failed, playCount.NoFloor)
			local built, report = pcall(finish, "death_live_check Play summary", { header, counts })
			local text = if built then report else "death_live_check Play summary failed: " .. tostring(report)
			G[PLAY_KEY] = { Running = false, Until = 0, Report = text }
			print(text)
		end)
		return table.concat({
			header,
			"first burst: " .. first .. "; " .. verdict,
			"one-tone: FXController:Play drops AltColor (and GroundAt / Airborne / CameraSafe), so no strings in a victim's ink here; two-tone needs a real kill",
			("the summary prints to the output when done and stays in _G.%s.Report"):format(PLAY_KEY),
			("playing for %g s: capture now"):format(PLAY_SECONDS),
		}, "\n")
	end
	begin(WATCH_SECONDS)
	local ran, problem = pcall(run, startedAt + WATCH_SECONDS, nil, 0)
	if not ran then
		fail("watch loop", problem)
	end
	local extra: { string } = {}
	if playing then
		table.insert(extra, "note: a Play run overlapped this window: its bursts are in the counts")
	end
	return finish(("death_live_check Watch: %g s, deployed %s"):format(WATCH_SECONDS, tostring(me:GetAttribute("Deployed"))), extra)
end

local ok, report = pcall(main)
if not ok then
	if playThread == nil then -- nothing left running: stop the frame timer, free the Play slot
		local connection = frameConnection
		if connection ~= nil then
			connection:Disconnect()
		end
		if MODE == "Play" then
			G[PLAY_KEY] = nil
		end
	end
	return "death_live_check failed: " .. tostring(report)
end
return report
