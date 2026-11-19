--!strict
--[[
	Preview — Studio-only fake data for the match HUD (UIController DevBridge "Scene"): a preview folder
	shaped like ReplicatedStorage (Combatants / Teams / PaintOwners, match and player attributes) plus an
	Events BindableEvent, bound through the SAME Bindings and Store as the live game, so a scene exercises
	the production path. Scenes (16 combatants, 8 v 8, Team Deathmatch on Tidewater Plaza):

	  Round    the HUD mid-round: scores, timer, kill bar (viewer #3), feed (a gun, a special, the sea, the
	           grenade, the sniper: Chat 42), hits, ammo
	  Outside  the viewer ranks #16: slot 10 shows them with "#16"
	  Death    the viewer splatted by a sniper (SplattedScreen, RESPAWN NOW)
	  Map      Round + the stage map held open
	  Results  results with two leavers (LEFT), MVP, XP / coins (options.Scores = { a, b }, default 87 - 100);
	           (match end build, 2026-10-09) with the Showcase the server adds, so it plays the round-end show
	           (MVP shot, team bars, top 5) when MatchEndConfig.Enabled and its screens are bound;
	           (2026-10-22, map voting D6) options.VoteAfter = s into the results when the vote opens over the show's
	           last shot (the podium hold; live: 20.35), options.RoundAfter = s after that when the next round clears it
	  (Chat 43) Ending  the round end end to end: TIME'S UP! / FINISH! (options.Kind), the Results phase
	           options.ResultsAfter s later (default 2.6): JUDGING, the race with the drums, the board
	  Voting   the map vote (3 options, live counts, the viewer's vote, every voter's avatar icon: Voters);
	           (2026-10-22, map voting; build/CONTRACT.md) one option per classic mode as the server sends them:
	           TidewaterPlaza:CaptureTheFlag (REPLAY!), TestingMap:TeamDeathmatch (the viewer's), TidewaterPlaza:FreeForAll;
	           options.MapOnly = today's map-only options (the V1 rollback); options.Match = Source "Match" (a match
	           server's vote); options.Seconds = the seconds left (default 8)
	  Reveal   the vote locked with its winner (WinnerOptionId + WinnerMapId: CTF on Tidewater Plaza)
	  (Chat 38) Hurt     Round + damage arcs from three attackers around the camera (hits repeat for
	                     options.Seconds, default 8) + LOW INK
	            NoInk    Round with an empty magazine and an empty tank (NO INK)
	            Reload   Round with an empty magazine and ink left (RELOAD + the reload key)
	  (2026-10-06) options.Remaining: the round's seconds left (default 125; 8 shows the final countdown)
	Never used outside Studio; nothing here reaches the server.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Bindings = require(script.Parent.Bindings)
local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

local ATTR = Keys.CombatantAttributes

type Hud = {
	SetSource: (self: any, source: any) -> (),
	SetPreviewMap: (self: any, open: boolean) -> (),
	ShowCallout: (self: any, kind: string, data: any) -> (),
}

export type Preview = {
	Scene: (self: Preview, name: string?, options: any) -> { [string]: any },
	Fire: (self: Preview, name: string, payload: any) -> (),
	Destroy: (self: Preview) -> (),
	_hud: Hud,
	_parent: Instance,
	_folder: Folder?,
}

local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")

local NAMES = {
	"You",
	"Matt0860",
	"carlos",
	"olilyo151",
	"ninjabruh",
	"Chloe516",
	"CAMPS_Star08",
	"potatoPotato442",
	"Moon_og",
	"ava_og",
	"LiamBorn",
	"NightKillerYT",
	"SkyRunner22",
	"bubblez",
	"Kai_Dash",
	"TacoTuesday9",
}
-- kills, deaths, assists per id (the viewer is id 1)
local STATS = {
	{ 9, 4, 3 },
	{ 14, 6, 2 },
	{ 11, 7, 5 },
	{ 8, 8, 1 },
	{ 7, 3, 6 },
	{ 6, 9, 2 },
	{ 5, 5, 4 },
	{ 5, 6, 1 },
	{ 4, 7, 3 },
	{ 3, 2, 2 },
	{ 3, 8, 0 },
	{ 2, 4, 5 },
	{ 2, 9, 1 },
	{ 1, 3, 0 },
	{ 1, 6, 2 },
	{ 0, 5, 1 },
}

local Preview = {}

local function setAttributes(target: Instance, attributes: { [string]: any })
	for name, value in attributes do
		target:SetAttribute(name, value)
	end
end

-- (2026-10-06) the round's seconds left: options.Remaining, else 125
local function remainingOf(options: any): number
	return if type(options) == "table" and type(options.Remaining) == "number" then options.Remaining else 125
end

local function build(self: Preview, scene: string, options: any): Folder
	local old = self._folder
	if old ~= nil then
		old:Destroy()
	end
	local folder = Bindings.ensurePreviewFolder(self._parent)
	self._folder = folder
	local now = Workspace:GetServerTimeNow()
	local teams = folder:FindFirstChild(Keys.Instances.TeamsFolder) :: Folder
	local palette: { { Name: string, Color: Color3 } } = { { Name = "Lime", Color = LIME }, { Name = "Magenta", Color = MAGENTA } }
	for teamId, info in palette do
		local team = Instance.new("Folder")
		team.Name = tostring(teamId)
		setAttributes(team, { TeamId = teamId, DisplayName = info.Name, Color = info.Color })
		team.Parent = teams
		local owner = Instance.new("Color3Value")
		owner.Name = tostring(teamId)
		owner.Value = info.Color
		owner.Parent = folder:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	end
	local localPlayer = Players.LocalPlayer
	local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	for id, name in NAMES do
		local stats = STATS[id]
		local kills = stats[1]
		if scene == "Outside" and id == 1 then
			kills = 0
		end
		local record = Instance.new("Folder")
		record.Name = tostring(id)
		setAttributes(record, {
			[ATTR.Id] = id,
			[ATTR.Kind] = if id == 1 then "Player" else "Bot",
			[ATTR.DisplayName] = if id == 1 and localPlayer ~= nil then localPlayer.DisplayName else name,
			[ATTR.TeamId] = if id % 2 == 1 then 1 else 2,
			[ATTR.PaintOwnerId] = if id % 2 == 1 then 1 else 2,
			[ATTR.Kills] = kills,
			[ATTR.Deaths] = stats[2],
			[ATTR.Assists] = stats[3],
			[ATTR.Alive] = not (id == 6 or id == 9),
			[ATTR.HP] = 200,
			[ATTR.MaxHP] = 200,
			[ATTR.AvatarUserId] = if id == 1 and localPlayer ~= nil then localPlayer.UserId elseif id == 2 then 1 elseif id == 3 then 156 else 0,
		})
		if id == 1 then
			setAttributes(record, {
				[ATTR.HP] = 128,
				[ATTR.Ink] = 62,
				[ATTR.MaxInk] = 100,
				[ATTR.ActiveSlot] = 1,
				[ATTR.Ammo] = 23,
				[ATTR.MagSize] = 30,
				[ATTR.WeaponId] = "InkAK",
				[ATTR.WeaponPrimary] = "InkAK",
				[ATTR.WeaponSecondary] = "InkPistol",
				[ATTR.WeaponUtility] = "InkGrenade",
				[ATTR.SpecialId] = "TidalSlam",
				[ATTR.SpecialCharge] = 0.68,
				[ATTR.SpecialReady] = false,
			})
			if scene == "Death" then
				-- (Chat 40) 5 s; (2026-10-11, respawn grace) then RESPAWN NOW, the automatic respawn AutoGrace s later
				setAttributes(record, {
					[ATTR.Alive] = false,
					[ATTR.HP] = 0,
					[ATTR.RespawnReadyAt] = now + 5,
					[ATTR.RespawnAt] = now + 5 + PlayerConfig.Respawn.RespawnNow.AutoGrace,
				})
			end
			-- (Chat 38) the ink warning scenes; the viewer's UserId (their vote icon's team ink)
			if localPlayer ~= nil then
				setAttributes(record, { [ATTR.UserId] = localPlayer.UserId })
			end
			if scene == "Hurt" then
				setAttributes(record, { [ATTR.Ink] = 17, [ATTR.HP] = 96 })
			elseif scene == "NoInk" then
				setAttributes(record, { [ATTR.Ink] = 0, [ATTR.Ammo] = 0 })
			elseif scene == "Reload" then
				setAttributes(record, { [ATTR.Ink] = 58, [ATTR.Ammo] = 0 })
			end
		end
		-- (2026-10-17, InkShot death screen) the Death scene's killer (#4, the sniper) carries its slots, a skin and some damage,
		-- so the card's gun picture and HP bar have something to show
		if scene == "Death" and id == 4 then
			setAttributes(record, {
				[ATTR.HP] = 118,
				[ATTR.WeaponPrimary] = "InkSniper",
				[ATTR.WeaponSecondary] = "InkPistol",
				[ATTR.WeaponUtility] = "InkGrenade",
				[ATTR.SkinPrimary] = "Default",
			})
		end
		record.Parent = combatants
	end
	local match = folder:FindFirstChild("Match") :: Folder
	setAttributes(match, {
		MatchId = "preview-" .. scene,
		MatchPhase = if scene == "Results" or scene == "Voting" or scene == "Reveal" then "Results" elseif scene == "Ending" then "Ended" else "Playing",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		MatchEndsAt = now + remainingOf(options),
	})
	local player = folder:FindFirstChild("Player") :: Folder
	setAttributes(player, { CombatantId = 1, Deployed = true, LoadoutIndex = 1 })
	return folder
end

function Preview.new(hud: Hud, parent: Instance): Preview
	return {
		Scene = Preview.Scene,
		Fire = Preview.Fire,
		Destroy = Preview.Destroy,
		_hud = hud,
		_parent = parent,
		_folder = nil,
	}
end

function Preview.Fire(self: Preview, name: string, payload: any)
	local folder = self._folder
	local events = if folder ~= nil then folder:FindFirstChild("Events") else nil
	if events ~= nil and events:IsA("BindableEvent") then
		events:Fire(name, payload)
	end
end

-- (match end build, 2026-10-09) the main weapon each line-up rank holds in previews
local SHOW_WEAPONS = { "InkAK", "InkSniper", "InkShotgun", "InkBurstRifle", "InkRPG" }
-- (top 3 show, t3-server, 2026-10-21) each combatant's lifetime splats once the match is granted (Showcase Lifetime;
-- LifetimeAdd = its splats this match); carlos (#3, a bot, rank 2 here) has none, so its plate folds that line
local SHOW_LIFETIME: { [number]: number } = { [1] = 1066, [2] = 2417, [4] = 52, [5] = 731 }

-- (match end build, 2026-10-09) The Showcase the server adds to the results (MatchMachine._finishRows): the top 5
-- by match score with their awards, the MVP and the team totals. Shared.Modes.MatchScore / Accolades when the
-- place has them, else the default weights and the fallback award. (top 3 show, 2026-10-21) Plus each entry's
-- Lifetime / LifetimeAdd (SHOW_LIFETIME) and the Spot on Tidewater (AlphaStage, Shared/Maps/Top3Spots).
local function showcase(rows: { any }): any
	local modes = ReplicatedStorage.Shared:FindFirstChild("Modes")
	local scoreModule = if modes ~= nil then modes:FindFirstChild("MatchScore") else nil
	local awardModule = if modes ~= nil then modes:FindFirstChild("Accolades") else nil
	local MatchScore: any = if scoreModule ~= nil and scoreModule:IsA("ModuleScript") then require(scoreModule) :: any else nil
	local Accolades: any = if awardModule ~= nil and awardModule:IsA("ModuleScript") then require(awardModule) :: any else nil
	local ranked = {}
	for _, row in rows do
		if row.Left ~= true then
			local stats = { Kills = row.Kills, Assists = row.Assists, Deaths = row.Deaths, Captures = 0 }
			local score = if MatchScore ~= nil
				then MatchScore.score(stats)
				else math.max(0, 100 * row.Kills + 50 * row.Assists - 25 * row.Deaths)
			table.insert(ranked, { Row = row, Score = score })
		end
	end
	table.sort(ranked, function(a: any, b: any): boolean
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return a.Row.CombatantId < b.Row.CombatantId
	end)
	local top = {}
	for rank = 1, math.min(5, #ranked) do
		local row = ranked[rank].Row
		local stats = {
			Kills = row.Kills,
			Deaths = row.Deaths,
			Assists = row.Assists,
			Captures = 0,
			Returns = 0,
			Headshots = if rank == 2 then 4 else 0,
			Dominations = if rank == 1 then 2 else 0,
			BestStreak = 8 - rank,
			Score = ranked[rank].Score,
			IsMvp = rank == 1,
		}
		local awards, values = { "Top5" }, { 0 }
		if Accolades ~= nil then
			awards, values = Accolades.pick(stats)
		end
		table.insert(top, {
			CombatantId = row.CombatantId,
			TeamId = row.TeamId,
			Rank = rank,
			Score = ranked[rank].Score,
			Kills = row.Kills,
			Deaths = row.Deaths,
			Assists = row.Assists,
			Captures = 0,
			Returns = 0,
			Headshots = stats.Headshots,
			Dominations = stats.Dominations,
			BestStreak = stats.BestStreak,
			WeaponId = SHOW_WEAPONS[rank],
			Awards = awards,
			AwardValues = values,
			DisplayName = row.DisplayName,
			Lifetime = SHOW_LIFETIME[row.CombatantId],
			LifetimeAdd = if SHOW_LIFETIME[row.CombatantId] ~= nil then row.Kills else nil,
		})
	end
	local teams = {}
	for teamId = 1, 2 do
		local totals = { TeamId = teamId, Kills = 0, Assists = 0, Deaths = 0, Captures = 0 }
		for _, row in rows do
			if row.TeamId == teamId then
				totals.Kills += row.Kills
				totals.Assists += row.Assists
				totals.Deaths += row.Deaths
			end
		end
		table.insert(teams, totals)
	end
	return {
		Version = 1,
		Mvp = if top[1] ~= nil and top[1].Score > 0 then top[1].CombatantId else nil,
		Top = top,
		Teams = teams,
		Spot = "AlphaStage", -- (top 3 show) Tidewater's Alpha deck
	}
end

-- (Chat 43) `matchId` = the scene's match (the HUD shows only the current round's results); `scores` = the
-- two team scores (default 87 - 100, team 2 at the limit)
local function results(now: number, matchId: string?, scores: { number }?): any
	local a = if scores ~= nil and type(scores[1]) == "number" then scores[1] else 87
	local b = if scores ~= nil and type(scores[2]) == "number" then scores[2] else 100
	local rows = {}
	for id, stats in STATS do
		table.insert(rows, {
			CombatantId = id,
			TeamId = if id % 2 == 1 then 1 else 2,
			Score = stats[1],
			Kills = stats[1],
			Deaths = stats[2],
			Assists = stats[3],
			TurfPoints = 0,
			Medals = if id == 2 then { "MVP" } else {},
			Left = id == 12 or id == 15,
		})
	end
	-- A leaver the client never saw (joined after they left): the result names them.
	table.insert(rows, {
		CombatantId = 40,
		TeamId = 2,
		Score = 3,
		Kills = 3,
		Deaths = 1,
		Assists = 0,
		TurfPoints = 0,
		Medals = {},
		Left = true,
		DisplayName = "EarlyLeaver",
	})
	return {
		MatchId = matchId or "preview-results",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		DurationPlayed = 600 - (now % 1),
		Winner = if a == b
			then { Kind = "Draw", Reason = "Tie" }
			else { Kind = "Team", TeamId = if a > b then 1 else 2, Reason = if math.max(a, b) >= 100 then "Score limit" else "Most splats" },
		Teams = { { TeamId = 1, Score = a }, { TeamId = 2, Score = b } },
		Combatants = rows,
		Showcase = showcase(rows), -- (match end build)
	}
end

--[[
	(2026-10-22, map voting; build/CONTRACT.md "Data contract") The fake RotationStateChanged of a vote: Voting (open
	options.Seconds more, default 8) or, `reveal`, Loading with the winner. One option per classic mode in the order drawn
	(CTF, TDM, FFA: D2 / D18), each on a map, CTF on the map just played wearing REPLAY! (D5), the viewer on TDM, CTF
	winning; options.MapOnly = today's map-only options (the V1 rollback), options.Match = Source "Match" (D1). Voters
	(Chat 31 / 38): real Roblox accounts for headshots, the viewer on their card.
]]
local function previewVote(now: number, reveal: boolean, options: any): { [string]: any }
	local me = if Players.LocalPlayer ~= nil then Players.LocalPlayer.UserId else -1
	local endsAt = if reveal then now - 0.5 else now + (if type(options) == "table" and type(options.Seconds) == "number" then options.Seconds else 8)
	local vote: { [string]: any }
	if type(options) == "table" and options.MapOnly == true then
		vote = {
			Options = {
				{ MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Votes = 4, Voters = { 1, 156, 261, 1312 } },
				{ MapId = "TestingMap", DisplayName = "Testing Map", Votes = 2, Voters = { 4418, me } },
				{ MapId = "CoralDocks", DisplayName = "Coral Docks", Votes = 1, Voters = { 7337 } },
			},
			EndsAt = endsAt,
			MyVote = "TestingMap",
			WinnerMapId = if reveal then "TidewaterPlaza" else nil,
		}
	else
		vote = {
			Options = {
				{ Id = "TidewaterPlaza:CaptureTheFlag", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", DisplayName = "Tidewater Plaza", Replay = true, Votes = 4, Voters = { 1, 156, 261, 1312 } },
				{ Id = "TidewaterPlaza:TeamDeathmatch", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 2, Voters = { 4418, me } },
				-- (2026-11-17, Pick A Map) the real arcade trio: FFA plays on Testing Map only (MatchVote, 11-12)
				{ Id = "TestingMap:FreeForAll", MapId = "TestingMap", ModeId = "FreeForAll", DisplayName = "Testing Map", Votes = 1, Voters = { 7337 } },
			},
			EndsAt = endsAt,
			MyVote = "TidewaterPlaza:TeamDeathmatch",
			WinnerOptionId = if reveal then "TidewaterPlaza:CaptureTheFlag" else nil,
			WinnerMapId = if reveal then "TidewaterPlaza" else nil,
		}
	end
	return {
		Phase = if reveal then "Loading" else "Voting",
		MapId = "TidewaterPlaza",
		-- after the lock the state names the next round (the winner's mode)
		ModeId = if reveal and vote.WinnerOptionId ~= nil then "CaptureTheFlag" else "TeamDeathmatch",
		Deployed = true,
		Vote = vote,
		Source = if type(options) == "table" and options.Match == true then "Match" else nil,
	}
end

function Preview.Scene(self: Preview, name: string?, options: any): { [string]: any }
	local scene = name or "Round"
	local hud = self._hud
	local folder = build(self, scene, options)
	hud:SetSource(Bindings.preview(folder))
	hud:SetPreviewMap(scene == "Map")
	local now = Workspace:GetServerTimeNow()
	local matchId = "preview-" .. scene
	local phase = if scene == "Results" or scene == "Voting" or scene == "Reveal" then "Results" elseif scene == "Ending" then "Ended" else "Playing"
	-- (Chat 43) options.Scores = { a, b } for the results / the round end (default 87 - 100)
	local scores: { number }? = if type(options) == "table" and type(options.Scores) == "table" then options.Scores else nil
	self:Fire("MatchStateChanged", {
		MatchId = matchId,
		Phase = phase,
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		MatchEndsAt = now + remainingOf(options),
		Overtime = false,
		Data = { ScoreLimit = 100, TeamType = "Teams" },
	})
	local combatantScores = {}
	for id, stats in STATS do
		table.insert(combatantScores, { Id = id, Score = stats[1] })
	end
	self:Fire("MatchScoreUpdated", {
		MatchId = matchId,
		Hidden = false,
		Teams = if scene == "Ending" and scores ~= nil
			then { { Id = 1, Score = scores[1] }, { Id = 2, Score = scores[2] } }
			else { { Id = 1, Score = 345 }, { Id = 2, Score = 290 } },
		Combatants = combatantScores,
	})
	local roundLike = scene == "Round" or scene == "Outside" or scene == "Map" or scene == "Death"
	local overlays = scene == "Hurt" or scene == "NoInk" or scene == "Reload" -- (Chat 38)
	if roundLike or overlays then
		-- (Chat 42) one line per kind of source: a gun, a special (pictogram), the sea with nobody to credit
		-- (cause + skull), the grenade (its model), the sniper; no headshot marks.
		local feed: { { Killer: number?, Victim: number, Kind: string, Id: string? } } = {
			{ Killer = 2, Victim = 5, Kind = "Weapon", Id = "InkAK" },
			{ Killer = 1, Victim = 4, Kind = "Special", Id = "TidalSlam" },
			{ Killer = nil, Victim = 10, Kind = "Environment", Id = nil },
			{ Killer = 4, Victim = 3, Kind = "Bomb", Id = "InkGrenade" },
			{ Killer = 7, Victim = 12, Kind = "Weapon", Id = "InkSniper" },
		}
		for index, line in feed do
			self:Fire("CombatantEliminated", {
				VictimId = line.Victim,
				KillerId = line.Killer,
				AssistIds = {},
				SourceKind = line.Kind,
				WeaponId = if line.Kind == "Weapon" then line.Id elseif line.Kind == "Bomb" then "InkAK" else nil,
				SubWeaponId = if line.Kind == "Bomb" then line.Id else nil,
				SpecialId = if line.Kind == "Special" then line.Id else nil,
				Position = Vector3.zero,
				ServerTime = now - 5 + index,
			})
		end
		local camera = Workspace.CurrentCamera
		if camera ~= nil then
			local base = camera.CFrame.Position + camera.CFrame.LookVector * 30
			self:Fire("CombatFeedback", { VictimId = 4, Amount = 34, Damage = 34, Killed = false, Blocked = false, Position = base + Vector3.new(-3, 2, 0), Zone = "Body" })
			self:Fire("CombatFeedback", { VictimId = 4, Amount = 60, Damage = 60, Killed = true, Blocked = false, Position = base + Vector3.new(2, 4, 0), Zone = "Head" })
		end
		hud:ShowCallout("OneMinute", nil) -- (2026-10-06) the designer's "1 Minute Left!" call-out
	end
	if scene == "Hurt" then
		-- (Chat 38) three attackers around the camera: an AK in front-left, a sniper on the right, a
		-- shotgun behind; their hits repeat so the arcs stay up for a while
		local seconds = if type(options) == "table" and type(options.Seconds) == "number" then options.Seconds else 8
		local folder0 = folder
		task.spawn(function()
			local started = os.clock()
			local beat = 0
			while os.clock() - started < seconds and self._folder == folder0 do
				local camera = Workspace.CurrentCamera
				if camera ~= nil then
					local look = camera.CFrame.LookVector
					local flat = Vector3.new(look.X, 0, look.Z)
					flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
					local origin = camera.CFrame.Position
					local function around(degrees: number, distance: number): Vector3
						local rotated = CFrame.fromAxisAngle(Vector3.yAxis, -math.rad(degrees)):VectorToWorldSpace(flat)
						return origin + rotated * distance
					end
					self:Fire("DamageTaken", { AttackerId = 4, Amount = 34, SourcePosition = around(-35, 30), SourceKind = "Weapon" })
					if beat % 3 == 0 then
						self:Fire("DamageTaken", { AttackerId = 8, Amount = 120, SourcePosition = around(95, 45), SourceKind = "Weapon" })
					end
					if beat % 2 == 0 then
						self:Fire("DamageTaken", { AttackerId = 10, Amount = 16, SourcePosition = around(180, 12), SourceKind = "Weapon" })
					end
				end
				beat += 1
				task.wait(0.45)
			end
		end)
	end
	if scene == "Death" then
		self:Fire("CombatantEliminated", {
			VictimId = 1,
			KillerId = 4,
			AssistIds = { 2 },
			SourceKind = "Weapon",
			WeaponId = "InkSniper",
			Position = Vector3.zero,
			ServerTime = now,
		})
	end
	if scene == "Results" or scene == "Voting" or scene == "Reveal" then
		self:Fire("MatchResults", results(now, matchId, scores))
		self:Fire("RewardGranted", { Xp = 340, Currency = 60, Lines = {}, LeveledUp = false })
		self:Fire("PlayerDataSync", { Level = 12, Xp = 800, XpToNextLevel = 2000 })
	end
	if scene == "Ending" then
		-- (Chat 43) the round end end to end: the callout now (options.Kind "TimesUp" | "Finish"), the results
		-- phase options.ResultsAfter seconds later (default 2.6, like MatchConfig Ended)
		local kind = if type(options) == "table" and options.Kind == "Finish" then "Finish" else "TimesUp"
		local after = if type(options) == "table" and type(options.ResultsAfter) == "number" then options.ResultsAfter else 2.6
		self:Fire("RotationStateChanged", { Phase = "Round", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Deployed = true })
		self:Fire("Notify", { Kind = "Callout", Text = if kind == "Finish" then "FINISH!" else "TIME'S UP!", Data = { Id = kind } })
		local ownFolder = folder
		task.delay(after, function()
			if self._folder ~= ownFolder then
				return -- another scene took over
			end
			self:Fire("MatchStateChanged", {
				MatchId = matchId,
				Phase = "Results",
				ModeId = "TeamDeathmatch",
				MapId = "TidewaterPlaza",
				Overtime = false,
				Data = { ScoreLimit = 100, TeamType = "Teams" },
			})
			self:Fire("MatchResults", results(Workspace:GetServerTimeNow(), matchId, scores))
			self:Fire("RewardGranted", { Xp = 340, Currency = 60, Lines = {}, LeveledUp = false })
			self:Fire("PlayerDataSync", { Level = 12, Xp = 800, XpToNextLevel = 2000 })
			self:Fire("RotationStateChanged", { Phase = "Results", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Deployed = true })
		end)
	end
	if scene == "Results" then
		self:Fire("RotationStateChanged", {
			Phase = "Results",
			MapId = "TidewaterPlaza",
			ModeId = "TeamDeathmatch",
			Deployed = true,
		})
		-- (2026-10-22, map voting D6) options.VoteAfter: the vote opens over the show's last shot (the podium hold), and
		-- options.RoundAfter seconds later the next round clears it (the hold ends)
		local voteAfter = if type(options) == "table" and type(options.VoteAfter) == "number" then options.VoteAfter else nil
		if voteAfter ~= nil then
			local ownFolder = folder
			task.delay(voteAfter, function()
				if self._folder ~= ownFolder then
					return -- another scene took over
				end
				local voteOptions = { Seconds = 10, MapOnly = options.MapOnly, Match = options.Match }
				self:Fire("RotationStateChanged", previewVote(Workspace:GetServerTimeNow(), false, voteOptions))
				local roundAfter = if type(options.RoundAfter) == "number" then options.RoundAfter else nil
				if roundAfter ~= nil then
					task.delay(roundAfter, function()
						if self._folder == ownFolder then
							self:Fire("RotationStateChanged", { Phase = "Round", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Deployed = true })
						end
					end)
				end
			end)
		end
	elseif scene == "Voting" or scene == "Reveal" then
		-- (2026-10-22, map voting) the options with modes (previewVote)
		self:Fire("RotationStateChanged", previewVote(now, scene == "Reveal", options))
	end
	return { Scene = scene, Folder = folder:GetFullName() }
end

function Preview.Destroy(self: Preview)
	local folder = self._folder
	if folder ~= nil then
		folder:Destroy()
		self._folder = nil
	end
end

return Preview
