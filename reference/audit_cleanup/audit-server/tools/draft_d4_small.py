"""D4 (DECISIONS_OVERNIGHT.md, 2026-11-13, audit-server): the small decisions, checked by tools/check_draft.py.

  row 7 / server_match#10  the rotation's custom-lobby refusal applies only to in-server launches; with reserved-server
                           launches a player still deployed in this server's round may not Create / Join / Start a room
                           ("InRound", like a queue search)
  row 3 / server_meta#14   AvatarConfig.HideFriendIds = true: a bot wearing a friend's look keeps the look but its
                           AvatarUserId record attribute stays unset (clients show the placeholder headshot); GetLook
                           keeps the id server-side; the two integration specs read it from there
  row 8 / server_meta#19   shutdown saves use DataConfig.ShutdownRetry (2 tries, 1 s apart, 2 s budget wait)
  row 8 / server_meta#22   a MigrationBackup older than DataConfig.MigrationBackupKeepDays (30) is dropped on save
                           (ProfileManager.expireBackup)
  + Audit/Server/DataSafety.spec
"""

NAME = "D4"
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."

JOBS = [
    (S + "MatchmakingService", "after", [
        ("local LOBBY_ACTIONS_DURING_ROTATION: { [string]: boolean } = { Leave = true, Close = true }\n",
         "local LOBBY_ACTIONS_DURING_ROTATION: { [string]: boolean } = { Leave = true, Close = true }\n"
         "-- (audit 2026-11-13, decision 7 / server_match#10) with reserved-server launches the rotation does not stop custom lobbies,\n"
         "-- but a player still deployed in this server's round may not create, join or start one (a launch would pull them out).\n"
         "local LOBBY_ACTIONS_IN_ROUND: { [string]: boolean } = { Create = true, Join = true, Start = true }\n"),
        ("⇥⇥if rotationRuns() and not (type(action) == \"string\" and LOBBY_ACTIONS_DURING_ROTATION[action]) then\n"
         "⇥⇥⇥-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent\n"
         "⇥⇥⇥report(player, \"Lobby.Rejected\", \"Info\", tostring(action) .. \": RotationRunning\")\n",
         "⇥⇥-- (audit 2026-11-13, decision 7 / server_match#10) the rotation refuses rooms only for in-server launches (the match\n"
         "⇥⇥-- would run in this server); a reserved-server launch starts it elsewhere, so only a deployed player is refused.\n"
         "⇥⇥local refusal: string? = nil\n"
         "⇥⇥if rotationRuns() and not (type(action) == \"string\" and LOBBY_ACTIONS_DURING_ROTATION[action]) then\n"
         "⇥⇥⇥if getLauncher().Kind == \"InServer\" then\n"
         "⇥⇥⇥⇥refusal = \"RotationRunning\"\n"
         "⇥⇥⇥elseif type(action) == \"string\" and LOBBY_ACTIONS_IN_ROUND[action] and player:GetAttribute(Keys.PlayerAttributes.Deployed) == true then\n"
         "⇥⇥⇥⇥refusal = \"InRound\"\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥⇥if refusal ~= nil then\n"
         "⇥⇥⇥-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent\n"
         "⇥⇥⇥report(player, \"Lobby.Rejected\", \"Info\", tostring(action) .. \": \" .. refusal)\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.AvatarConfig", "after", [
        ("⇥-- (2026-11-08, user request; reference/avatar_r6) Which body combatants wear.",
         "⇥-- (audit 2026-11-13, decision 3 / server_meta#14) a bot dressed in a present player's friend's look keeps the LOOK (the\n"
         "⇥-- 10-03 pick) but its AvatarUserId record attribute stays unset, so no client learns the friend's UserId (headshots\n"
         "⇥-- show the placeholder). false = the old behaviour (the friend's id replicated).\n"
         "⇥HideFriendIds = true,\n\n"
         "⇥-- (2026-11-08, user request; reference/avatar_r6) Which body combatants wear."),
    ]),
    (S + "AvatarService", "after", [
        ("-- (Chat 36) The bot's AvatarUserId record attribute: whose avatar it wears (nil: a made-up look).\n"
         "local function setAvatarUserId(id: number, userId: number?)\n"
         "⇥local combatant = CharacterService:GetCombatant(id)\n"
         "⇥if combatant ~= nil and combatant.Kind == \"Bot\" then\n"
         "⇥⇥combatant.Record:SetAttribute(Keys.CombatantAttributes.AvatarUserId, userId)\n",
         "-- (Chat 36) The bot's AvatarUserId record attribute: whose avatar it wears (nil: a made-up look). (audit 2026-11-13,\n"
         "-- decision 3 / server_meta#14) a friend's look (source \"Friend\") leaves it unset while AvatarConfig.HideFriendIds is on.\n"
         "local function setAvatarUserId(id: number, userId: number?, source: string?)\n"
         "⇥local combatant = CharacterService:GetCombatant(id)\n"
         "⇥if combatant ~= nil and combatant.Kind == \"Bot\" then\n"
         "⇥⇥local shown = if source == \"Friend\" and AvatarConfig.HideFriendIds == true then nil else userId\n"
         "⇥⇥combatant.Record:SetAttribute(Keys.CombatantAttributes.AvatarUserId, shown)\n"),
        ("setAvatarUserId(job.Id, if job.Pick then job.Pick.UserId else nil)",
         "setAvatarUserId(job.Id, if job.Pick then job.Pick.UserId else nil, if job.Pick then job.Pick.Source else nil)"),
        ("setAvatarUserId(id, pick.UserId)", "setAvatarUserId(id, pick.UserId, pick.Source)"),
    ]),
    (T + "Avatars.Integration.AvatarService.spec", "tests", [
        ("⇥⇥⇥⇥local avatarUserId = bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)\n",
         "⇥⇥⇥⇥local avatarUserId = bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)\n"
         "⇥⇥⇥⇥-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)\n"
         "⇥⇥⇥⇥if source == \"Friend\" and AvatarConfig.HideFriendIds == true then\n"
         "⇥⇥⇥⇥⇥t.expect(avatarUserId).toBeNil()\n"
         "⇥⇥⇥⇥⇥avatarUserId = (AvatarService:GetLook(bot.Id) :: any).UserId\n"
         "⇥⇥⇥⇥end\n"),
    ]),
    (T + "Identity.Integration.IdentityLive.spec", "tests", [
        ("local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n",
         "local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n"
         "local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) -- (audit 2026-11-13, decision 3)\n"),
        ("⇥⇥⇥⇥⇥t.expect(look.Source).toBe(source)\n",
         "⇥⇥⇥⇥⇥t.expect(look.Source).toBe(source)\n"
         "⇥⇥⇥⇥⇥-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)\n"
         "⇥⇥⇥⇥⇥if source == \"Friend\" and AvatarConfig.HideFriendIds == true then\n"
         "⇥⇥⇥⇥⇥⇥t.expect(avatarUserId).toBeNil()\n"
         "⇥⇥⇥⇥⇥⇥avatarUserId = look.UserId\n"
         "⇥⇥⇥⇥⇥end\n"),
    ]),
    (S + "DataService.DataConfig", "after", [
        ("⇥CriticalBudgetWait: number,\n",
         "⇥CriticalBudgetWait: number,\n"
         "⇥ShutdownRetry: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }?, -- (audit 2026-11-13, decision 8)\n"
         "⇥MigrationBackupKeepDays: number?, -- (audit 2026-11-13, decision 8) see the config below\n"),
        ("⇥BackupKeep = 3,\n",
         "⇥BackupKeep = 3,\n"
         "⇥-- (audit 2026-11-13, decision 8 / server_meta#22) a profile's MigrationBackup (the pre-migration copy in its record) is\n"
         "⇥-- dropped by the first save this many days after it was taken; 0 keeps it forever.\n"
         "⇥MigrationBackupKeepDays = 30,\n"),
        ("⇥CriticalBudgetWait = 10,\n",
         "⇥CriticalBudgetWait = 10,\n"
         "⇥-- (audit 2026-11-13, decision 8 / server_meta#19) saves on shutdown race BindToClose's 30 s, so they use this shorter\n"
         "⇥-- policy (2 tries, 1 s apart, at most 2 s waiting for budget) instead of the one above. nil = the normal policy.\n"
         "⇥ShutdownRetry = { Attempts = 2, BaseDelay = 1, MaxDelay = 1, BudgetWait = 2 },\n"),
    ]),
    (S + "DataService.ProfileManager", "after", [
        ("function ProfileManager._haveBudget(self: ProfileManager, store: Store, kind: RequestKind, critical: boolean): boolean\n",
         "function ProfileManager._haveBudget(self: ProfileManager, store: Store, kind: RequestKind, critical: boolean, maxWait: number?): boolean\n"),
        ("⇥while store:GetRequestBudget(kind) < 1 and waited < config.CriticalBudgetWait do\n",
         "⇥while store:GetRequestBudget(kind) < 1 and waited < (maxWait or config.CriticalBudgetWait) do -- (audit 2026-11-13, decision 8)\n"),
        ("⇥request: () -> any\n): (boolean, any)\n⇥local config = self._config\n⇥local lastError = \"no attempts\"\n⇥for attempt = 1, config.RetryAttempts do\n"
         "⇥⇥if not self:_haveBudget(store, kind, critical) then\n",
         "⇥request: () -> any,\n"
         "⇥policy: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }? -- (audit 2026-11-13, decision 8) e.g. shutdown saves\n"
         "): (boolean, any)\n⇥local config = self._config\n"
         "⇥local attempts = if policy ~= nil then policy.Attempts else config.RetryAttempts\n"
         "⇥local baseDelay = if policy ~= nil then policy.BaseDelay else config.RetryBaseDelay\n"
         "⇥local maxDelay = if policy ~= nil then policy.MaxDelay else config.RetryMaxDelay\n"
         "⇥local lastError = \"no attempts\"\n⇥for attempt = 1, attempts do\n"
         "⇥⇥if not self:_haveBudget(store, kind, critical, if policy ~= nil then policy.BudgetWait else nil) then\n"),
        ("⇥⇥if attempt < config.RetryAttempts then\n⇥⇥⇥local delay = math.min(config.RetryBaseDelay * 2 ^ (attempt - 1), config.RetryMaxDelay)\n",
         "⇥⇥if attempt < attempts then\n⇥⇥⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)\n"),
        ("⇥⇥⇥⇥attempt,\n⇥⇥⇥⇥config.RetryAttempts,\n", "⇥⇥⇥⇥attempt,\n⇥⇥⇥⇥attempts,\n"),
        ("⇥self._log:Warn(\"%s failed after %d attempts: %s\", label, config.RetryAttempts, lastError)\n",
         "⇥self._log:Warn(\"%s failed after %d attempts: %s\", label, attempts, lastError)\n"),
        ("--[[\n⇥Writes the profile (and refreshes or releases the lock). Yields.",
         "-- (audit 2026-11-13, decision 8 / server_meta#22) Drops a record's pre-migration MigrationBackup once it is older than\n"
         "-- `keepDays` days (0 / nil keeps it); one saved without a time gets `now`.\n"
         "function ProfileManager.expireBackup(record: any, now: number, keepDays: number?)\n"
         "⇥local backup = record.MigrationBackup\n"
         "⇥if type(backup) ~= \"table\" then\n⇥⇥return\n⇥end\n"
         "⇥if type(backup.At) ~= \"number\" then\n⇥⇥backup.At = now\n"
         "⇥elseif (keepDays or 0) > 0 and now - backup.At > (keepDays :: number) * 86400 then\n⇥⇥record.MigrationBackup = nil\n⇥end\nend\n\n"
         "--[[\n⇥Writes the profile (and refreshes or releases the lock). Yields."),
        ("⇥⇥⇥⇥⇥if profile.PendingBackup ~= nil then\n⇥⇥⇥⇥⇥⇥record.MigrationBackup = profile.PendingBackup\n⇥⇥⇥⇥⇥end\n",
         "⇥⇥⇥⇥⇥if profile.PendingBackup ~= nil then\n⇥⇥⇥⇥⇥⇥record.MigrationBackup = profile.PendingBackup\n"
         "⇥⇥⇥⇥⇥else\n⇥⇥⇥⇥⇥⇥ProfileManager.expireBackup(record, now, self._config.MigrationBackupKeepDays) -- (audit 2026-11-13, decision 8)\n⇥⇥⇥⇥⇥end\n"),
        ("⇥⇥end, userIdsFor(profile.UserId))\n⇥end)\n⇥profile.Saving = false\n",
         "⇥⇥end, userIdsFor(profile.UserId))\n⇥end, if reason == \"Shutdown\" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)\n⇥profile.Saving = false\n"),
    ]),
]

DATA_SAFETY_SPEC = """--!strict
-- Audit/Server (2026-11-13) overnight decisions 3 and 8 (DECISIONS_OVERNIGHT.md): shutdown saves use a short retry policy
-- (server_meta#19); an old pre-migration backup is dropped on save (server_meta#22); bots keep a friend's look without
-- replicating the friend's UserId (server_meta#14, AvatarConfig.HideFriendIds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) :: any
local DataConfig = require(Services.DataService.DataConfig) :: any
local ProfileManager = require(Services.DataService.ProfileManager) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function quiet() end
local QUIET_LOG = { Debug = quiet, Info = quiet, Warn = quiet, Error = quiet }

-- A ProfileManager-shaped object for _call: a fake store with budget, waits recorded, no real yields.
local function caller(waits: { number }): any
⇥return setmetatable({
⇥⇥_config = DataConfig,
⇥⇥_log = QUIET_LOG,
⇥⇥_profiles = {},
⇥⇥_wait = function(seconds: number)
⇥⇥⇥table.insert(waits, seconds)
⇥⇥end,
⇥}, { __index = ProfileManager })
end

local STORE = {
⇥GetRequestBudget = function(_self: any, _kind: string): number
⇥⇥return 100
⇥end,
}

return function(t: TestKit.Context)
⇥t.describe("overnight decisions 3 and 8 (data safety)", function()
⇥⇥t.it("a shutdown policy limits the tries and the waits; without one the normal policy runs", function()
⇥⇥⇥local policy = DataConfig.ShutdownRetry
⇥⇥⇥t.expect(policy.Attempts).toBe(2)
⇥⇥⇥t.expect(policy.BudgetWait <= 2).toBe(true)
⇥⇥⇥local tries = 0
⇥⇥⇥local function failing(): any
⇥⇥⇥⇥tries += 1
⇥⇥⇥⇥error("502: busy")
⇥⇥⇥end
⇥⇥⇥local waits: { number } = {}
⇥⇥⇥local ok = caller(waits):_call(STORE, "Update", "spec", true, failing, policy)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(tries).toBe(2)
⇥⇥⇥t.expect(#waits).toBe(1)
⇥⇥⇥t.expect(waits[1] <= policy.MaxDelay).toBe(true)
⇥⇥⇥tries = 0
⇥⇥⇥local normal = caller({}):_call(STORE, "Update", "spec", true, failing)
⇥⇥⇥t.expect(normal).toBe(false)
⇥⇥⇥t.expect(tries).toBe(DataConfig.RetryAttempts)
⇥⇥end)

⇥⇥t.it("an old MigrationBackup goes, a recent one stays, one without a time is stamped, 0 keeps it", function()
⇥⇥⇥local now = 1_800_000_000
⇥⇥⇥local day = 86400
⇥⇥⇥local old = { MigrationBackup = { At = now - 31 * day } }
⇥⇥⇥ProfileManager.expireBackup(old, now, 30)
⇥⇥⇥t.expect(old.MigrationBackup).toBeNil()
⇥⇥⇥local recent = { MigrationBackup = { At = now - 29 * day } }
⇥⇥⇥ProfileManager.expireBackup(recent, now, 30)
⇥⇥⇥t.expect(recent.MigrationBackup).never.toBeNil()
⇥⇥⇥local undated = { MigrationBackup = { FromVersion = 3 } } :: any
⇥⇥⇥ProfileManager.expireBackup(undated, now, 30)
⇥⇥⇥t.expect(undated.MigrationBackup.At).toBe(now)
⇥⇥⇥local kept = { MigrationBackup = { At = now - 400 * day } }
⇥⇥⇥ProfileManager.expireBackup(kept, now, 0)
⇥⇥⇥t.expect(kept.MigrationBackup).never.toBeNil()
⇥⇥⇥t.expect(DataConfig.MigrationBackupKeepDays).toBe(30)
⇥⇥end)

⇥⇥t.it("friend looks hide the friend's UserId (switch on)", function()
⇥⇥⇥t.expect(AvatarConfig.HideFriendIds).toBe(true)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "DataSafety.spec", DATA_SAFETY_SPEC),
]
