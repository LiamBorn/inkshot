--!strict
--[[
	ValidationConfig — (audit 2026-11-12, D4 / shared#3) the server's checking tolerances for client-owned movement,
	squid states, shots, throws and melee swings. SERVER ONLY: they moved here from the Shared configs every client
	loads (PlayerConfig.Movement.Validation and .Squid.Validation, WeaponConfig.Framework.Validation,
	SubWeaponConfig.Framework.Validation, MeleeConfig.Server, NetworkConfig.MaxMuzzleOffset), so a client no longer
	reads the exact limits. Pure data (no yields at require), deep-frozen like the configs.
	Two fields stay in Shared because client / Shared code reads them; they are re-read here so a server reader keeps
	one table: Movement.SpeedWindow (Shared/Movement/Slide) and Weapon.IntervalTolerance (ShooterRules). SlideConfig.Server
	and NetworkConfig's Schema / RequestGate bounds stay in Shared (client or Shared code reads them).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

return Immutable.deepFreeze({
	-- was PlayerConfig.Movement.Validation: server sanity checks on client-owned movement (MovementValidationService).
	-- Reports only.
	Movement = {
		HistorySeconds = 2.5, -- position samples kept per combatant (2026-10-12: was 1.5; must cover SustainWindow)
		SpeedTolerance = 1.3, -- allowed = cap * tolerance + slack
		SpeedSlack = 6, -- studs/s
		SpeedStrikes = 2, -- consecutive over-envelope windows before a report
		RecentStateWindow = 1.5, -- momentum from faster states stays allowed this long
		MaxRiseSpeed = 48, -- studs/s upward (swim jump 37.6, ledge pop, slopes)
		TeleportSlack = 16, -- studs added to the per-tick displacement allowance
		TeleportHighFactor = 3, -- displacement beyond this many allowances is a High report
		-- (2026-10-12, live fix: lag stalls; reference/live_fix_movement) seconds of motion a root that froze while
		-- moving (a replication stall) may catch up with at once (was 1: a 1.6 s stall while swimming was pulled
		-- back and dropped a carried flag); longer stalls do not grow the allowance further
		MaxStall = 3,
		TrustedStall = 1, -- the allowance of a root that stood still; a catch-up past it is distrusted (no flag touches)
		StallMoveSpeed = 4, -- studs/s (horizontal): a root that froze slower than this stood still (TrustedStall)
		DropRepeatWindow = 10, -- seconds: a 2nd Medium speed / rise report within it drops a carried flag
		-- (2026-10-12, sustained over-speed) the average horizontal speed over SustainWindow above the window's
		-- fastest envelope (at least the run speed) x SustainTolerance is pulled back (Movement.Speed no longer
		-- promotes to evidence, so a steady speed hack was only logged)
		SustainWindow = 2,
		SustainTolerance = 1.3,
		RollMaxSpeed = 64, -- dodge roll peak (dualies 56)
		HoverTime = 1.5, -- airborne this long without falling HoverMaxDrop is flight
		HoverMinHeight = 3, -- studs above the ground before hover time counts
		HoverMaxDrop = 1,
		GroundedTolerance = 1.2, -- ground within this below the feet counts as grounded
		GroundedStateLeniency = 6, -- grounded-state requests are accepted within this height (latency)
		RecentGroundedWindow = 0.5, -- ...or when grounded this recently
		ProbeLength = 64, -- height-above-ground probe
		SpawnGrace = 1.5, -- seconds without checks after a (re)spawn or server teleport
		-- Chat 06 (latency fix): a falling character that the server sees this close (in time) to
		-- touchdown may already claim a grounded state; the replicated position lags the landing.
		GroundContactTime = 0.35,
		-- Chat 06: the spawn grace lasts until the server first sees the character grounded (+ tail),
		-- at most this long: on a join the replicated character can hang at the spawn height for
		-- seconds while the client loads, although the client already landed.
		SpawnGraceMax = 8,
		SpawnGraceTail = 0.3,
		-- (audit 2026-11-13, decision 8) switches, ON (false = before; bots are never pulled back):
		-- server_match#19: a move inside a spawn's grace past the budget measured from the spawn point (over the whole time
		-- since the spawn) is a teleport, pulled back to the spawn point (it was only distrusted: one free teleport per life)
		GracePullBack = true,
		-- server_match#22: a second flight report without touching the ground pulls back to the last grounded position
		-- (flight was only reported and distrusted)
		FlightPullBack = true,
		-- (audit 2026-11-14, round 8: server_match#50 noclip) switch, OFF (false = today: no wall check). true: continuous client
		-- motion (a moving sample at most NoclipMaxGap after the previous movement: a stall catch-up's straight line is not
		-- its path) whose straight path passes THROUGH solid geometry is a teleport: reported (Movement.Teleport, Medium) and
		-- pulled back to the last validated position. Solid = what the squid collider collides with, at the squid ball's
		-- centre height (grates, rails, characters and non-colliding parts never count); through = the exit face roughly
		-- opposite the entry face (NoclipOppositeDot: not a corner or an edge a chord clipped), or the path ending at least
		-- NoclipMinDepth inside the solid. One raycast per judged sample, a second only after a hit. Bots, grace windows,
		-- exemptions and scripted states: never. A walk-through whose first sample inside lands shallower than
		-- NoclipMinDepth is missed (the next samples start inside the part, which a raycast does not see).
		NoclipCheck = false,
		NoclipMaxGap = 0.25, -- s: a sample at most this long after the previous movement is judged (continuous motion)
		NoclipOppositeDot = -0.7, -- the entry and exit normals' dot at most this: through a wall
		NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face
		-- (audit 2026-11-14, round 8b: the bot validation fast path) switch, OFF (false = today). true: a bot's (server-driven)
		-- sample stops after the base fence: the speed, teleport, stall, flight and spawn-grace checks judge client-owned
		-- motion only (a bot's reports go nowhere, the service never pulls a bot back). Kept for bots: the ground sample
		-- (enemy-ink damage, ink refill), the ink support and its demotions, the base fence, the position history.
		-- MovementValidationService:SetBotFastPath (dev / A-B) overrides it at runtime.
		-- (audit 2026-11-14, round 8b: the bot validation fast path) ON after the 10v10 bot A/B (MovementValidation 1.42 -> 0.62 ms per
		-- frame, nothing visible changed: audit-server playtest_r8/RESULTS.md, row R8-9). false = the rollback.
		BotFastPath = true,
		SpeedWindow = PlayerConfig.Movement.Validation.SpeedWindow, -- stays in Shared (Shared/Movement/Slide reads it)
	},

	-- was PlayerConfig.Squid.Validation: server validation of squid states (MovementValidationService). Latency tolerant,
	-- never trusting.
	Squid = {
		InkRecentWindow = 0.4, -- friendly ink the server saw under the character this recently still counts
		-- Look-ahead (the replicated position trails the client): continuous checks search ahead along
		-- the observed motion for InkLookahead seconds at the observed speed; request checks search as
		-- far as the fastest locomotion could have gone (along the motion, or the facing when still).
		InkLookahead = 0.3,
		InkLookaheadSamples = 6,
		LookaheadMinSpeed = 1, -- studs/s of observed horizontal motion that gives a direction
		InkProbeDepth = 6, -- inked ground this far below the feet counts (deeper: if the fall reaches it in GroundContactTime)
		WallReach = 1.5, -- studs added to the wall probe on the server (the replicated position lags)
		WallProbeDirections = 8, -- compass directions probed for a wall (plus the body facing)
		StateTimeout = 0.75, -- a squid/ink state the server cannot support for this long is demoted
	},

	-- was WeaponConfig.Framework.Validation: server validation tolerances of shots (NetworkConfig holds the transport
	-- bounds).
	Weapon = {
		BurstShots = 3, -- extra shots that may ARRIVE back to back (network bunching)
		-- (2026-10-12, live fix: shots) seconds of arrival gap (a network hiccup) the arrival budget may add on top
		-- of BurstShots, so every shot queued during it passes (= NetworkConfig.MaxClientTimeSkew: older shots fail
		-- ClockSkew anyway); ClientTime spacing still holds the fire rate. Was a fixed 4 intervals (0.26 s Splatling).
		BurstSeconds = 1,
		MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
		InterpolationDelay = 0.05, -- added to the measured latency when rewinding victims (s)
		MuzzleSlack = 2, -- studs on top of Network.MaxMuzzleOffset (below)
		MuzzleHistoryWindow = 0.15, -- extra seconds of the shooter's history searched for the chest
		-- (2026-10-12, live fix: shots) the server's copy of a moving player trails its client (jump pads ~89
		-- studs/s, falls up to 160, dolphin jumps, ping jitter): an origin too far from every chest in the history is
		-- also judged against the newest chest carried along the server-observed velocity (no carry through a wall)
		-- for one-way latency + OriginLeadSlack seconds, at most OriginLeadMax, the carry capped at
		-- OriginLeadMaxDistance studs. Bots have no lead (their positions are the server's).
		OriginLeadSlack = 0.1, -- s on top of the measured one-way latency
		OriginLeadMax = 0.35, -- s: the longest carry
		OriginLeadMaxDistance = 36, -- studs: the carry never reaches further (160 studs/s for 0.225 s)
		OriginLeadVelocitySpan = 0.1, -- s of hit history the carry velocity is measured over
		HistoryDuration = 1.0, -- seconds of hitbox history kept per combatant
		IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)
		-- (audit 2026-11-13, round 5: server_match#43) live projectiles one owner may have at once (ProjectileService): far above normal play
		-- (the busiest weapon, the roller's 9-drop flicks, keeps about 30 in the air); a spawn past it is refused
		MaxActiveProjectilesPerOwner = 128,
	},

	-- was SubWeaponConfig.Framework.Validation: server validation of RequestThrowBomb.
	SubWeapon = {
		MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
		-- (audit 2026-11-13, round 4: shared#16) and by the server's clock: a player's throw must ARRIVE at least this long after their last
		-- accepted one (s; 0 = off, the ClientTime-only check above). Two ClientTimes stamped at opposite edges of the clock
		-- window pass that check while arriving together. 0.15 s under MinThrowInterval for network jitter; BombService checks
		-- it after the live-match GrenadeCooldown, so inside a match the cooldown still answers first
		MinThrowArrival = 0.1,
		MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
		MaxOriginOffset = 6, -- studs between the claimed origin and the server's spawn point (history)
		OriginHistoryWindow = 0.15, -- extra seconds of the thrower's history searched
		-- (2026-10-12, live fix: shots) a player's throw origin too far from the history is also judged against
		-- the newest chest carried along the server-observed velocity (the server's copy trails the client on jump
		-- pads, falls, ping) for one-way latency + OriginLeadSlack s, at most OriginLeadMax, at most
		-- OriginLeadMaxDistance studs; no carry through a wall, none for bots (WeaponConfig Validation has the same)
		OriginLeadSlack = 0.1,
		OriginLeadMax = 0.35,
		OriginLeadMaxDistance = 36,
		OriginLeadVelocitySpan = 0.1,
	},

	-- was MeleeConfig.Server: the server's melee tolerances (WeaponService.Melee).
	Melee = {
		RangeSlack = 0.75, -- studs: positions still differ a little after the rewind
		AngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old
		CooldownSlack = 0.05, -- s: client and server round their clocks differently
	},

	-- was NetworkConfig.MaxMuzzleOffset (the shot origin bound)
	Network = {
		MaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)
	},
})
