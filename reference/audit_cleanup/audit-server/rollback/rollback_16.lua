-- audit-server rollback part 16 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part16") or Instance.new("StringValue")
part.Name = "Part16"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.AdminDashboardService", 1179085354, 1519994362, {
	{ [==[⇥connections = {}
⇥for _, connection in watched do -- (audit 2026-11-13, Lows: server_meta#43) and every player's watch
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(watched)
end
]==], [==[⇥connections = {}
end
]==] },
	{ [==[⇥table.insert(connections, Players.PlayerAdded:Connect(watch))
⇥table.insert(connections, Players.PlayerRemoving:Connect(unwatch)) -- (audit 2026-11-13, Lows: server_meta#43)
]==], [==[⇥table.insert(connections, Players.PlayerAdded:Connect(watch))
]==] },
	{ [==[local function watch(player: Player)
⇥-- (audit 2026-11-13, Lows: server_meta#43) one watch per player: a second call for the same player replaces it
⇥local old = watched[player]
⇥if old ~= nil then
⇥⇥old:Disconnect()
⇥end
⇥watched[player] = player:GetAttributeChangedSignal("IsAdmin"):Connect(function()
⇥⇥task.spawn(give, player)
⇥end)
⇥task.spawn(give, player)
end

-- (audit 2026-11-13, Lows: server_meta#43) a leaving player's watch goes with them
local function unwatch(player: Player)
⇥local connection = watched[player]
⇥watched[player] = nil
⇥if connection ~= nil then
⇥⇥connection:Disconnect()
⇥end
end
]==], [==[local function watch(player: Player)
⇥table.insert(connections, player:GetAttributeChangedSignal("IsAdmin"):Connect(function()
⇥⇥task.spawn(give, player)
⇥end))
⇥task.spawn(give, player)
end
]==] },
	{ [==[local connections: { RBXScriptConnection } = {}
-- (audit 2026-11-13, Lows: server_meta#43) each player's IsAdmin watch, kept per player and disconnected when they leave
-- (it was kept in `connections` until Stop: one more per joining player, for the life of the server)
local watched: { [Player]: RBXScriptConnection } = {}
]==], [==[local connections: { RBXScriptConnection } = {}
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Commands.shutdown", 3491863918, 1967563374, {
	{ [==[⇥⇥local clock = clockOf(ctx)
⇥⇥-- (audit 2026-11-13, Lows: server_meta#50) after the warning, everyone's save is asked for (DataService:RequestSave
⇥⇥-- moves their autosave to the next tick, about 2 s, and never yields), so the saves run during the countdown, not
⇥⇥-- only as the kicks' leave saves. Without a DataService to ask (a spec's fakes) this is skipped
⇥⇥local found, data = pcall(function(): any
⇥⇥⇥return ctx.Services.DataService
⇥⇥end)
⇥⇥if found and type(data) == "table" and type(data.RequestSave) == "function" then
⇥⇥⇥for _, player in everyone(ctx, clock) do
⇥⇥⇥⇥pcall(data.RequestSave, data, player)
⇥⇥⇥end
⇥⇥end
⇥⇥local function kick(player: any)
]==], [==[⇥⇥local clock = clockOf(ctx)
⇥⇥local function kick(player: any)
]==] },
} },
{ "ServerScriptService.Server.Services.LobbyPlateService", 106908402, 3361127007, {
	{ [==[⇥if Deployment.IsMatchServer() then
⇥⇥log:Info("lobby plate off (match server)")
⇥⇥return
⇥end
⇥-- (audit 2026-11-13, Lows: server_meta#44) the same loop again: a collision group another unit registered after this
⇥-- unit's Init (no Dependencies, so the boot order is free; every Init runs before any Start) must not collide with
⇥-- walkers either. PhysicsService fires no event when a group is registered, so Start is the last point to catch one
⇥registerGroups()
]==], [==[⇥if Deployment.IsMatchServer() then
⇥⇥log:Info("lobby plate off (match server)")
⇥⇥return
⇥end
]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.FriendSource", 2389079537, 1908617572, {
	{ [==[⇥⇥⇥Handed = handedCount,
⇥⇥⇥Held = held,
⇥⇥}
]==], [==[⇥⇥⇥Handed = handedCount,
⇥⇥}
]==] },
	{ [==[⇥⇥local handedCount = 0
⇥⇥for _ in handed do
⇥⇥⇥handedCount += 1
⇥⇥end
⇥⇥local held = 0 -- (audit 2026-11-13, Lows: server_meta#51)
⇥⇥for _ in lists do
⇥⇥⇥held += 1
⇥⇥end
]==], [==[⇥⇥local handedCount = 0
⇥⇥for _ in handed do
⇥⇥⇥handedCount += 1
⇥⇥end
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#51) The friend handed out could not be fetched (missing, terminated or a failed
⇥-- request): free again after FailedRetryAfter, then behind the friends never handed out (like a release).
⇥function source.Fail(_self: Source, userId: number)
⇥⇥if handed[userId] then
⇥⇥⇥handed[userId] = nil
⇥⇥⇥local now = clock()
⇥⇥⇥releasedAt[userId] = now
⇥⇥⇥failedUntil[userId] = now + (options.FailedRetryAfter or options.RetryAfter)
⇥⇥⇥dirty = true
⇥⇥end
⇥end

⇥function source.IsEligible(_self: Source, userId: number): boolean
]==], [==[⇥function source.IsEligible(_self: Source, userId: number): boolean
]==] },
	{ [==[⇥function source.NextCandidate(_self: Source): number?
⇥⇥if dirty or (retryDue ~= nil and clock() >= (retryDue :: number)) then -- (audit 2026-11-13, Lows: server_meta#51) a failed friend is due
]==], [==[⇥function source.NextCandidate(_self: Source): number?
⇥⇥if dirty then
]==] },
	{ [==[⇥⇥local index = table.find(pending, userId)
⇥⇥if index ~= nil then
⇥⇥⇥table.remove(pending, index)
⇥⇥end
⇥⇥-- (audit 2026-11-13, Lows: server_meta#51) nothing of a human who left stays but a list younger than CacheSeconds (a rejoin
⇥⇥-- within that time is still free): older lists of humans who are gone go, so memory stays bounded on long servers
⇥⇥if type(userId) == "number" then
⇥⇥⇥attempts[userId] = nil
⇥⇥⇥retryAt[userId] = nil
⇥⇥end
⇥⇥local now = clock()
⇥⇥for human, list in lists do
⇥⇥⇥if not humans[human] and now - list.FetchedAt >= options.CacheSeconds then
⇥⇥⇥⇥lists[human] = nil
⇥⇥⇥end
⇥⇥end
⇥end
]==], [==[⇥⇥local index = table.find(pending, userId)
⇥⇥if index ~= nil then
⇥⇥⇥table.remove(pending, index)
⇥⇥end
⇥end
]==] },
	{ [==[⇥⇥⇥⇥⇥if not seen[id] and not handed[id] and not humans[id] and failedUntil[id] == nil then -- (audit 2026-11-13, Lows: server_meta#51)
]==], [==[⇥⇥⇥⇥⇥if not seen[id] and not handed[id] and not humans[id] then
]==] },
	{ [==[⇥local function rebuild()
⇥⇥dirty = false
⇥⇥table.clear(order)
⇥⇥-- (audit 2026-11-13, Lows: server_meta#51) a failed friend stays out of the order until its failedUntil
⇥⇥local now = clock()
⇥⇥retryDue = nil
⇥⇥for id, due in failedUntil do
⇥⇥⇥if due <= now then
⇥⇥⇥⇥failedUntil[id] = nil
⇥⇥⇥elseif retryDue == nil or due < (retryDue :: number) then
⇥⇥⇥⇥retryDue = due
⇥⇥⇥end
⇥⇥end
]==], [==[⇥local function rebuild()
⇥⇥dirty = false
⇥⇥table.clear(order)
]==] },
	{ [==[⇥local releasedAt: { [number]: number } = {} -- (Chat 44) clock() of each friend's latest release
⇥-- (audit 2026-11-13, Lows: server_meta#51) friends whose avatar could not be fetched (Fail) -> clock() from which they may be
⇥-- handed out again, and the earliest of those times (NextCandidate rebuilds the order then)
⇥local failedUntil: { [number]: number } = {}
⇥local retryDue: number? = nil
]==], [==[⇥local releasedAt: { [number]: number } = {} -- (Chat 44) clock() of each friend's latest release
]==] },
	{ [==[⇥Release: (self: Source, userId: number) -> (),
⇥Fail: (self: Source, userId: number) -> (), -- (audit 2026-11-13, Lows: server_meta#51)
]==], [==[⇥Release: (self: Source, userId: number) -> (),
]==] },
	{ [==[⇥Handed: number, -- friends handed out and not released
⇥Held: number, -- (audit 2026-11-13, Lows: server_meta#51) friend lists in memory: present humans' and those of humans who left less than CacheSeconds ago
}
]==], [==[⇥Handed: number, -- friends handed out and not released
}
]==] },
	{ [==[⇥CacheSeconds: number,
⇥FailedRetryAfter: number?, -- (audit 2026-11-13, Lows: server_meta#51) seconds before a friend Fail reported is handed out again (nil = RetryAfter)
}
]==], [==[⇥CacheSeconds: number,
}
]==] },
	{ [==[⇥  * IsEligible(id): still a friend of a present human and not in the server (AvatarPool asks it
⇥    again when it hands a pooled look out).
⇥  * (audit 2026-11-13, Lows: server_meta#51) Fail(id): the friend's avatar could not be fetched; they are handed
⇥    out again after FailedRetryAfter, behind the friends never handed out. When a human leaves, the lists of
⇥    humans who are gone and older than CacheSeconds are dropped (GetStats().Held counts the lists held).
]==], [==[⇥  * IsEligible(id): still a friend of a present human and not in the server (AvatarPool asks it
⇥    again when it hands a pooled look out).
]==] },
} },
{ "ServerScriptService.Server.Services.SpecialService.Motion", 1636542585, 1983704246, {
	{ [==[function Motion.Move(handle: Handle, displacement: Vector3): TidalSlamSim.MoveResult
⇥-- (audit 2026-11-13, Lows: server_match#44) the exclude list is built per cast: player characters sit in the Workspace
⇥-- itself (no container to exclude; the bots' Workspace.BotCharacters is one), so the list taken at Begin missed a
⇥-- character spawned since (a respawn during the special) and the sweep counted it as world
⇥handle.Params = buildParams()
⇥local center = handle.Feet + Vector3.new(0, FEET_OFFSET, 0)
]==], [==[function Motion.Move(handle: Handle, displacement: Vector3): TidalSlamSim.MoveResult
⇥local center = handle.Feet + Vector3.new(0, FEET_OFFSET, 0)
]==] },
} },
{ "ServerScriptService.Server.Services.RotationService.FriendLinks", 3981375102, 3917054695, {
	{ [==[⇥⇥return player:IsFriendsWithAsync(userId) -- (audit 2026-11-13, Lows: server_match#24) its current name
]==], [==[⇥⇥return player:IsFriendsWith(userId)
]==] },
	{ [==[⇥The real request: Player:IsFriendsWithAsync(userId) in a pcall. True / false, or nil when it failed (the web or
]==], [==[⇥The real request: Player:IsFriendsWith(userId) in a pcall. True / false, or nil when it failed (the web or
]==] },
	{ [==[⇥  * they are ROBLOX FRIENDS: Player:IsFriendsWithAsync(otherUserId), asked once per pair of humans present, in a
]==], [==[⇥  * they are ROBLOX FRIENDS: Player:IsFriendsWith(otherUserId), asked once per pair of humans present, in a
]==] },
} },
{ "ServerScriptService.Server.Services.PartyService", 1613913884, 1025691737, {
	{ [==[⇥⇥return inviter:IsFriendsWithAsync(b) -- (audit 2026-11-13, Lows: server_match#24) the current name of the call
]==], [==[⇥⇥return inviter:IsFriendsWith(b)
]==] },
	{ [==[-- A player's Settings.PartyInvites; nil = "Everyone" (DataService not running). (audit 2026-11-13, Lows:
-- server_match#52) A profile not loaded yet (or unreadable) answers PartyCore.PrivacyNotLoaded: fail closed, their
-- invites are refused until it is in.
local function invitePrivacyOf(userId: number): string?
⇥local target = Players:GetPlayerByUserId(userId)
⇥local data = getDataService()
⇥if target == nil or data == nil then
⇥⇥return nil
⇥end
⇥local ok, view = pcall(data.GetView, data, target)
⇥if not ok or type(view) ~= "table" then
⇥⇥return PartyCore.PrivacyNotLoaded -- (audit 2026-11-13, Lows: server_match#52) was nil (= Everyone)
⇥end
⇥if type(view.Settings) ~= "table" then
⇥⇥return nil
⇥end
⇥return view.Settings.PartyInvites
end

-- A profile that isn't loaded is refused (audit 2026-11-13, Lows: server_match#52; it counted as Everyone), so a friend's
-- arrival waits for theirs before their privacy is judged.
]==], [==[-- A player's Settings.PartyInvites; nil = "Everyone" (profile not loaded, DataService not running).
local function invitePrivacyOf(userId: number): string?
⇥local target = Players:GetPlayerByUserId(userId)
⇥local data = getDataService()
⇥if target == nil or data == nil then
⇥⇥return nil
⇥end
⇥local ok, view = pcall(data.GetView, data, target)
⇥if not ok or type(view) ~= "table" or type(view.Settings) ~= "table" then
⇥⇥return nil
⇥end
⇥return view.Settings.PartyInvites
end

-- A profile that isn't loaded counts as Everyone, so a friend's arrival waits for theirs before their privacy is judged.
]==] },
	{ [==[-- (audit 2026-11-13, Lows: server_match#52) still not loaded after PROFILE_WAIT: refused (fail closed; was Everyone)
local PROFILE_WAIT = 10 -- s a friend's arrival waits for their profile
]==], [==[local PROFILE_WAIT = 10 -- s a friend's arrival waits for their profile; after that it counts as Everyone
]==] },
} },
{ "ServerScriptService.Server.Services.PartyService.SocialKit.PartyTrips", 3433660171, 627601837, {
	{ [==[⇥local value: any = nil
⇥for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) a store error is tried again
⇥⇥local ok, result = pcall(function(): any
⇥⇥⇥return store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync(id)
⇥⇥end)
⇥⇥if ok then
⇥⇥⇥value = result
⇥⇥⇥break
⇥⇥end
⇥⇥log:Warn("read failed (%d/%d): %s", attempt, TRIES, tostring(result))
⇥⇥if attempt == TRIES then
⇥⇥⇥return nil
⇥⇥end
⇥⇥task.wait(RETRY_WAIT)
⇥end
]==], [==[⇥local ok, value = pcall(function(): any
⇥⇥return store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync(id)
⇥end)
⇥if not ok then
⇥⇥log:Warn("read failed: %s", tostring(value))
⇥⇥return nil
⇥end
]==] },
	{ [==[⇥for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) one store error no longer drops the trip
⇥⇥local ok, err = pcall(function()
⇥⇥⇥store:GetSortedMap(PartyTrips.MAP_NAME):SetAsync(clean.Id, clean, ttl)
⇥⇥end)
⇥⇥if ok then
⇥⇥⇥return true
⇥⇥end
⇥⇥log:Warn("write failed (%d/%d): %s", attempt, TRIES, tostring(err))
⇥⇥if attempt < TRIES then
⇥⇥⇥task.wait(RETRY_WAIT)
⇥⇥end
⇥end
⇥return false
end
]==], [==[⇥local ok, err = pcall(function()
⇥⇥store:GetSortedMap(PartyTrips.MAP_NAME):SetAsync(clean.Id, clean, ttl)
⇥end)
⇥if not ok then
⇥⇥log:Warn("write failed: %s", tostring(err))
⇥⇥return false
⇥end
⇥return true
end
]==] },
	{ [==[local log = Log.new("PartyTrips")
-- (audit 2026-11-13, Lows: server_match#52) a failed store call is tried again: TRIES calls at most, RETRY_WAIT s apart
local TRIES = 3
local RETRY_WAIT = 0.25
]==], [==[local log = Log.new("PartyTrips")
]==] },
} },
{ "ServerStorage.Tests.Rotation.FriendLinks.spec", 1957821475, 2395833846, {
	{ [==[⇥⇥⇥⇥IsFriendsWith = function(): any
⇥⇥⇥⇥⇥return "yes"
⇥⇥⇥⇥end,
⇥⇥⇥⇥IsFriendsWithAsync = function(): any
⇥⇥⇥⇥⇥return "yes"
⇥⇥⇥⇥end,
]==], [==[⇥⇥⇥⇥IsFriendsWith = function(): any
⇥⇥⇥⇥⇥return "yes"
⇥⇥⇥⇥end,
]==] },
	{ [==[⇥⇥⇥⇥IsFriendsWith = function(): any
⇥⇥⇥⇥⇥error("HTTP 500")
⇥⇥⇥⇥end,
⇥⇥⇥⇥IsFriendsWithAsync = function(): any
⇥⇥⇥⇥⇥error("HTTP 500")
⇥⇥⇥⇥end,
]==], [==[⇥⇥⇥⇥IsFriendsWith = function(): any
⇥⇥⇥⇥⇥error("HTTP 500")
⇥⇥⇥⇥end,
]==] },
	{ [==[⇥⇥t.it("robloxCheck: Player:IsFriendsWithAsync in a pcall; an error or a non-boolean is nil", function()
⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#24) the fakes carry the Async name too (a Player has both)
⇥⇥⇥local friendOf7 = {
⇥⇥⇥⇥IsFriendsWith = function(_self: any, userId: number): any
⇥⇥⇥⇥⇥return userId == 7
⇥⇥⇥⇥end,
⇥⇥⇥⇥IsFriendsWithAsync = function(_self: any, userId: number): any
⇥⇥⇥⇥⇥return userId == 7
⇥⇥⇥⇥end,
⇥⇥⇥}
]==], [==[⇥⇥t.it("robloxCheck: Player:IsFriendsWith in a pcall; an error or a non-boolean is nil", function()
⇥⇥⇥local friendOf7 = {
⇥⇥⇥⇥IsFriendsWith = function(_self: any, userId: number): any
⇥⇥⇥⇥⇥return userId == 7
⇥⇥⇥⇥end,
⇥⇥⇥}
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.CodeRegistry", 504848874, 2426359592, {
	{ [==[local CodeRegistry = {}

-- (audit 2026-11-13, round 4: server_match#36) seconds a code's claim lives in the shared map unless claimed
-- again (it was 43200 = 12 h, set in MatchmakingService): a living lobby claims its code again every
-- CustomLobbyCore.CODE_REFRESH s (RefreshCodes, on MatchmakingService's tick) and a closing lobby or server
-- releases it, so the codes of a server that went away come free within this
CodeRegistry.CLAIM_TTL = 1200
]==], [==[local CodeRegistry = {}
]==] },
	{ [==[⇥⇥⇥log:Warn("lobby code %s could not be confirmed (a MemoryStore error, not a collision): %s", code, tostring(result))
⇥⇥⇥return "Error"
⇥⇥end
⇥⇥if type(result) == "table" and result.JobId == options.JobId then
⇥⇥⇥return "Claimed"
⇥⇥end
⇥⇥return "Taken"
⇥end

⇥-- (audit 2026-11-13, Lows: server_match#36) true only when the claim is ours: an error still confirms nothing
⇥function registry.ConfirmAsync(self: CodeRegistry, code: string): boolean
⇥⇥return registry.ClaimAsync(self, code) == "Claimed"
⇥end
]==], [==[⇥⇥⇥log:Warn("lobby code %s could not be confirmed: %s", code, tostring(result))
⇥⇥⇥return false
⇥⇥end
⇥⇥return type(result) == "table" and result.JobId == options.JobId
⇥end
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_match#36) three outcomes: a failed MemoryStore call is an "Error" (logged as one),
⇥-- never a collision ("Taken": another server holds the code, and the caller renames the lobby)
⇥function registry.ClaimAsync(_self: CodeRegistry, code: string): ClaimOutcome
⇥⇥local ok, result = pcall(function()
]==], [==[⇥function registry.ConfirmAsync(_self: CodeRegistry, code: string): boolean
⇥⇥local ok, result = pcall(function()
]==] },
	{ [==[⇥function registry.ConfirmAsync(_self: CodeRegistry, code: string): boolean
⇥⇥return taken[code] == true
⇥end

⇥-- (audit 2026-11-13, Lows: server_match#36) this server is the whole registry: never an error
⇥function registry.ClaimAsync(_self: CodeRegistry, code: string): ClaimOutcome
⇥⇥if taken[code] == true then
⇥⇥⇥return "Claimed"
⇥⇥end
⇥⇥return "Taken"
⇥end
]==], [==[⇥function registry.ConfirmAsync(_self: CodeRegistry, code: string): boolean
⇥⇥return taken[code] == true
⇥end
]==] },
	{ [==[⇥ConfirmAsync: (self: CodeRegistry, code: string) -> boolean,
⇥-- (audit 2026-11-13, Lows: server_match#36) yields for MemoryStore: "Claimed" (ours), "Taken" (another server holds
⇥-- it: a collision) or "Error" (MemoryStore failed: no collision, nothing known). ConfirmAsync = ClaimAsync == "Claimed".
⇥ClaimAsync: (self: CodeRegistry, code: string) -> ClaimOutcome,
]==], [==[⇥ConfirmAsync: (self: CodeRegistry, code: string) -> boolean,
]==] },
	{ [==[export type CodeHost = { JobId: string, PlaceId: number }
-- (audit 2026-11-13, Lows: server_match#36) what a claim of a code in the shared map came to (ClaimAsync)
export type ClaimOutcome = "Claimed" | "Taken" | "Error"
]==], [==[export type CodeHost = { JobId: string, PlaceId: number }
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.QueueCore", 774010967, 2075977571, {
	{ [==[⇥for _, userId in idle do
⇥⇥self._found[userId] = nil
⇥⇥self:PublishStatus(userId)
⇥end
⇥-- (audit 2026-11-13, Lows: server_match#41) a solo cooldown that ran out is forgotten (the table only grew); a running
⇥-- one is kept, so Join refuses exactly as before (the per-server cooldown itself is unchanged)
⇥for userId, startedAt in self._soloAt do
⇥⇥if now - startedAt >= self._soloCooldown then
⇥⇥⇥self._soloAt[userId] = nil
⇥⇥end
⇥end
]==], [==[⇥for _, userId in idle do
⇥⇥self._found[userId] = nil
⇥⇥self:PublishStatus(userId)
⇥end
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.MemoryStoreQueuePool", 1265989616, 1428289800, {
	{ [==[⇥⇥⇥if not ok or type(result) ~= "table" or result.ClaimedBy ~= matchId then
⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#41) a call that failed may still have written our claim: released too
⇥⇥⇥⇥⇥-- (Release clears only a claim made under matchId)
⇥⇥⇥⇥⇥releaseOne(queueId, entryId, matchId)
⇥⇥⇥⇥end
⇥⇥⇥⇥for _, done in claimed do
]==], [==[⇥⇥⇥if not ok or type(result) ~= "table" or result.ClaimedBy ~= matchId then
⇥⇥⇥⇥for _, done in claimed do
]==] },
	{ [==[⇥⇥⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#41) our own earlier claim (a retry after a call that wrote it but reported an
⇥⇥⇥⇥⇥-- error) is ours: claimed again, not refused as another matchmaker's (it stayed claimed until ClaimTimeout)
⇥⇥⇥⇥⇥if type(value) ~= "table" or parseEntry(value) == nil or (claimIsLive(value) and value.ClaimedBy ~= matchId) then
]==], [==[⇥⇥⇥⇥⇥if type(value) ~= "table" or parseEntry(value) == nil or claimIsLive(value) then
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.OpenMatches", 3407574016, 2124076309, {
	{ [==[⇥⇥local list: { OpenMatch } = {}
⇥⇥-- (audit 2026-11-13, Lows: server_match#41) every open match up to `limit` (default MAX_LIST; it was the first 50),
⇥⇥-- read in pages of MAX_RANGE (GetRangeAsync's largest count), each after the last key read (entries have no sort key)
⇥⇥local wanted = math.clamp(math.floor(limit or MAX_LIST), 1, MAX_LIST)
⇥⇥local after: string? = nil
⇥⇥while wanted > 0 do
⇥⇥⇥local count = math.min(wanted, MAX_RANGE)
⇥⇥⇥local lower = if after ~= nil then { key = after } else nil
⇥⇥⇥local ok, items = safely("List", function()
⇥⇥⇥⇥if lower == nil then
⇥⇥⇥⇥⇥return map(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count)
⇥⇥⇥⇥end
⇥⇥⇥⇥return map(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count, lower)
⇥⇥⇥end)
⇥⇥⇥if not ok or type(items) ~= "table" then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥for _, item in items do
⇥⇥⇥⇥local entry = OpenMatches.parse(if type(item) == "table" then item.value else nil)
⇥⇥⇥⇥if entry ~= nil and entry.QueueId == queueId then
⇥⇥⇥⇥⇥table.insert(list, entry)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥local last = items[#items]
⇥⇥⇥if #items < count or type(last) ~= "table" or type(last.key) ~= "string" then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥after = last.key
⇥⇥⇥wanted -= count
⇥⇥end
⇥⇥return list
]==], [==[⇥⇥local list: { OpenMatch } = {}
⇥⇥local count = math.clamp(math.floor(limit or 50), 1, MAX_RANGE)
⇥⇥local ok, items = safely("List", function()
⇥⇥⇥return map(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count)
⇥⇥end)
⇥⇥if not ok or type(items) ~= "table" then
⇥⇥⇥return list
⇥⇥end
⇥⇥for _, item in items do
⇥⇥⇥local entry = OpenMatches.parse(if type(item) == "table" then item.value else nil)
⇥⇥⇥if entry ~= nil and entry.QueueId == queueId then
⇥⇥⇥⇥table.insert(list, entry)
⇥⇥⇥end
⇥⇥end
⇥⇥return list
]==] },
	{ [==[local MAX_RANGE = 200
local MAX_LIST = 1000 -- (audit 2026-11-13, Lows: server_match#41) List reads up to this many entries, MAX_RANGE a call
]==], [==[local MAX_RANGE = 200
]==] },
} },
{ "ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel", 2107395774, 3114318120, {
	{ [==[⇥self:_cancel(session, reason, true)
⇥-- (audit 2026-11-13, Lows: server_match#29) a living jumper got its body back mid-jump from outside: the movement
⇥-- grace every other hand-back gives (landing, cancel); a death needs none
⇥if reason == Reason.StateChanged then
⇥⇥self._env.GrantGrace(id, CONFIG.LandingGrace)
⇥end
end
]==], [==[⇥self:_cancel(session, reason, true)
end
]==] },
	{ [==[function SuperJumpModel._startCharge(self: Model, id: CombatantId, kind: TargetKind, targetId: CombatantId?): (boolean, string?)
⇥local env = self._env
⇥-- (audit 2026-11-13, Lows: server_match#29) S2: the movement checks run now, before the charge: a teleport made just
⇥-- before is pulled back, and the charge holds the body where they left it
⇥local checkNow = env.CheckNow
⇥if checkNow ~= nil then
⇥⇥checkNow(id)
⇥end
⇥local feet = env.GetFeet(id)
]==], [==[function SuperJumpModel._startCharge(self: Model, id: CombatantId, kind: TargetKind, targetId: CombatantId?): (boolean, string?)
⇥local env = self._env
⇥local feet = env.GetFeet(id)
]==] },
	{ [==[⇥IsTrusted: ((id: CombatantId) -> boolean)?,
⇥-- (audit 2026-11-13, Lows: server_match#29) S2: MovementValidationService:CheckNow, run before the charge (a scripted
⇥-- state the movement checks exempt), so a teleport made just before is judged, not laundered. nil = no checks.
⇥CheckNow: ((id: CombatantId) -> ())?,
]==], [==[⇥IsTrusted: ((id: CombatantId) -> boolean)?,
]==] },
} },
{ "ServerScriptService.Server.Services.SuperJumpService.Adapter", 2254571987, 612294267, {
	{ [==[⇥⇥IsTrusted = function(id: CombatantId): boolean
⇥⇥⇥local ok, trusted = pcall(movement.IsTrusted, movement, id)
⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#29) a failing check still counts as trusted (fail open, as before) but is
⇥⇥⇥-- logged now, at most once per TRUST_WARN_EVERY s (respawn plans ask every frame)
⇥⇥⇥if not ok and os.clock() - lastTrustWarn >= TRUST_WARN_EVERY then
⇥⇥⇥⇥lastTrustWarn = os.clock()
⇥⇥⇥⇥log:Warn("IsTrusted(%d) failed, treated as trusted: %s", id, tostring(trusted))
⇥⇥⇥end
⇥⇥⇥return not ok or trusted ~= false
⇥⇥end,
⇥⇥-- (audit 2026-11-13, Lows: server_match#29) S2: the movement checks run before the charge (SuperJumpModel), players
⇥⇥-- only (bots are server-driven), as SpecialService does
⇥⇥CheckNow = function(id: CombatantId)
⇥⇥⇥local combatant = characters:GetCombatant(id)
⇥⇥⇥if combatant == nil or combatant.Player == nil then
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥⇥local ok, err = pcall(movement.CheckNow, movement, id)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Warn("CheckNow(%d) failed: %s", id, tostring(err))
⇥⇥⇥end
⇥⇥end,
]==], [==[⇥⇥IsTrusted = function(id: CombatantId): boolean
⇥⇥⇥local ok, trusted = pcall(movement.IsTrusted, movement, id)
⇥⇥⇥return not ok or trusted ~= false
⇥⇥end,
]==] },
	{ [==[⇥local savedCollide: { [CombatantId]: boolean } = {}
⇥local lastTrustWarn = -math.huge -- (audit 2026-11-13, Lows: server_match#29) os.clock() of the last IsTrusted warning
]==], [==[⇥local savedCollide: { [CombatantId]: boolean } = {}
]==] },
	{ [==[local MESSAGE_EVENT = "SuperJumpEvent"
local TRUST_WARN_EVERY = 30 -- (audit 2026-11-13, Lows: server_match#29) seconds between two "IsTrusted failed" warnings
]==], [==[local MESSAGE_EVENT = "SuperJumpEvent"
]==] },
} },
{ "ServerScriptService.Server.Services.ObjectiveService", 1293427938, 3752636716, {
	{ [==[⇥killVolumes = {}
⇥participantFilter = nil
⇥table.clear(takenAt) -- (audit 2026-11-13, Lows: server_match#48)
]==], [==[⇥killVolumes = {}
⇥participantFilter = nil
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_match#48) not within DROP_REQUEST_COOLDOWN of the pickup (Info: a quick press is no cheat)
⇥local sinceTaken = environment().Now() - (takenAt[payload.ObjectiveId] or -math.huge)
⇥if sinceTaken < DROP_REQUEST_COOLDOWN then
⇥⇥report(player, "Info", string.format("drop request %.2f s after the pickup", sinceTaken))
⇥⇥return
⇥end
⇥ObjectiveService:DropFlag(combatant.Id, FlagRules.DropReasons.Request)
end
]==], [==[⇥ObjectiveService:DropFlag(combatant.Id, FlagRules.DropReasons.Request)
end
]==] },
	{ [==[⇥for _, event in events do
⇥⇥touched[event.ObjectiveId] = true
⇥⇥if event.Kind == FlagRules.Kinds.Taken then
⇥⇥⇥takenAt[event.ObjectiveId] = environment().Now() -- (audit 2026-11-13, Lows: server_match#48) DROP_REQUEST_COOLDOWN
⇥⇥end
]==], [==[⇥for _, event in events do
⇥⇥touched[event.ObjectiveId] = true
]==] },
	{ [==[local participantFilter: Participants.Filter? = nil -- the match roster query (SetParticipantFilter)
local takenAt: { [string]: number } = {} -- (audit 2026-11-13, Lows: server_match#48) objective id -> when it was last taken
]==], [==[local participantFilter: Participants.Filter? = nil -- the match roster query (SetParticipantFilter)
]==] },
	{ [==[local DROP_UNVERIFIED = "Unverified" -- Chat 24B: the carrier's movement failed validation
-- (audit 2026-11-13, Lows: server_match#48) a carrier's drop request is refused this long (s) after it took the flag:
-- no drop / pass spam (banners to everyone, inflated Pickups). As long as FlagConfig.PickupCooldown and FlagCarry's
-- PendingSeconds, so a press refused for it always passes when the client sends it again.
local DROP_REQUEST_COOLDOWN = 1.5
]==], [==[local DROP_UNVERIFIED = "Unverified" -- Chat 24B: the carrier's movement failed validation
]==] },
	{ [==[⇥  * RequestObjectiveAction { ObjectiveId, Action = "DropFlag" }: the carrier drops its flag
⇥    (rejects are reported to SecurityService as "Objective.Action"); (audit 2026-11-13, Lows: server_match#48)
⇥    not within DROP_REQUEST_COOLDOWN (1.5 s) of its pickup.
]==], [==[⇥  * RequestObjectiveAction { ObjectiveId, Action = "DropFlag" }: the carrier drops its flag
⇥    (rejects are reported to SecurityService as "Objective.Action").
]==] },
} },
{ "ServerScriptService.Server.Services.ModeService.ModeRegistry", 3812304760, 4194477908, {
	{ [==[⇥-- (audit 2026-11-13, Lows: server_match#48) and a whole number up to the sanity bound MAX_SCORE_LIMIT
⇥if scoreLimit ~= nil and (not isFiniteNumber(scoreLimit) or scoreLimit <= 0 or scoreLimit % 1 ~= 0 or scoreLimit > MAX_SCORE_LIMIT) then
⇥⇥error(
⇥⇥⇥string.format(
⇥⇥⇥⇥"ModeService:ResolveSettings: ScoreLimit must be a finite number > 0, a whole number up to %d (got %s)",
⇥⇥⇥⇥MAX_SCORE_LIMIT,
⇥⇥⇥⇥tostring(scoreLimit)
⇥⇥⇥),
⇥⇥⇥2
⇥⇥)
⇥end
]==], [==[⇥if scoreLimit ~= nil and (not isFiniteNumber(scoreLimit) or scoreLimit <= 0) then
⇥⇥error("ModeService:ResolveSettings: ScoreLimit must be a finite number > 0 (got " .. tostring(scoreLimit) .. ")", 2)
⇥end
]==] },
	{ [==[⇥for key, weaponId in list do
⇥⇥count += 1
⇥⇥if count > MAX_WEAPON_RESTRICTIONS then -- (audit 2026-11-13, Lows: server_match#48) a sanity bound
⇥⇥⇥error(string.format("ModeService:ResolveSettings: WeaponRestrictions must list at most %d weapon ids", MAX_WEAPON_RESTRICTIONS), 3)
⇥⇥end
]==], [==[⇥for key, weaponId in list do
⇥⇥count += 1
]==] },
	{ [==[local MAX_ID_LENGTH = 64
-- (audit 2026-11-13, Lows: server_match#48) sanity bounds for every caller: they refuse absurd or malformed values
-- only. Custom lobbies clamp tighter before this (SettingsRules: ScoreLimit 1..100, 16 weapon ids); server configs
-- stay free well beyond any real setting (the rotation's Team Deathmatch limit has been 500, 250 and now 100), so a
-- config raise never stops a round from starting.
local MAX_SCORE_LIMIT = 10000 -- a ScoreLimit is also a whole number > 0
local MAX_WEAPON_RESTRICTIONS = 64 -- weapon ids in WeaponRestrictions
]==], [==[local MAX_ID_LENGTH = 64
]==] },
} },
{ "ServerScriptService.Server.Modes.DuelMode", 2885242842, 1926994628, {
	{ [==[⇥⇥if #members > 0 and alive == 0 and waited < RULES.IntermissionMax then -- (audit 2026-11-13, Lows: server_match#48)
]==], [==[⇥⇥if #members > 0 and alive == 0 then
]==] },
	{ [==[-- Everyone on a team is back, or IntermissionMax has passed: (audit 2026-11-13, Lows: server_match#48) then the next
-- round starts even while a side has nobody alive (it waited for one before, so a fighter whose respawn never came
-- stalled the duel); that round plays out under the round rules (a side without fighters loses it by Time).
]==], [==[-- Everyone on a team is back (or, after IntermissionMax, each side has someone alive).
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 16 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
