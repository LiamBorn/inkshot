--!strict
--[[
	SecurityConfig — suspicion scoring and graded actions for SecurityService.
	(audit 2026-11-12, D4 / shared#2) SERVER ONLY: it moved from ReplicatedStorage.Shared.Config to
	ServerScriptService.Server.Services.SecurityService.SecurityConfig, so clients no longer read the scoring rules (which
	behaviour is never punished, the kick thresholds, the validation slacks). Every reader is a server module.

	The protection is the server rejecting every invalid request (Documentation/SECURITY.md). Scoring
	only decides how to treat a player who KEEPS sending rejected requests, so these numbers are not
	secrets: knowing them does not get a single request accepted.

	Model (SecurityService/SuspicionModel):
	* Each report adds SeverityWeights[severity] * Classes[class].Multiplier to the player's score.
	  The class comes from Categories (exact id), then Prefixes (first match), then DefaultClass.
	* Scores decay exponentially (half of it is forgiven every HalfLife seconds).
	* Burst collapse: reports of one category within Incidents.Window seconds form one incident, and
	  only its first Incidents.CountedReports reports add score. A lag spike that releases 40 queued
	  requests at once is one incident, not 40.
	* Lag tolerance: lag-sensitive classes are scaled down with the player's ping (Lag) and add
	  nothing during Lag.JoinGrace after joining (loading hitches).
	* Caps: a category of a capped class (Lag, Noise) never contributes more than the class Cap to the
	  (decayed) score, so one noisy category alone can reach Watch but never Throttle.
	* (2026-10-12, live fix: lag never freezes or kicks) Non-evidence cap: the non-evidence classes
	  (Lag, Noise) TOGETHER never make up more than NonEvidenceCap of the (decayed) score. It sits below
	  Levels Throttle.Enter, so latency artefacts alone reach Watch at most: only evidence
	  (Plausibility, Integrity, promoted floods) pushes a player to Throttle, Ignore or Kick.
	* Sustained floods: a Promotable category that fills Incidents.CountedReports in
	  Incidents.SustainWindows back-to-back windows is no longer a lag artefact: its further reports
	  weigh as Integrity (uncapped evidence). A spike is one window; a remote flood is every window.
	  (2026-10-12) Categories listed in LagArtefacts are NEVER promoted: a client whose state the server
	  has wrong (a dropped or late state request) trips the same check in every window too.
	* Evidence ("Hard") score: classes with Hard = true plus promoted reports. Kick requires both the
	  total score AND this evidence score, so latency artefacts alone can never kick anyone.
	* (audit 2026-11-12, D4 / server_meta#7) Two kinds of evidence: Kick's MinHardCategories = 2 evidence categories, each
	  with at least HardCategoryMin of (decayed) evidence, unless one of CertainCategories has that much (a server->client
	  remote fired, a debug command from a non-admin: the shipped client never does either). One rule's reports alone (a
	  mashed button's rate limit promoted to a flood, one buggy payload, a teleport) stop at Ignore.
	* Levels have hysteresis (Enter / Exit) and a minimum duration; actions per level in Actions.
	Owner: Chat 24.
]]

local Immutable = require(game:GetService("ReplicatedStorage").Shared.Core.Immutable)

export type Severity = "Info" | "Low" | "Medium" | "High"
export type ClassName = "Lag" | "Noise" | "Plausibility" | "Integrity"
export type LevelName = "Clean" | "Watch" | "Throttle" | "Ignore" | "Kick"

export type ClassPolicy = {
	Multiplier: number, -- scales the severity weight
	LagSensitive: boolean, -- ping discount and join grace apply
	Hard: boolean, -- counts toward the evidence score a kick requires
	Cap: number?, -- most one category of this class may contribute to the decayed score
	Promotable: boolean, -- sustained reports (a flood, not a spike) weigh as Integrity
}

export type LevelPolicy = {
	Name: LevelName,
	Enter: number, -- the level is entered at or above this score ...
	MinHard: number?, -- ... when the evidence score is at least this too
	MinHardCategories: number?, -- (audit 2026-11-12) ... from at least this many evidence categories (CertainCategories: one)
	Exit: number, -- and left below this score (hysteresis, Exit < Enter)
	MinDuration: number?, -- seconds the level is held at least once entered
}

export type PrefixRule = { Prefix: string, Class: ClassName }

-- Validation knobs owned by security (Chat 24B); movement and weapon tuning stay in their configs.
export type ValidationPolicy = {
	Movement: {
		DistrustSeconds: number,
		CorrectionHold: number,
		SpawnGraceCap: number,
		ClientBootGraceCap: number,
		AirCarrySeconds: number,
		FrozenSeconds: number,
		HandBackGrace: number,
	},
	Weapons: {
		TimingSlack: number,
		RewindSlack: number,
		MuzzleLead: number,
		RollGateWindow: number,
		RollSightHeight: number,
	},
	Lobbies: {
		StartCooldown: number,
	},
	Social: {
		MaxInvitesPerTarget: number,
	},
}

export type Policy = {
	Enabled: boolean,
	HalfLife: number,
	SeverityWeights: { [string]: number },
	Classes: { [string]: ClassPolicy },
	Categories: { [string]: ClassName },
	Prefixes: { PrefixRule },
	DefaultClass: ClassName,
	Incidents: { Window: number, CountedReports: number, SustainWindows: number },
	NonEvidenceCap: number?, -- (2026-10-12) most the Hard = false classes add up to together (nil: no cap)
	CertainCategories: { string }?, -- (audit 2026-11-12) one of these alone may meet MinHardCategories
	HardCategoryMin: number?, -- (audit 2026-11-12) the decayed evidence a category needs to count as one (default 10)
	LagArtefacts: { string }?, -- (2026-10-12) category ids never promoted to evidence
	Lag: { DiscountStartMs: number, DiscountFullMs: number, MinFactor: number, JoinGrace: number },
	Levels: { LevelPolicy },
	Actions: {
		EnforceInStudio: boolean,
		Throttle: { RateFactor: number, Exempt: { string } },
		Ignore: { Allowed: { string } },
		Kick: {
			Enabled: boolean,
			Message: string,
			Record: boolean?, -- (audit 2026-11-13, round 5: server_meta#41) a small record per real kick (see the value)
			RecordStore: string?,
			RecordCap: number?,
		},
	},
	Logging: { Interval: number },
	DebugCommands: { AllowInStudio: boolean, AdminUserIds: { number } },
	Validation: ValidationPolicy,
}

local config: Policy = {
	Enabled = true,

	-- Seconds after which half of a score is forgiven.
	HalfLife = 60,

	SeverityWeights = { Info = 0, Low = 1, Medium = 4, High = 10 },

	Classes = {
		-- Latency and UI races with no gameplay upside when rejected: clock skew, stale sequence
		-- numbers, state requests the server could not confirm yet (paint replica behind), a weapon
		-- switch racing a shot, a stale party / lobby UI. Never evidence, never promoted.
		Lag = { Multiplier = 0.5, LagSensitive = true, Hard = false, Cap = 15, Promotable = false },
		-- Rejections an honest client produces now and then under lag (fire-rate bursts after a stall,
		-- muzzle checks against lagging replication, speed after a replication burst, a charge in
		-- flight when the player died, a client frozen in the air) but a cheat produces all the time.
		-- (2026-10-12) Promotable only for the categories not in LagArtefacts (in practice Net.RateLimit).
		Noise = { Multiplier = 0.5, LagSensitive = true, Hard = false, Cap = 25, Promotable = true },
		-- Requests the rules or physics rule out and an honest client practically never sends
		-- (teleports, schema violations, forged party / lobby / inventory requests).
		Plausibility = { Multiplier = 1, LagSensitive = true, Hard = true, Promotable = true },
		-- Impossible for the shipped client: server->client remotes fired, non-table or extra
		-- arguments, server-owned states requested, debug commands from a non-admin on a live server.
		Integrity = { Multiplier = 2.5, LagSensitive = false, Hard = true, Promotable = false },
	},

	-- Exact category ids (reported by the services; Documentation/SECURITY.md lists them all).
	Categories = {
		["Net.Direction"] = "Integrity",
		["Net.Malformed"] = "Integrity",
		["Net.RateLimit"] = "Noise",
		["Net.Schema"] = "Plausibility",
		["Character.StateOwnership"] = "Integrity",
		["Character.StateRequest"] = "Lag",
		["Character.Sequence"] = "Lag",
		["Character.ClockSkew"] = "Lag",
		["Character.Transition"] = "Lag",
		["Character.ServerOwned"] = "Lag",
		["Movement.State"] = "Lag",
		["Movement.Speed"] = "Noise",
		-- Chat 24B: frozen clients are no longer reported (M2), so flight is plausibility evidence.
		["Movement.Flight"] = "Plausibility",
		["Movement.Teleport"] = "Plausibility",
		-- (2026-10-11, base forcefields) inside another team's base zone (pulled back; local collision stops honest clients)
		["Movement.BaseField"] = "Noise",
		["Weapon.Sequence"] = "Lag",
		["Weapon.ClockSkew"] = "Lag",
		["Weapon.NotEquipped"] = "Lag",
		["Weapon.FireBurst"] = "Lag", -- Chat 24B (W5): shots bunched by the network (arrival budget)
		["Weapon.DodgeRoll"] = "Lag",
		["Weapon.FireRate"] = "Noise",
		["Weapon.Muzzle"] = "Noise",
		["Weapon.Charge"] = "Noise",
		["Weapon.Timing"] = "Noise",
		["Weapon.Malformed"] = "Plausibility",
		["Bomb.Sequence"] = "Lag",
		["Bomb.ClockSkew"] = "Lag",
		["Bomb.NotEquipped"] = "Lag",
		["Bomb.Rate"] = "Plausibility",
		["Bomb.Origin"] = "Plausibility",
		["Special.Sequence"] = "Lag",
		["Special.ClockSkew"] = "Lag",
		["Special.NotEquipped"] = "Lag",
		["Special.NotReady"] = "Lag",
		["Special.Action"] = "Lag", -- Chat 24B (SA): an in-special input racing the end of its phase
		["SuperJump.Target"] = "Lag",
		["Objective.Action"] = "Lag",
		["Data.Settings"] = "Lag",
		-- Stale UI after a leader / host change, typos in a lobby code, invite bursts.
		["Queue.NotLeader"] = "Lag",
		["Queue.Rejected"] = "Lag",
		["Party.NotLeader"] = "Lag",
		["Party.InviteSpam"] = "Lag",
		["Party.Rejected"] = "Lag",
		["Lobby.NotHost"] = "Lag",
		["Lobby.CodeGuess"] = "Lag",
		["Lobby.Settings"] = "Lag",
		["Lobby.Rejected"] = "Lag",
		["Security.DebugCommand"] = "Integrity",
	},

	-- First matching prefix wins for categories not listed above.
	Prefixes = {
		{ Prefix = "Movement.", Class = "Noise" },
		{ Prefix = "Weapon.", Class = "Noise" },
		{ Prefix = "Net.", Class = "Plausibility" },
	},

	DefaultClass = "Plausibility",

	Incidents = {
		Window = 2, -- seconds
		CountedReports = 3, -- reports per incident that add score
		SustainWindows = 5, -- back-to-back capped windows before a lag-sensitive category counts as evidence
		-- (never for LagArtefacts, below)
	},

	-- (2026-10-12, live fix: lag never freezes or kicks) Most the non-evidence classes (Lag, Noise) add
	-- up to TOGETHER in the decayed score. Below Levels Throttle.Enter (50): lag alone reaches Watch at most
	-- (logged + telemetry, no action); Throttle, Ignore and Kick need evidence. Before this the per-category
	-- caps did not cap the total: Weapon.Muzzle + Movement.Speed (25 + 25) reached Throttle and three Noise
	-- categories + one Lag category reached Ignore on live servers.
	NonEvidenceCap = 45,
	-- (audit 2026-11-12, D4 / server_meta#7) the categories certain enough to kick alone, and what a category needs to count
	CertainCategories = { "Net.Direction", "Security.DebugCommand" },
	HardCategoryMin = 10,

	-- (2026-10-12, live fix) Categories an honest client produces under latency (ping, jitter, stalls, a
	-- server view or a server state behind the client's). They are NEVER promoted to evidence, however long
	-- they last. Live, an ignored swimmer's dropped state requests left the server on the walking cap, so
	-- MovementValidator reported Movement.Speed every 0.5 s; after 5 windows that was promoted to Integrity
	-- and the player was kicked within ~15-35 s. Weapon reports are refused shots / actions, so a cheat gains
	-- nothing from staying unscored. Movement.Speed is reported but NOT pulled back by MovementValidator (only a
	-- blink past the teleport budget is, as Movement.Teleport evidence): a steady speed hack now stays at Watch
	-- (logged) until the validator corrects over-speed itself (reference/live_fix_security/CHANGES.md).
	-- Lag-class categories are never promoted already (Classes.Lag.Promotable = false); the ones latency
	-- usually causes are listed too, so a later reclassification keeps them safe.
	-- Not listed on purpose: Net.RateLimit (lag delays and bunches traffic but does not raise its average
	-- above the Remotes limits, so 5 over-limit windows back to back are a real flood) and every
	-- Plausibility / Integrity category (their scoring is unchanged).
	-- A new latency-produced category goes here (a "Movement." / "Weapon." id not listed in Categories is
	-- Noise through Prefixes and would be promotable otherwise).
	LagArtefacts = {
		-- movement-rate checks (MovementValidator; the rise check reports "Movement.Speed" too)
		"Movement.Speed",
		"Movement.BaseField",
		"Movement.State",
		-- weapon timing / origin / state races (WeaponService, FireValidator, archetypes, InspectRules)
		"Weapon.Muzzle",
		"Weapon.FireRate",
		"Weapon.FireBurst",
		"Weapon.Timing",
		"Weapon.Charge",
		"Weapon.SemiAuto",
		"Weapon.Ammo",
		"Weapon.Reload",
		"Weapon.Switch",
		"Weapon.Inspect",
		-- clocks
		"Character.ClockSkew",
		"Weapon.ClockSkew",
		"Bomb.ClockSkew",
		"Special.ClockSkew",
	},

	Lag = {
		DiscountStartMs = 200, -- round-trip ping where lag-sensitive weights start to shrink
		DiscountFullMs = 500, -- ping where they reach MinFactor (350 ms -> x0.625)
		MinFactor = 0.25,
		JoinGrace = 20, -- seconds after joining when lag-sensitive reports add nothing
	},

	-- Ascending. Level 0 is "Clean".
	Levels = {
		{ Name = "Watch", Enter = 20, Exit = 10 },
		{ Name = "Throttle", Enter = 50, Exit = 30, MinDuration = 10 },
		{ Name = "Ignore", Enter = 90, Exit = 60, MinDuration = 15 },
		{ Name = "Kick", Enter = 140, MinHard = 60, MinHardCategories = 2, Exit = 100 }, -- (audit 2026-11-12) two kinds
	},

	Actions = {
		-- Studio-safe default: in Studio, levels are computed, logged and sent to telemetry, but Throttle
		-- and Ignore are not applied (the test suites send deliberately bad payloads as the Studio
		-- player). Specs that test enforcement turn this on and restore it. Kicks never happen in Studio.
		EnforceInStudio = false,
		-- Throttle: every message gets this fraction of its Remotes rate limit (burst and refill).
		Throttle = { RateFactor = 0.5, Exempt = { "ClientReady" } },
		-- Ignore: every message except these is dropped before its handler runs.
		-- (2026-10-12, live fix) Movement and aim keep flowing while ignored: a dropped RequestCharacterState left
		-- the server on the old state (walking cap, no wall swim) while the client swam, so every sample became a
		-- new Movement.Speed / Movement.Flight report. Their handlers and validators still check every one.
		-- AimUpdate is cosmetic (other players see where the ignored player looks).
		-- (2026-10-12, live fix: map ready) MapReady only confirms the sender's own client has the round's map: without
		-- it an ignored player's spawn and the round's Loading would wait their full MapWait cap.
		Ignore = {
			Allowed = {
				"ClientReady",
				"RequestPaintSnapshot",
				"RequestLeaveQueue",
				"RequestSaveSettings",
				"RequestSaveKeyBinds", -- (2026-10-15, key rebinding) like the settings
				"RequestCharacterState",
				"AimUpdate",
				"MapReady",
				"MatchLoadedIn", -- (2026-11-08) like MapReady: else an ignored player would hold the round's countdown up to its cap
				-- (2026-11-06, live audit #5) an ignored player can still leave: QUIT MATCH / LOBBY / L (MatchService's own
				-- rules still apply) and the arcade vote's LOBBY option; without them they were stuck until the match ended
				"RequestLeaveMatch",
				"RequestMapVote",
			},
		},
		-- Kick: live servers only. SecurityService never kicks in Studio, whatever this says.
		Kick = {
			Enabled = true,
			Message = "You were disconnected because the server kept receiving requests it could not accept "
				.. "from your game. If you were just playing, please rejoin: a very unstable connection can "
				.. "cause this.",
			-- (audit 2026-11-13, round 5: server_meta#41) true: each real kick also leaves a small record, kept apart from the
			-- profile in the RecordStore DataStore (key = the UserId): { Total = kicks ever, Kicks = the newest RecordCap of
			-- { At = unix time, Category = the top category } }. No ban: nothing reads it to refuse a join. false (the
			-- default, today) = no record. On: a data-deletion request must erase this key too.
			Record = false,
			RecordStore = "InkwaveKicks",
			RecordCap = 20,
		},
	},

	Logging = {
		Interval = 5, -- seconds between log lines per player and category
	},

	-- DebugCommand (Remotes): honoured in Studio, and on live servers only for these UserIds.
	DebugCommands = {
		AllowInStudio = true,
		AdminUserIds = {},
	},

	-- Server validation knobs (Chat 24B, Documentation/SECURITY.md §4). Not scoring: they decide what the
	-- server corrects and trusts, so they are tuned against honest play under latency.
	Validation = {
		Movement = {
			-- M1: after a teleport, a fast speed / rise or a flight report the combatant's position is not
			-- trusted this long (flag touches ignored, a carried flag is dropped).
			DistrustSeconds = 2,
			-- M1: a teleport is pulled back to the last validated position. The pull-back stays pending this
			-- long while the client receives it (positions still on the far side are pulled back silently);
			-- a client still on the far side when it ends is reported again.
			CorrectionHold = 1,
			-- D: the spawn grace that lasts "until the server sees the character grounded" ends after this.
			SpawnGraceCap = 3,
			-- (Chat 28) a player's spawn before its client sent ClientReady (still booting: menus,
			-- controllers) keeps that grace until ClientReady, at most this long after the spawn.
			ClientBootGraceCap = 20,
			-- C: the ground speed envelope carried into the air (dolphin jumps) expires after this.
			AirCarrySeconds = 2.5,
			-- M2: a root that has not moved at all this long is a frozen client (mobile backgrounding, a
			-- stall), not a flying one.
			FrozenSeconds = 1,
			-- S2: grace after a special (Tidal Slam, Ink Tempest) hands the body back to the client (was 1 s
			-- of unvalidated movement).
			HandBackGrace = 0.3,
		},
		Weapons = {
			-- W2 / W7 / W8: a client time anchor (charge start, roller press, dodge, shot) is moved up to
			-- arrival - (measured one-way latency + TimingSlack) when it claims to be older. The latency is
			-- Player:GetNetworkPing() / 2 (never a client claim); the slack absorbs jitter and clock sync.
			TimingSlack = 0.2,
			-- W2: the same bound for lag compensation (projectile catch-up, victim rewind, muzzle history
			-- window), tighter and never beyond NetworkConfig.MaxLagCompensation.
			RewindSlack = 0.1,
			-- W1: a claimed origin may rise above the highest chest the server saw by what a muzzle can
			-- (aiming straight up) plus the weapon MuzzleSlack plus the shooter's vertical speed times this
			-- (the replicated position trails the client's).
			MuzzleLead = 0.25,
			-- W6: the Roller drum's speed gate measures the server-observed feet motion over this window,
			-- and a wall between the drum (this high above the feet) and the victim blocks the contact.
			RollGateWindow = 0.1,
			RollSightHeight = 1.5,
		},
		Lobbies = {
			-- L2: a custom lobby cannot start again this soon after its previous match ended (phase 1
			-- shares the server's only match with the queue, which launches when the server is idle).
			StartCooldown = 20,
		},
		Social = {
			-- P1: live party invites one player may hold from other parties at once (many inviters could
			-- flood one target; each inviter's own limits did not stop that).
			MaxInvitesPerTarget = 5,
		},
	},
}

return Immutable.deepFreeze(config)
