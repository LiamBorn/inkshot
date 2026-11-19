-- audit-server rollback part 8 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part8") or Instance.new("StringValue")
part.Name = "Part8"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.CrateService.CrateRoll", 341378648, 486588979, {
	{ [==[-- (audit 2026-11-12, D5) One weighted draw over CrateConfig.finalOdds.
function CrateRoll.pickSkin(crateId: string, rng: Random): CrateConfig.FinalOdd?
⇥local rows = CrateConfig.finalOdds(crateId)
⇥local total = 0
⇥for _, row in rows do
⇥⇥total += row.Percent
⇥end
⇥if total <= 0 then
⇥⇥return nil
⇥end
⇥local x = rng:NextNumber() * total
⇥local sum = 0
⇥for _, row in rows do
⇥⇥sum += row.Percent
⇥⇥if x < sum then
⇥⇥⇥return row
⇥⇥end
⇥end
⇥return rows[#rows]
end

function CrateRoll.roll(crateId: string, rng: Random, rigTier: string?): Roll
⇥local tier: string? = nil
⇥local rigged = false
⇥if rigTier ~= nil then
⇥⇥tier = CrateRoll.rigTier(crateId, rigTier)
⇥⇥rigged = tier ~= nil
⇥end
⇥if tier == nil then
⇥⇥-- (audit 2026-11-12, D5) an ordinary roll: the skin straight from the shown odds
⇥⇥local row = CrateRoll.pickSkin(crateId, rng)
⇥⇥assert(row ~= nil, "CrateRoll: unknown crate or no odds: " .. tostring(crateId))
⇥⇥return { Tier = row.Tier, SkinId = row.SkinId, Rigged = false }
⇥end]==], [==[function CrateRoll.roll(crateId: string, rng: Random, rigTier: string?): Roll
⇥local tier: string? = nil
⇥local rigged = false
⇥if rigTier ~= nil then
⇥⇥tier = CrateRoll.rigTier(crateId, rigTier)
⇥⇥rigged = tier ~= nil
⇥end
⇥if tier == nil then
⇥⇥tier = CrateRoll.pickTier(crateId, rng)
⇥end]==] },
	{ [==[⇥  CrateRoll.roll(crateId, rng, rigTier?) -> { Tier, SkinId, Rigged }
⇥      (audit 2026-11-12, D5) one draw over CrateConfig.finalOdds (pickSkin: weights = each skin's Percent): the odds
⇥      the Shop and the crate pop-up show are this roll's own table (the same chances as the old tier-then-uniform draw).
⇥  CrateRoll.pickSkin(crateId, rng) -> FinalOdd?      that draw alone (nil: no odds)]==], [==[⇥  CrateRoll.roll(crateId, rng, rigTier?) -> { Tier, SkinId, Rigged }
⇥      the tier by CrateConfig.oddsOf (only tiers the crate has skins of), then a uniform skin of that tier.]==] },
} },
{ "ServerScriptService.Server.Services.CrateService.CrateCore", 1656282736, 3428518961, {
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#32) at most CrateConfig.MaxGive per call, as the config and the message say
⇥if type(count) ~= "number" or count ~= math.floor(count) or count < 1 or count > CrateConfig.MaxGive then
⇥⇥return false, M.GiveCount
]==], [==[⇥if type(count) ~= "number" or count ~= math.floor(count) or count < 1 then
⇥⇥return false, M.GiveCount
]==] },
	{ [==[⇥GiveCount = string.format("Give 1 to %d crates", CrateConfig.MaxGive), -- (audit 2026-11-13, Lows: server_meta#32) MaxGive per call
]==], [==[⇥GiveCount = "Give at least 1 crate",
]==] },
	{ [==[⇥local crate = if CrateConfig.IsCrate(crateId) then CrateConfig.ById[crateId] else nil
⇥if crate == nil then
⇥⇥return false, M.UnknownCrate, R.Unknown
⇥end
⇥-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems is a paid random item: never opened where they are
⇥-- restricted (a check that fails counts as restricted)
⇥local restricted = self._deps.PaidRandomRestricted
⇥if restricted ~= nil then
⇥⇥local checked, answer = pcall(restricted, player, crate.Id)
⇥⇥if not checked or answer ~= false then
⇥⇥⇥return false, M.Restricted, R.Restricted
⇥⇥end
⇥end
⇥if self._deps.IsDeployed(player) then
⇥⇥return false, M.Lobby, R.NotInLobby
⇥end]==], [==[⇥local crate = if CrateConfig.IsCrate(crateId) then CrateConfig.ById[crateId] else nil
⇥if crate == nil then
⇥⇥return false, M.UnknownCrate, R.Unknown
⇥end
⇥if self._deps.IsDeployed(player) then
⇥⇥return false, M.Lobby, R.NotInLobby
⇥end]==] },
	{ [==[⇥RigCount = string.format("Rig 0 to %d crates", CrateConfig.MaxOpen),
⇥Restricted = "This crate can't be opened on your account (paid random items aren't available)", -- (audit 2026-11-12, D5)
})]==], [==[⇥RigCount = string.format("Rig 0 to %d crates", CrateConfig.MaxOpen),
})]==] },
	{ [==[⇥Busy = "Busy",
⇥Error = "Error",
⇥Restricted = "Restricted", -- (audit 2026-11-12, D5)
})]==], [==[⇥Busy = "Busy",
⇥Error = "Error",
})]==] },
	{ [==[⇥QueueMax: number?,
⇥-- (audit 2026-11-12, D5 / server_meta#6) whether this player may not open this crate: a crate type sold for gems where
⇥-- paid random items are restricted (CrateService: PolicyService, fail closed). nil = never restricted (specs)
⇥PaidRandomRestricted: ((player: any, crateId: string) -> boolean)?,
}]==], [==[⇥QueueMax: number?,
}]==] },
} },
{ "ServerStorage.Tests.Crates.CrateAdmin.spec", 4261463941, 2268361435, {
	{ [==[⇥⇥⇥local studio = { IsStudio = true }
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Mythic", 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Rare", 0).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Rare", CrateConfig.MaxOpen + 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, { Services = {}, IsStudio = true }), "Rare", 1).Ok).toBe(false)]==], [==[⇥⇥⇥t.expect(def.Run(newCtx(service), "Mythic", 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service), "Rare", 0).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service), "Rare", CrateConfig.MaxOpen + 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, { Services = {} }), "Rare", 1).Ok).toBe(false)]==] },
	{ [==[⇥⇥⇥t.expect(def.Run(newCtx(service, { IsStudio = true }), "Epic", 1).Text).toBe("Your next 1 crate roll Epic (this server only, your own crates)")
⇥⇥end)

⇥⇥t.it("(audit 2026-11-12, D3) never rigs on a live server", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local result = def.Run(newCtx(service), "Legendary", 3)
⇥⇥⇥t.expect(result.Ok).toBe(false)
⇥⇥⇥t.expect(result.Text).toContain("Studio")
⇥⇥⇥t.expect(#service.Rigs).toBe(0)
⇥⇥end)]==], [==[⇥⇥⇥t.expect(def.Run(newCtx(service), "Epic", 1).Text).toBe("Your next 1 crate roll Epic (this server only, your own crates)")
⇥⇥end)]==] },
	{ [==[⇥⇥t.it("rigs the caller's own next rolls and logs it (in Studio)", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local caller = fakePlayer(1001, "Boss")
⇥⇥⇥local ctx = newCtx(service, { Caller = caller, IsStudio = true })]==], [==[⇥⇥t.it("rigs the caller's own next rolls and logs it", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local caller = fakePlayer(1001, "Boss")
⇥⇥⇥local ctx = newCtx(service, { Caller = caller })]==] },
} },
{ "ServerStorage.Tests.Data.AdminRewards.spec", 3676812022, 3538775974, {
	{ [==[⇥⇥t.it("(audit 2026-11-12, D3) a non-admin given a power earns nothing either; watching (Spectate) isn't a power", function()
⇥⇥⇥local target = attributable(Support.fakePlayer(507, "Target"))
⇥⇥⇥Powers.SetForPlayer(target, "InfInk", true)
⇥⇥⇥t.expect(RewardPolicy.isAdminRound(target, Powers.UsedThisRound)).toBe(true)]==], [==[⇥⇥t.it("(review fix) a non-admin given a power keeps their rewards; watching (Spectate) isn't a power", function()
⇥⇥⇥local target = attributable(Support.fakePlayer(507, "Target"))
⇥⇥⇥Powers.SetForPlayer(target, "InfInk", true)
⇥⇥⇥t.expect(RewardPolicy.isAdminRound(target, Powers.UsedThisRound)).toBe(false)]==] },
} },
{ "ServerScriptService.Server.Services.SecurityService.SuspicionModel", 3929427202, 602418934, {
	{ [==[⇥if added > 0 then
⇥⇥entry.Score += added
⇥⇥if hard then
⇥⇥⇥entry.Hard += added
⇥⇥⇥local byCategory = entry.HardBy -- (audit 2026-11-12, D4)
⇥⇥⇥if byCategory == nil then
⇥⇥⇥⇥byCategory = {}
⇥⇥⇥⇥entry.HardBy = byCategory
⇥⇥⇥end
⇥⇥⇥byCategory[category] = (byCategory[category] or 0) + added
⇥⇥end]==], [==[⇥if added > 0 then
⇥⇥entry.Score += added
⇥⇥if hard then
⇥⇥⇥entry.Hard += added
⇥⇥end]==] },
	{ [==[⇥⇥if entry.Score >= level.Enter and entry.Hard >= (level.MinHard or 0) and enoughKinds(policy, entry, level) then]==], [==[⇥⇥if entry.Score >= level.Enter and entry.Hard >= (level.MinHard or 0) then]==] },
	{ [==[⇥if entry.Hard < EPSILON then
⇥⇥entry.Hard = 0
⇥end
⇥-- (audit 2026-11-12, D4) each category's evidence decays with the total
⇥local byCategory = entry.HardBy
⇥if byCategory ~= nil then
⇥⇥for category, value in byCategory do
⇥⇥⇥local decayed = value * factor
⇥⇥⇥byCategory[category] = if decayed < EPSILON then nil else decayed
⇥⇥end
⇥end
⇥entry.Updated = now
end

-- (audit 2026-11-12, D4 / server_meta#7) Whether `entry` has the kinds of evidence `level` asks for: MinHardCategories
-- categories with at least HardCategoryMin of decayed evidence each, or one CertainCategories category with that much.
local function enoughKinds(policy: Policy, entry: Entry, level: any): boolean
⇥local needed = level.MinHardCategories
⇥if type(needed) ~= "number" or needed <= 1 then
⇥⇥return true
⇥end
⇥local floor = (policy :: any).HardCategoryMin or 10
⇥local certain: { string } = (policy :: any).CertainCategories or {}
⇥local kinds = 0
⇥for category, value in entry.HardBy or {} do
⇥⇥if value >= floor then
⇥⇥⇥if table.find(certain, category) ~= nil then
⇥⇥⇥⇥return true
⇥⇥⇥end
⇥⇥⇥kinds += 1
⇥⇥end
⇥end
⇥return kinds >= needed
end]==], [==[⇥if entry.Hard < EPSILON then
⇥⇥entry.Hard = 0
⇥end
⇥entry.Updated = now
end]==] },
	{ [==[⇥table.clear(entry.Counts)
⇥table.clear(entry.Incidents)
⇥entry.HardBy = {} -- (audit 2026-11-12, D4)
end]==], [==[⇥table.clear(entry.Counts)
⇥table.clear(entry.Incidents)
end]==] },
	{ [==[⇥⇥Counts = {},
⇥⇥Incidents = {},
⇥⇥HardBy = {}, -- (audit 2026-11-12, D4)
⇥}
end]==], [==[⇥⇥Counts = {},
⇥⇥Incidents = {},
⇥}
end]==] },
	{ [==[⇥Counts: { [string]: number }, -- reports per category
⇥Incidents: { [string]: Incident },
⇥HardBy: { [string]: number }, -- (audit 2026-11-12, D4) each evidence category's share of Hard, decayed with it
}]==], [==[⇥Counts: { [string]: number }, -- reports per category
⇥Incidents: { [string]: Incident },
}]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
	{ [==[⇥* levels: up to the highest level whose Enter (and MinHard) is met; down only after MinDuration,
⇥  to the highest level whose Exit is still met.
⇥* (audit 2026-11-12, D4 / server_meta#7) a level with MinHardCategories (Kick) also needs that many evidence categories
⇥  (Entry.HardBy: each category's decayed evidence, counted at HardCategoryMin) unless a CertainCategories one has that
⇥  much: one rule's reports alone never kick.]==], [==[⇥* levels: up to the highest level whose Enter (and MinHard) is met; down only after MinDuration,
⇥  to the highest level whose Exit is still met.]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.CustomLobbyCore", 813239223, 2769897597, {
	{ [==[⇥-- (audit 2026-11-13, round 4: shared#33) QueueConfig.Custom.KeepJoinAttemptsOnLeave (false = the old reset on leave)
⇥if self._config.KeepJoinAttemptsOnLeave == true then
⇥⇥keepBucketAfterLeave(self._attempts, self._attemptsLeft, userId)
⇥else
⇥⇥self._attempts:Reset(userId)
⇥end
]==], [==[⇥self._attempts:Reset(userId)
]==] },
	{ [==[-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;
-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),
-- checked at every leave
local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)
⇥left[userId] = true
⇥for id in left do
⇥⇥if limiter:GetTokens(id) >= limiter.Burst then
⇥⇥⇥limiter:Reset(id)
⇥⇥⇥left[id] = nil
⇥⇥end
⇥end
end

function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)
]==], [==[function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)
]==] },
	{ [==[⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),
⇥⇥_attemptsLeft = {}, -- (audit 2026-11-13, round 4: shared#33)
]==], [==[⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),
]==] },
	{ [==[⇥_attempts: RateLimiter.RateLimiter,
⇥_attemptsLeft: { [number]: boolean }, -- (audit 2026-11-13, round 4: shared#33) players who left with a bucket not yet full
]==], [==[⇥_attempts: RateLimiter.RateLimiter,
]==] },
	{ [==[⇥self._log:Warn("could not claim a global code for lobby %s", code)
⇥return nil
end

--[[
⇥(audit 2026-11-13, round 4: server_match#36) Phase 2, on MatchmakingService's tick: claims each living
⇥lobby's code in the shared map again once its CodeRefreshAt is due (every CODE_REFRESH s), so the claim
⇥(CodeRegistry.CLAIM_TTL) lasts while the lobby lives. Never renames a lobby: a "Taken" (another server holds the
⇥code: our claim had lapsed) is logged and the lobby keeps its code; an "Error" is tried again CODE_RETRY s later.
⇥One claim per lobby at a time, spawned (the tick never waits for MemoryStore); a lobby that closed while its claim
⇥was in flight releases the claim again, as ConfirmCodeAsync does. A local registry: nothing to do. Returns the
⇥codes whose claim it started.
]]
function CustomLobbyCore.RefreshCodes(self: CustomLobbyCore): { string }
⇥local started: { string } = {}
⇥if self._codes.Kind ~= "MemoryStore" then
⇥⇥return started
⇥end
⇥local now = self._now()
⇥for code, lobby in self._lobbies do
⇥⇥local due = lobby.CodeRefreshAt
⇥⇥if due ~= nil and now >= due then
⇥⇥⇥lobby.CodeRefreshAt = nil -- in flight: set again when the claim answers
⇥⇥⇥table.insert(started, code)
⇥⇥⇥task.spawn(function()
⇥⇥⇥⇥local outcome = self._codes:ClaimAsync(code)
⇥⇥⇥⇥if outcome == "Claimed" and self._lobbies[code] == nil then
⇥⇥⇥⇥⇥self._codes:ReleaseAsync(code) -- the lobby closed meanwhile: its own release may have landed first
⇥⇥⇥⇥end
⇥⇥⇥⇥if self._lobbies[lobby.Id] ~= lobby then
⇥⇥⇥⇥⇥return -- closed: nothing left to refresh
⇥⇥⇥⇥end
⇥⇥⇥⇥if outcome == "Taken" and lobby.Id == code then
⇥⇥⇥⇥⇥-- another server holds the code (our claim had lapsed): logged, never renamed
⇥⇥⇥⇥⇥self._log:Warn("lobby %s keeps its code: another server holds its claim", code)
⇥⇥⇥⇥end
⇥⇥⇥⇥lobby.CodeRefreshAt = if outcome == "Error" then self._now() + CODE_RETRY else self._now() + CODE_REFRESH
⇥⇥⇥end)
⇥⇥end
⇥end
⇥return started
end

--[[
⇥(audit 2026-11-13, round 4: server_match#36) Phase 2, at shutdown (MatchmakingService:Stop): releases
⇥every living lobby's code claim in the shared map now (a closing server's claims stayed 12 h) and stops their
⇥refresh. Spawned, one per code like the Closed hook's release, so no other service's Stop (DataService's saves)
⇥waits for MemoryStore; a release that does not finish lapses within CodeRegistry.CLAIM_TTL. The lobbies end with
⇥the server. A local registry: nothing to do. Returns the codes released.
]]
function CustomLobbyCore.ReleaseCodes(self: CustomLobbyCore): { string }
⇥local released: { string } = {}
⇥if self._codes.Kind ~= "MemoryStore" then
⇥⇥return released
⇥end
⇥for code, lobby in self._lobbies do
⇥⇥lobby.CodeRefreshAt = nil
⇥⇥table.insert(released, code)
⇥⇥task.spawn(self._codes.ReleaseAsync, self._codes, code)
⇥end
⇥return released
end
]==], [==[⇥self._log:Warn("could not claim a global code for lobby %s", code)
⇥return nil
end
]==] },
	{ [==[⇥⇥CreatedAt = self._now(),
⇥⇥InMatchSince = nil,
⇥⇥-- (audit 2026-11-13, round 4: server_match#36) the Created hook makes the first claim
⇥⇥CodeRefreshAt = self._now() + CODE_REFRESH,
⇥}
]==], [==[⇥⇥CreatedAt = self._now(),
⇥⇥InMatchSince = nil,
⇥}
]==] },
	{ [==[local CREATE_COOLDOWN = 5
-- (audit 2026-11-13, round 4: server_match#36) seconds between two claims of a living lobby's code in the
-- shared map (RefreshCodes, on MatchmakingService's tick); a claim lives CodeRegistry.CLAIM_TTL, a few of these
local CODE_REFRESH = 300
CustomLobbyCore.CODE_REFRESH = CODE_REFRESH
-- (audit 2026-11-13, round 4: server_match#36) seconds before a claim that met a MemoryStore "Error" is
-- tried again (not every tick: an outage would spend the experience's shared MemoryStore budget and log each second)
local CODE_RETRY = 15
CustomLobbyCore.CODE_RETRY = CODE_RETRY
]==], [==[local CREATE_COOLDOWN = 5
]==] },
	{ [==[⇥LastMatchEndedAt: number?, -- Chat 24B (L2): the start cooldown runs from here
⇥-- (audit 2026-11-13, round 4: server_match#36) when its code is next claimed again in the shared map
⇥-- (phase 2: RefreshCodes, on the tick); nil while that claim is in flight and after the shutdown's release
⇥CodeRefreshAt: number?,
}
]==], [==[⇥LastMatchEndedAt: number?, -- Chat 24B (L2): the start cooldown runs from here
}
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_match#36) a MemoryStore "Error" is no collision: the lobby keeps its code
⇥⇥-- (unique on this server, unconfirmed across servers; CodeRegistry logged it); only "Taken" renames
⇥⇥if self._codes:ClaimAsync(code) ~= "Taken" then
⇥⇥⇥if self._lobbies[code] == nil then
]==], [==[⇥⇥if self._codes:ConfirmAsync(code) then
⇥⇥⇥if self._lobbies[code] == nil then
]==] },
	{ [==[⇥self._attempts:Reset(userId)
⇥self._lastCreate[userId] = nil
end
]==], [==[⇥self._attempts:Reset(userId)
end
]==] },
	{ [==[⇥if targetUserId == host.UserId then
⇥⇥return false, "TargetIsSelf"
⇥end
⇥if lobby.State == "Starting" then
⇥⇥return false, "MatchInProgress" -- (audit 2026-11-12, server_match#9) the launch already took the player list
⇥end
]==], [==[⇥if targetUserId == host.UserId then
⇥⇥return false, "TargetIsSelf"
⇥end
]==] },
	{ [==[⇥self._lobbies[code] = lobby
⇥self._lobbyOf[host.UserId] = code
⇥self._lastCreate[host.UserId] = self._now()
]==], [==[⇥self._lobbies[code] = lobby
⇥self._lobbyOf[host.UserId] = code
]==] },
	{ [==[⇥if self._lobbyOf[host.UserId] ~= nil then
⇥⇥return nil, "AlreadyInLobby", nil
⇥end
⇥-- (audit 2026-11-12, server_match#8) Create / Close spam can't burn the shared MemoryStore budget (a local code
⇥-- registry costs nothing: no cooldown there)
⇥local lastCreate = self._lastCreate[host.UserId]
⇥if self._codes.Kind == "MemoryStore" and lastCreate ~= nil and self._now() - lastCreate < CREATE_COOLDOWN then
⇥⇥return nil, "CreateCooldown", nil
⇥end
⇥local code = self:_generateCode()]==], [==[⇥if self._lobbyOf[host.UserId] ~= nil then
⇥⇥return nil, "AlreadyInLobby", nil
⇥end
⇥local code = self:_generateCode()]==] },
	{ [==[⇥⇥_reconnect = {},
⇥⇥_lastCreate = {},
]==], [==[⇥⇥_reconnect = {},
]==] },
	{ [==[⇥_reconnect: { [number]: ReconnectRecord },
⇥_lastCreate: { [number]: number }, -- (audit 2026-11-12, server_match#8) UserId -> when they last opened a room
]==], [==[⇥_reconnect: { [number]: ReconnectRecord },
]==] },
	{ [==[local CustomLobbyCore = {}
CustomLobbyCore.__index = CustomLobbyCore

-- (audit 2026-11-12, server_match#8) seconds between two rooms one player opens: every Create and Close claims or
-- releases the code across servers (about 3 MemoryStore calls), and the experience shares one MemoryStore budget
local CREATE_COOLDOWN = 5
]==], [==[local CustomLobbyCore = {}
CustomLobbyCore.__index = CustomLobbyCore
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService.MovementValidator", 2660607478, 742459240, {
	{ [==[⇥⇥⇥⇥distrust(track, now) -- M1
⇥⇥⇥⇥-- (audit 2026-11-13, decision 8, server_match#22) the second report without touching the ground pulls the root
⇥⇥⇥⇥-- back to its last grounded position (bots: never)
⇥⇥⇥⇥track.FlightStrikes += 1
⇥⇥⇥⇥local grounded = track.LastGroundedPosition
⇥⇥⇥⇥if self._flightPullBack and track.FlightStrikes >= 2 and grounded ~= nil and not track.ServerDriven then
⇥⇥⇥⇥⇥pullBackTo(track, now, grounded)
⇥⇥⇥⇥⇥return demote, grounded
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥track.AirSince = now
]==], [==[⇥⇥⇥⇥distrust(track, now) -- M1
⇥⇥⇥end
⇥⇥⇥track.AirSince = now
]==] },
	{ [==[⇥if sample.Grounded then
⇥⇥track.LastGroundedPosition = position -- (audit 2026-11-13, decision 8, server_match#22) the flight pull-back target
⇥end
⇥-- Flight: hovering well above the ground without falling.
⇥local profile = CharacterState.GetInfo(state).Speed
]==], [==[⇥-- Flight: hovering well above the ground without falling.
⇥local profile = CharacterState.GetInfo(state).Speed
]==] },
	{ [==[⇥if exempt(track, now) or last == nil then
⇥⇥-- (audit 2026-11-13, decision 8, server_match#19) a spawn's grace is still judged from the spawn point: a move past
⇥⇥-- the budget for the whole time since then (uncapped: a join-time hang catches up) is a teleport, pulled back to
⇥⇥-- it. A scripted state or an exemption moves the body itself: the point follows it (a jump-pad arc that fits too).
⇥⇥local anchor = track.SpawnAnchor
⇥⇥if anchor ~= nil and self._gracePullBack then
⇥⇥⇥if next(track.Exempt) ~= nil or MovementValidator.CapFor(track.State) == nil then
⇥⇥⇥⇥track.SpawnAnchor = position
⇥⇥⇥⇥track.SpawnAnchorTime = now
⇥⇥⇥elseif now < track.GraceUntil then
⇥⇥⇥⇥local ratio, detail = self:_teleportRatio(track, id, now, anchor, position, nil, now - track.SpawnAnchorTime)
⇥⇥⇥⇥if ratio > 1 then
⇥⇥⇥⇥⇥local pending = track.Correction
⇥⇥⇥⇥⇥if pending ~= nil and now < track.CorrectionUntil then
⇥⇥⇥⇥⇥⇥return demote, pending -- M1: the client has not received it yet: pulled back again, silently
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥self._report(id, "Movement.Teleport", "Medium", detail .. " from the spawn point: pulled back")
⇥⇥⇥⇥⇥pullBackTo(track, now, anchor)
⇥⇥⇥⇥⇥track.SpawnAnchorTime = now -- the client moves on from the spawn point once it has it
⇥⇥⇥⇥⇥return demote, anchor
⇥⇥⇥⇥elseif now < track.LaunchUntil then
⇥⇥⇥⇥⇥track.SpawnAnchor = position -- (jump pads) the launch budget is spent along the arc, not after it
⇥⇥⇥⇥⇥track.SpawnAnchorTime = now
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
]==], [==[⇥if exempt(track, now) or last == nil then
]==] },
	{ [==[⇥⇥track.GroundedSince = track.GroundedSince or now
⇥⇥track.FlightStrikes = 0 -- (audit 2026-11-13, decision 8, server_match#22) the ground ends a flight streak
]==], [==[⇥⇥track.GroundedSince = track.GroundedSince or now
]==] },
	{ [==[⇥track.DropUntil = math.max(track.DropUntil, now + SECURITY.DistrustSeconds)
end

-- (audit 2026-11-13, decision 8, server_match#19 #22) pulls back to `target`: it becomes the history (the last validated
-- position) and stays pending for CorrectionHold; distrusted (a carried flag drops)
local function pullBackTo(track: Track, now: number, target: Vector3)
⇥track.Correction = target
⇥track.CorrectionUntil = now + SECURITY.CorrectionHold
⇥table.clear(track.Points)
⇥table.insert(track.Points, { Time = now, Position = target })
⇥track.LastMoveTime = now
⇥track.SpeedStrikes = 0
⇥track.AirSince = nil
⇥track.MoveSpeed = 0
⇥track.HoldEnd = -math.huge
⇥distrust(track, now)
end
]==], [==[⇥track.DropUntil = math.max(track.DropUntil, now + SECURITY.DistrustSeconds)
end
]==] },
	{ [==[⇥to: Vector3,
⇥stallCap: number?,
⇥since: number? -- (audit 2026-11-13, decision 8, server_match#19) the elapsed time itself (uncapped), else the rule above
): (number, string)
⇥local elapsed = if since ~= nil then math.max(since, 0) else math.min(math.max(now - track.LastMoveTime, 0), stallCap or V.MaxStall)
]==], [==[⇥to: Vector3,
⇥stallCap: number?
): (number, string)
⇥local elapsed = math.min(math.max(now - track.LastMoveTime, 0), stallCap or V.MaxStall)
]==] },
	{ [==[⇥local track = self:_track(id, now)
⇥track.GraceUntil = math.max(track.GraceUntil, now + seconds)
⇥track.SpawnAnchor = nil -- (audit 2026-11-13, decision 8, server_match#19) a server move: this grace is not judged
end
]==], [==[⇥local track = self:_track(id, now)
⇥track.GraceUntil = math.max(track.GraceUntil, now + seconds)
end
]==] },
	{ [==[⇥track.HostileSince = nil
⇥-- (audit 2026-11-13, decision 8, server_match#19 #22) a spawn's point: its grace is judged from it, and it is the first
⇥-- flight pull-back target; a server move or a hand-back has none
⇥track.SpawnAnchor = if untilGrounded == true then position else nil
⇥track.SpawnAnchorTime = now
⇥track.LastGroundedPosition = track.SpawnAnchor
⇥track.FlightStrikes = 0
⇥if grace ~= nil and grace > 0 then
]==], [==[⇥track.HostileSince = nil
⇥if grace ~= nil and grace > 0 then
]==] },
	{ [==[⇥⇥⇥HoldPosition = Vector3.zero,
⇥⇥⇥SpawnAnchor = nil, -- (audit 2026-11-13, decision 8)
⇥⇥⇥SpawnAnchorTime = now,
⇥⇥⇥FlightStrikes = 0,
⇥⇥⇥LastGroundedPosition = nil,
⇥⇥}
]==], [==[⇥⇥⇥HoldPosition = Vector3.zero,
⇥⇥}
]==] },
	{ [==[⇥return setmetatable({
⇥⇥_report = report,
⇥⇥_tracks = {},
⇥⇥_fence = nil,
⇥⇥_fenceReports = {},
⇥⇥_gracePullBack = V.GracePullBack, -- (audit 2026-11-13, decision 8)
⇥⇥_flightPullBack = V.FlightPullBack,
⇥} :: ValidatorData, MovementValidator)
]==], [==[⇥return setmetatable({ _report = report, _tracks = {}, _fence = nil, _fenceReports = {} } :: ValidatorData, MovementValidator)
]==] },
	{ [==[⇥_fenceReports: { [CombatantId]: number }, -- last Movement.BaseField report per combatant
⇥-- (audit 2026-11-13, decision 8) this validator's copy of the ValidationConfig.Movement switches (a spec turns one off)
⇥_gracePullBack: boolean, -- server_match#19 GracePullBack
⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack
}
]==], [==[⇥_fenceReports: { [CombatantId]: number }, -- last Movement.BaseField report per combatant
}
]==] },
	{ [==[⇥HoldPosition: Vector3,
⇥-- (audit 2026-11-13, decision 8)
⇥SpawnAnchor: Vector3?, -- server_match#19: a spawn's point, its grace is judged from it (nil: none)
⇥SpawnAnchorTime: number, -- ... the time it holds from
⇥FlightStrikes: number, -- server_match#22: flight reports since the server last saw the character grounded
⇥LastGroundedPosition: Vector3?, -- ... the root at the latest grounded sample that passed the checks (or the spawn point)
}
]==], [==[⇥HoldPosition: Vector3,
}
]==] },
	{ [==[⇥  M3  KidHeadroomNear: room for the kid body above a squid that asks to become a kid.
⇥  (audit 2026-11-13, decision 8; switches ValidationConfig.Movement.GracePullBack / FlightPullBack, ON in WIP)
⇥  #19 a spawn's grace is judged from the spawn point: a move past the budget for the whole time since the spawn is a
⇥      teleport, pulled back there (a scripted state or an exemption moves the point along; a jump-pad arc that fits too).
⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.
]==], [==[⇥  M3  KidHeadroomNear: room for the kid body above a squid that asks to become a kid.
]==] },
	{ [==[export type Form = RigContract.Form -- probe form of a sample (Chat 06B: squid probes pass grates); one owner (audit 2026-11-12, shared#46)]==], [==[export type Form = "Kid" | "Squid" -- probe form of a sample (Chat 06B: squid probes pass grates)]==] },
	{ [==[local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract) -- (audit 2026-11-12, shared#46) the Form type's owner
]==], [==[local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
]==], [==[local V = MOVEMENT.Validation
local SQUID_V = PlayerConfig.Squid.Validation
]==] },
	{ [==[⇥            ValidationConfig.Squid.StateTimeout, or KidGround / SquidDry while the server keeps seeing
]==], [==[⇥            Squid.Validation.StateTimeout, or KidGround / SquidDry while the server keeps seeing
]==] },
	{ [==[⇥local track = self:_track(id, now)
⇥-- (audit 2026-11-12, server_match#21) a non-finite position would slip past every check below (NaN compares false):
⇥-- a teleport, pulled back to the last recorded position, never recorded
⇥if not finite(position) then
⇥⇥self._report(id, "Movement.Teleport", "High", "non-finite position")
⇥⇥local recorded = track.Points[#track.Points]
⇥⇥if recorded ~= nil then
⇥⇥⇥track.Correction = recorded.Position
⇥⇥⇥track.CorrectionUntil = now + SECURITY.CorrectionHold
⇥⇥⇥distrust(track, now)
⇥⇥⇥return nil, recorded.Position
⇥⇥end
⇥⇥return nil, nil
⇥end
⇥self:_noteState(track, id, state, now)
]==], [==[⇥local track = self:_track(id, now)
⇥self:_noteState(track, id, state, now)
]==] },
	{ [==[-- (audit 2026-11-12, server_match#21) every component a real number (no NaN, no infinity)
local function finite(v: Vector3): boolean
⇥return v.X == v.X
⇥⇥and v.Y == v.Y
⇥⇥and v.Z == v.Z
⇥⇥and math.abs(v.X) < math.huge
⇥⇥and math.abs(v.Y) < math.huge
⇥⇥and math.abs(v.Z) < math.huge
end

local function distrust(track: Track, now: number, kind: ("Lag" | "CatchUp")?)]==], [==[local function distrust(track: Track, now: number, kind: ("Lag" | "CatchUp")?)]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService", 3271643116, 582165002, {
	{ [==[local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local V = PlayerConfig.Movement.Validation
]==] },
	{ [==[⇥server cannot support for ValidationConfig.Squid.StateTimeout is demoted (SetState) to the plausible one.
]==], [==[⇥server cannot support for Squid.Validation.StateTimeout is demoted (SetState) to the plausible one.
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 8 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
