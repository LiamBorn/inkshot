-- audit-server rollback part 13 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part13") or Instance.new("StringValue")
part.Name = "Part13"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.DataService.ItemExists", 490113495, 3572817788, {
	{ [==[⇥self._reading = true
⇥-- (audit 2026-11-13, Lows: server_meta#17) protected like _writeAsync, so _reading always clears (Step starts no flush
⇥-- or refresh while it is set); a throw is a failed read
⇥local called, ok, value = pcall(self._call, self, store, "Get" :: RequestKind, false, function()
⇥⇥return store:GetAsync(self._key)
⇥end)
⇥self._reading = false
⇥self._lastReadAt = self._clock()
⇥if not called then
⇥⇥self:_logf("Warn", "item exists read failed: %s", tostring(ok))
⇥⇥return false
⇥end
⇥if not ok then
]==], [==[⇥self._reading = true
⇥local ok, value = self:_call(store, "Get", false, function()
⇥⇥return store:GetAsync(self._key)
⇥end)
⇥self._reading = false
⇥self._lastReadAt = self._clock()
⇥if not ok then
]==] },
	{ [==[⇥end)
⇥self._writing = false
⇥if not called then
⇥⇥err = "crashed: " .. tostring(ok) -- (audit 2026-11-13, Lows: server_meta#17) pcall's error
⇥⇥ok = false
⇥end
]==], [==[⇥end)
⇥self._writing = false
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#17) _writing is set right before the request (nothing above yields, so the check
⇥-- at the top still holds) and the request runs protected, so the flag always clears below: if anything in it threw (a
⇥-- budget read, say), no later write of the key could start. A throw is a failed write (everything kept for the next one).
⇥self._writing = true
⇥local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, critical, function()
]==], [==[⇥local ok, err = self:_call(store, "Update", critical, function()
]==] },
	{ [==[⇥-- Closing: nothing new is reserved]==], [==[⇥self._writing = true
⇥-- Closing: nothing new is reserved]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#18) jittered as in ProfileManager._call; never above RetryMaxDelay
⇥⇥⇥self._wait(Util.retryDelay(config.RetryBaseDelay, config.RetryMaxDelay, attempt, config.RetryJitter, self._random))
]==], [==[⇥⇥⇥self._wait(math.min(config.RetryBaseDelay * 2 ^ (attempt - 1), config.RetryMaxDelay))
]==] },
	{ [==[⇥⇥_wait = given.Wait or function(seconds: number)
⇥⇥⇥task.wait(seconds)
⇥⇥end,
⇥⇥-- (audit 2026-11-13, Lows: server_meta#18) as in ProfileManager: deps.Random, else a per-server stream, but only with
⇥⇥-- the real wait (a caller with its own Wait keeps exact delays unless it passes Random too)
⇥⇥_random = given.Random or (if given.Wait == nil then defaultRandom else nil),
]==], [==[⇥⇥_wait = given.Wait or function(seconds: number)
⇥⇥⇥task.wait(seconds)
⇥⇥end,
]==] },
	{ [==[-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's default random source: [0, 1), unseeded (differs per server)
local jitterRandom = Random.new()
local function defaultRandom(): number
⇥return jitterRandom:NextNumber()
end

function ItemExists.new(deps: Deps): ItemExists
]==], [==[function ItemExists.new(deps: Deps): ItemExists
]==] },
	{ [==[⇥merged.RetryMaxDelay = DataConfig.RetryMaxDelay
⇥merged.RetryJitter = DataConfig.RetryJitter -- (audit 2026-11-13, Lows: server_meta#18)
]==], [==[⇥merged.RetryMaxDelay = DataConfig.RetryMaxDelay
]==] },
	{ [==[⇥_wait: (number) -> (),
⇥_random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source; nil = exact delays
⇥_spawn: (() -> ()) -> (),
]==], [==[⇥_wait: (number) -> (),
⇥_spawn: (() -> ()) -> (),
]==] },
	{ [==[⇥Wait: ((seconds: number) -> ())?,
⇥Random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) [0, 1), the retry jitter's source (default: see new)
⇥Spawn: ((fn: () -> ()) -> ())?,
]==], [==[⇥Wait: ((seconds: number) -> ())?,
⇥Spawn: ((fn: () -> ()) -> ())?,
]==] },
	{ [==[⇥RetryMaxDelay: number,
⇥RetryJitter: number?, -- (audit 2026-11-13, Lows: server_meta#18) DataConfig.RetryJitter (nil / 0 = exact delays)
}
]==], [==[⇥RetryMaxDelay: number,
}
]==] },
	{ [==[local isRetryable = Util.isRetryable -- (audit 2026-11-12, modular) the one list and test: DataService/Util
]==], [==[local function isRetryable(message: string): boolean
⇥for _, code in NON_RETRYABLE do
⇥⇥if string.find(message, code, 1, true) then
⇥⇥⇥return false
⇥⇥end
⇥end
⇥return true
end
]==] },
	{ [==[local ItemExists = {}
]==], [==[local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:" }

local ItemExists = {}
]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.AssetVetting", 236673353, 3676858133, {
	{ [==[⇥⇥⇥⇥elseif ok and failure == "Missing" then
⇥⇥⇥⇥⇥cache[id] = false
⇥⇥⇥⇥⇥missingAt[id] = clock() -- (audit 2026-11-13, Lows: server_meta#52) expires after MissingSeconds
]==], [==[⇥⇥⇥⇥elseif ok and failure == "Missing" then
⇥⇥⇥⇥⇥cache[id] = false
]==] },
	{ [==[⇥⇥elseif known == false then
⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer (HTTP 400 / invalid included) expires after
⇥⇥⇥-- MissingSeconds: the id is unknown again, so Check asks for it again
⇥⇥⇥local expiry = options.MissingSeconds
⇥⇥⇥if expiry ~= nil and clock() - (missingAt[id] or 0) >= expiry then
⇥⇥⇥⇥cache[id] = nil
⇥⇥⇥⇥missingAt[id] = nil
⇥⇥⇥⇥stats.Cached -= 1
⇥⇥⇥⇥return nil
⇥⇥⇥end
⇥⇥⇥return true
⇥⇥end
]==], [==[⇥⇥elseif known == false then
⇥⇥⇥return true
⇥⇥end
]==] },
	{ [==[⇥local cache: { [number]: number | false } = {} -- id -> AssetTypeId, false = missing
⇥local missingAt: { [number]: number } = {} -- (audit 2026-11-13, Lows: server_meta#52) id -> clock() of its "Missing" answer
]==], [==[⇥local cache: { [number]: number | false } = {} -- id -> AssetTypeId, false = missing
]==] },
	{ [==[⇥Lookup: Lookup?,
⇥Clock: (() -> number)?,
⇥MissingSeconds: number?, -- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer expires after this long (nil = never)
}
]==], [==[⇥Lookup: Lookup?,
⇥Clock: (() -> number)?,
}
]==] },
	{ [==[⇥  * Each id is looked up once per server (cached). (audit 2026-11-13, Lows: server_meta#52) A "Missing" answer is
⇥    kept for MissingSeconds only, then the id is asked again (a 400 / invalid answer is not always final).
]==], [==[⇥  * Each id is looked up once per server (cached).
]==] },
	{ [==[local LEGACY_ACCESSORY_PROPERTIES = {
⇥"HatAccessory",
⇥"HairAccessory",
⇥"FaceAccessory",
⇥"NeckAccessory",
⇥"ShouldersAccessory",
⇥"FrontAccessory",
⇥"BackAccessory",
⇥"WaistAccessory",
}
AssetVetting.LegacyAccessoryProperties = table.freeze(table.clone(LEGACY_ACCESSORY_PROPERTIES)) -- (audit 2026-11-12, modular) the one list (AvatarPool reads it)
local ITEM_NUMBER_PROPERTIES]==], [==[local LEGACY_ACCESSORY_PROPERTIES = {
⇥"HatAccessory",
⇥"HairAccessory",
⇥"FaceAccessory",
⇥"NeckAccessory",
⇥"ShouldersAccessory",
⇥"FrontAccessory",
⇥"BackAccessory",
⇥"WaistAccessory",
}
local ITEM_NUMBER_PROPERTIES]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.AvatarPool", 941170802, 1393478389, {
	{ [==[local LEGACY_ACCESSORY_PROPERTIES = require(script.Parent.AssetVetting).LegacyAccessoryProperties -- (audit 2026-11-12, modular) the one list: AssetVetting
local CLOTHING_PROPERTIES]==], [==[local LEGACY_ACCESSORY_PROPERTIES = {
⇥"HatAccessory",
⇥"HairAccessory",
⇥"FaceAccessory",
⇥"NeckAccessory",
⇥"ShouldersAccessory",
⇥"FrontAccessory",
⇥"BackAccessory",
⇥"WaistAccessory",
}
local CLOTHING_PROPERTIES]==] },
} },
{ "ServerScriptService.Server.Services.MatchService.Environment", 278586903, 422017988, {
	{ [==[⇥⇥⇥⇥log:Error("%s is not implemented; skipped", key) -- (audit 2026-11-12, server_match#35: was a Debug line)
]==], [==[⇥⇥⇥⇥log:Debug("%s is not implemented yet; skipped", key)
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService", 3842270745, 3799202166, {
	{ [==[⇥⇥⇥⇥⇥if registry ~= nil then
⇥⇥⇥⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the key the entry lives under (Admit / OnStarted's)
⇥⇥⇥⇥⇥⇥local held = receiver:GetRecord()
⇥⇥⇥⇥⇥⇥local key = (if held ~= nil then held.ReservedServerId else nil) or privateServerId
⇥⇥⇥⇥⇥⇥for queueId, playlist in QueueConfig.Playlists do
⇥⇥⇥⇥⇥⇥⇥if playlist.JoinInProgress == true then
⇥⇥⇥⇥⇥⇥⇥⇥registry:Close(queueId, key)
]==], [==[⇥⇥⇥⇥⇥if registry ~= nil then
⇥⇥⇥⇥⇥⇥for queueId, playlist in QueueConfig.Playlists do
⇥⇥⇥⇥⇥⇥⇥if playlist.JoinInProgress == true then
⇥⇥⇥⇥⇥⇥⇥⇥registry:Close(queueId, privateServerId)
]==] },
	{ [==[⇥⇥-- (matchmaking 2026-10-20, Arcade) late joiners with a claimed seat; the registry entry kept fresh once it runs
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId when it has one (the GUID the
⇥⇥-- lobby listed the entry under; this server's PrivateServerId may not be it), else the PrivateServerId as before
⇥⇥Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
⇥⇥⇥return admitLate(player, record, record.ReservedServerId or privateServerId)
⇥⇥end,
⇥⇥OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
⇥⇥⇥keepOpenMatch(record, record.ReservedServerId or privateServerId, activeReceiver)
⇥⇥end,
]==], [==[⇥⇥-- (matchmaking 2026-10-20, Arcade) late joiners with a claimed seat; the registry entry kept fresh once it runs
⇥⇥Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
⇥⇥⇥return admitLate(player, record, privateServerId)
⇥⇥end,
⇥⇥OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
⇥⇥⇥keepOpenMatch(record, privateServerId, activeReceiver)
⇥⇥end,
]==] },
	{ [==[⇥local port = matchPort
⇥if port then
⇥⇥port:Destroy()
⇥end
⇥-- (audit 2026-11-13, round 4: server_match#36) the server is closing (Bootstrap's BindToClose ->
⇥-- Loader.Stop): its lobbies' code claims are released in the shared map now (they stayed 12 h). Spawned, so
⇥-- no other service's Stop (DataService's saves) waits for MemoryStore; a claim it misses lapses in CLAIM_TTL
⇥local current = lobbies
⇥if current ~= nil then
⇥⇥current:ReleaseCodes()
⇥end
end
]==], [==[⇥local port = matchPort
⇥if port then
⇥⇥port:Destroy()
⇥end
end
]==] },
	{ [==[⇥soloPass() -- (matchmaking 2026-10-20)
⇥formationPass(now)
⇥-- (audit 2026-11-13, round 4: server_match#36) the living lobbies' code claims, claimed again when due
⇥-- (spawned; never renames a lobby); last, so it can never hold up the passes above
⇥current:RefreshCodes()
end
]==], [==[⇥soloPass() -- (matchmaking 2026-10-20)
⇥formationPass(now)
end
]==] },
	{ [==[⇥⇥⇥PlaceId = game.PlaceId,
⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#36) was 43200 (12 h, never released at shutdown):
⇥⇥⇥-- a claim lives CLAIM_TTL, claimed again on the tick while its lobby lives, released at close and in Stop
⇥⇥⇥Ttl = CodeRegistry.CLAIM_TTL,
]==], [==[⇥⇥⇥PlaceId = game.PlaceId,
⇥⇥⇥Ttl = 43200,
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, decision 7 / server_match#10) the rotation refuses rooms only for in-server launches (the match
⇥⇥-- would run in this server); a reserved-server launch starts it elsewhere, so only a deployed player is refused.
⇥⇥local refusal: string? = nil
⇥⇥if rotationRuns() and not (type(action) == "string" and LOBBY_ACTIONS_DURING_ROTATION[action]) then
⇥⇥⇥if getLauncher().Kind == "InServer" then
⇥⇥⇥⇥refusal = "RotationRunning"
⇥⇥⇥elseif type(action) == "string" and LOBBY_ACTIONS_IN_ROUND[action] and player:GetAttribute(Keys.PlayerAttributes.Deployed) == true then
⇥⇥⇥⇥refusal = "InRound"
⇥⇥⇥end
⇥⇥end
⇥⇥if refusal ~= nil then
⇥⇥⇥-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent
⇥⇥⇥report(player, "Lobby.Rejected", "Info", tostring(action) .. ": " .. refusal)
]==], [==[⇥⇥if rotationRuns() and not (type(action) == "string" and LOBBY_ACTIONS_DURING_ROTATION[action]) then
⇥⇥⇥-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent
⇥⇥⇥report(player, "Lobby.Rejected", "Info", tostring(action) .. ": RotationRunning")
]==] },
	{ [==[local LOBBY_ACTIONS_DURING_ROTATION: { [string]: boolean } = { Leave = true, Close = true }
-- (audit 2026-11-13, decision 7 / server_match#10) with reserved-server launches the rotation does not stop custom lobbies,
-- but a player still deployed in this server's round may not create, join or start one (a launch would pull them out).
local LOBBY_ACTIONS_IN_ROUND: { [string]: boolean } = { Create = true, Join = true, Start = true }
]==], [==[local LOBBY_ACTIONS_DURING_ROTATION: { [string]: boolean } = { Leave = true, Close = true }
]==] },
	{ [==[⇥⇥⇥⇥QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, "TeleportRetry")
⇥⇥⇥⇥for _, retried in players do -- (audit 2026-11-13, rules + scale) a failed try, retried
⇥⇥⇥⇥⇥RobloxEvents.teleportFailed(retried, _reason, _pending.QueueId, false)
⇥⇥⇥⇥end
⇥⇥⇥end,
]==], [==[⇥⇥⇥⇥QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, "TeleportRetry")
⇥⇥⇥end,
]==] },
	{ [==[⇥⇥⇥log:Warn("solo launch for %s failed: %s", playlist.Id, tostring(failure))
⇥⇥⇥RobloxEvents.teleportFailed(player, failure or "LaunchFailed", playlist.Id, true) -- (audit 2026-11-13, rules + scale)
]==], [==[⇥⇥⇥log:Warn("solo launch for %s failed: %s", playlist.Id, tostring(failure))
]==] },
	{ [==[local function giveUpTeleport(player: Player, pending: TeleportWatch.Pending, reason: string)
⇥RobloxEvents.teleportFailed(player, reason, pending.QueueId, true) -- (audit 2026-11-13, rules + scale)
⇥if player.Parent == nil then
]==], [==[local function giveUpTeleport(player: Player, pending: TeleportWatch.Pending, reason: string)
⇥if player.Parent == nil then
]==] },
	{ [==[⇥⇥log:Warn("launch for %s failed: %s", plan.QueueId, tostring(reason))
⇥⇥RobloxEvents.launchFailed(plan.QueueId, tostring(reason)) -- (audit 2026-11-13, rules + scale)
]==], [==[⇥⇥log:Warn("launch for %s failed: %s", plan.QueueId, tostring(reason))
]==] },
	{ [==[local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==] },
	{ [==[local live = MatchPhases.IsUnderway(phase) -- (audit 2026-11-12, modular) Loading .. FinalPhase]==], [==[local live = phase ~= nil and LIVE_PHASES[phase] == true]==] },
	{ [==[--[[
⇥(matchmaking 2026-10-20, Arcade) The match server keeps its registry]==], [==[local LIVE_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

--[[
⇥(matchmaking 2026-10-20, Arcade) The match server keeps its registry]==] },
	{ [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==], [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
	{ [==[return CharacterService:IsClientReady(player:GetAttribute(Keys.PlayerAttributes.CombatantId)) == true -- (audit 2026-11-12, server_match#39)]==], [==[return CharacterService:IsClientReady(player:GetAttribute("CombatantId")) == true]==] },
} },
{ "ServerScriptService.Server.Services.SpecialService", 103664036, 1317581927, {
	{ [==[⇥⇥if not ok then
⇥⇥⇥log:Error("%s start failed: %s", use.SpecialId, tostring(started))
⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#44) a Start that threw part way may hold the body (SpecialLocked, the root
⇥⇥⇥-- anchored): the cancel guard gives it back as cancelActive does (the behaviour's Cancel, then never a living
⇥⇥⇥-- combatant left SpecialLocked); unlike a cancel, the gauge is still refunded and no use lock follows
⇥⇥⇥protect(use.SpecialId .. " cancel", function()
⇥⇥⇥⇥behaviour.Cancel(context, active, "StartFailed")
⇥⇥⇥end)
⇥⇥⇥if CharacterService:GetState(combatantId) == CharacterState.Id.SpecialLocked and DamageService:IsAlive(combatantId) then
⇥⇥⇥⇥CharacterService:SetState(combatantId, CharacterState.Id.KidAir, "SpecialCancel")
⇥⇥⇥end
⇥⇥end
]==], [==[⇥⇥if not ok then
⇥⇥⇥log:Error("%s start failed: %s", use.SpecialId, tostring(started))
⇥⇥end
]==] },
	{ [==[function SpecialService:ClearLock(id: CombatantId)
⇥local record = recordFor(id) -- (audit 2026-11-12, server_match#54) not through the Studio-only _SetLockedUntil
⇥if record ~= nil then
⇥⇥setLock(record, nil)
⇥end
end
]==], [==[function SpecialService:ClearLock(id: CombatantId)
⇥self:_SetLockedUntil(id, nil)
end
]==] },
	{ [==[-- lock now (as _SetLockedUntil(id, nil) does: LockedUntil and SpecialLockedUntil cleared). The gauge is left as it
]==], [==[-- lock now (_SetLockedUntil(id, nil): LockedUntil and SpecialLockedUntil cleared). The gauge is left as it
]==] },
	{ [==[function SpecialService:_SetDamageSink(sink: DamageSink?)
⇥assert(RunService:IsStudio(), "SpecialService:_SetDamageSink is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function SpecialService:_SetDamageSink(sink: DamageSink?)
]==] },
	{ [==[function SpecialService:_SetUseSequence(id: CombatantId, seq: number, stream: string?)
⇥assert(RunService:IsStudio(), "SpecialService:_SetUseSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function SpecialService:_SetUseSequence(id: CombatantId, seq: number, stream: string?)
]==] },
	{ [==[function SpecialService:_SetLockedUntil(id: CombatantId, untilTime: number?)
⇥assert(RunService:IsStudio(), "SpecialService:_SetLockedUntil is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function SpecialService:_SetLockedUntil(id: CombatantId, untilTime: number?)
]==] },
	{ [==[function SpecialService:_SetLockEnforced(enforced: boolean?)
⇥assert(RunService:IsStudio(), "SpecialService:_SetLockEnforced is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function SpecialService:_SetLockEnforced(enforced: boolean?)
]==] },
	{ [==[function SpecialService:_LockAfter(id: CombatantId, kind: "Spawn" | "Use", time: number?)
⇥assert(RunService:IsStudio(), "SpecialService:_LockAfter is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function SpecialService:_LockAfter(id: CombatantId, kind: "Spawn" | "Use", time: number?)
]==] },
} },
{ "ReplicatedStorage.Shared.Config.RankedConfig", 1827029298, 1214300178, {
	{ [==[return Immutable.deepFreeze({
⇥-- (audit 2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked") false = ranked is removed for players, reversibly:
⇥-- QueueConfig's ranked playlists are not queueable (read at require time), MatchmakingService/QueueRules offers none
⇥-- (Studio included), RankedService opens no store and no session and sends no ranked message, and the menus hide every
⇥-- ranked section (the client gates read this). Players' saved ranked records stay untouched (no migration, nothing
⇥-- deleted). true = ranked as before (still closed on live servers while Storage.UseDataStores is off).
⇥Enabled = false,
⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).
]==], [==[return Immutable.deepFreeze({
⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).
]==] },
	{ [==[⇥⇥UseDataStores = false,
⇥⇥-- (audit 2026-11-13, decision 6, server_match#2) with UseDataStores on: true keeps every ranked record in the player's
⇥⇥-- profile (DataService:Update, profile schema v15 `Ranked`; a result for a player not loaded on that server waits in their
⇥⇥-- ranked inbox, a key of the profile store) and opens no ranked DataStore or OrderedDataStore (the ladder stays in server
⇥⇥-- memory); false = RankedService's own stores (RankedStoreNames). Ranked stays closed while UseDataStores is off.
⇥⇥UseProfile = true,
⇥⇥-- (audit 2026-11-12, shared#47) the store names and key prefixes are server-only: RankedService.RankedStoreNames
⇥⇥-- "Mock" = in-memory sandbox (nothing persists; the default), "DataStore" = StudioStoreName.
⇥⇥StudioMode = "Mock" :: "Mock" | "DataStore",
⇥⇥Attempts = 4, -- DataStore attempts per request
]==], [==[⇥⇥UseDataStores = false,
⇥⇥StoreName = "InkwaveRanked",
⇥⇥StudioStoreName = "InkwaveRanked_Studio",
⇥⇥-- "Mock" = in-memory sandbox (nothing persists; the default), "DataStore" = StudioStoreName.
⇥⇥StudioMode = "Mock" :: "Mock" | "DataStore",
⇥⇥KeyPrefix = "Ranked_",
⇥⇥StudioKeyPrefix = "Sandbox_",
⇥⇥Attempts = 4, -- DataStore attempts per request
]==] },
	{ [==[⇥Leaderboard = {
⇥⇥-- (audit 2026-11-12, shared#47) the OrderedDataStore names (one per season): RankedService.RankedStoreNames
⇥⇥Size = 50, -- entries broadcast
]==], [==[⇥Leaderboard = {
⇥⇥StorePrefix = "InkwaveRankedLadder_S", -- OrderedDataStore per season
⇥⇥StudioStorePrefix = "InkwaveRankedLadder_Studio_S",
⇥⇥Size = 50, -- entries broadcast
]==] },
} },
{ "ServerStorage.Tests.Ranked.Structure.spec", 285651987, 1465725309, {
	{ [==[⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(RankedConfig.Enabled ~= false) -- (audit 2026-11-13, round 4: Remove Ranked) follows the switch
]==], [==[⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(true)
]==] },
	{ [==[⇥⇥⇥local names = require(ServerScriptService.Server.Services.RankedService.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only
⇥⇥⇥t.expect(names.KeyPrefix).never.toBe(names.StudioKeyPrefix)
]==], [==[⇥⇥⇥t.expect(RankedConfig.Storage.KeyPrefix).never.toBe(RankedConfig.Storage.StudioKeyPrefix)
]==] },
} },
{ "ServerScriptService.Server.Services.MatchService.LeaveRules", 1996098212, 2430131284, {
	{ [==[if not MatchPhases.IsUnderway(phase) or currentMatchId == nil then]==], [==[if phase == nil or not QUITTABLE[phase] or currentMatchId == nil then]==] },
	{ [==[-- Phases a participant may quit from (the match exists and is not over yet): MatchPhases.IsUnderway (audit 2026-11-12, modular).
]==], [==[-- Phases a participant may quit from (the match exists and is not over yet).
local QUITTABLE: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
]==] },
	{ [==[local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==], [==[local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
]==] },
} },
{ "ServerScriptService.Server.Services.RotationService.RotationMachine", 3476541350, 155810052, {
	{ [==[⇥-- (audit 2026-11-13, Lows: server_match#31) protected: an error used to leave the player marked deployed (every later
⇥-- SPAWN refused "AlreadyDeployed"); it is a failed deploy now, "Failed" (MatchService:AddParticipant's own word for it)
⇥local called, ok, reason = pcall(env.AddParticipant, combatantId, teamId)
⇥if not called then
⇥⇥self._log:Error("AddParticipant(%d) failed: %s", combatantId, tostring(ok))
⇥⇥ok, reason = false, "Failed"
⇥end
]==], [==[⇥local ok, reason = env.AddParticipant(combatantId, teamId)
]==] },
	{ [==[⇥self._enabled = true
⇥-- (audit 2026-11-13, Lows: server_match#31) the first round is owed from here on: an error past the setup below still
⇥-- leaves it to Step (the rotation used to stay on with no round, ever)
⇥self._wantStart = true
⇥-- (audit 2026-11-13, Lows: server_match#31) the setup runs protected: a failure rolls the rotation back off (Disable:
⇥-- MatchService's default policy, every human back in the classic flow) and raises, as before
⇥local set, problem = protect(function()
⇥⇥env.SetRotationPolicy(true)
⇥⇥for _, player in env.GetPlayers() do
⇥⇥⇥self._deployed[player] = nil
⇥⇥⇥env.Hold(player)
⇥⇥⇥env.SetDeployed(player, false)
⇥⇥end
⇥end)
⇥if not set then
⇥⇥local undone, why = protect(self.Disable, self, "Rotation failed to start")
⇥⇥if not undone then
⇥⇥⇥self._log:Error("rotation roll back failed: %s", tostring(why))
⇥⇥end
⇥⇥error(problem, 0)
⇥end
]==], [==[⇥self._enabled = true
⇥env.SetRotationPolicy(true)
⇥for _, player in env.GetPlayers() do
⇥⇥self._deployed[player] = nil
⇥⇥env.Hold(player)
⇥⇥env.SetDeployed(player, false)
⇥end
]==] },
	{ [==[if self._toSpawn > 0 and MatchPhases.IsUnderway(self._env.GetMatchPhase()) then]==], [==[if self._toSpawn > 0 and JOINING_PHASES[self._env.GetMatchPhase()] then]==] },
	{ [==[-- (Chat 44) Phases a round's new bots join in (MatchService admits them to the roster from Loading on):
-- MatchPhases.IsUnderway (audit 2026-11-12, modular)
]==], [==[-- (Chat 44) Phases a round's new bots join in (MatchService admits them to the roster from Loading on).
local JOINING_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
]==] },
	{ [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==], [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 13 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
