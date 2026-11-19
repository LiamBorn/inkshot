#!/usr/bin/env python3
"""Draft D2 (overnight decision 5, server_meta#13): admin ROLES with a capability per command (AdminConfig).

Both developers are Owner = unrestricted: same commands, same (cached) catalog, no added confirm, no daily total, no new
hooks. A role that isn't Owner (none exists today):
  * runs only the commands whose capability it has (AdminConfig.Capabilities[name], else the command's Group); the
    Dispatcher refuses the rest at step 2, next to the admin-list check, before anything is parsed;
  * confirms its Economy commands (Dispatcher step 3: `def.Confirm or roles:NeedsConfirm(caller, def)`), and its catalog
    (a filtered copy, Confirm = true on those) makes the panel / dashboard send the flag;
  * has daily totals on its Economy commands (AdminConfig.EconomyDaily: Coins, Xp, Crates, Items, Levels, Quests), kept
    in THIS server's memory per admin UserId, reset at UTC midnight (no profile field). The cost is taken right before
    Run (after the hooks and guards; nothing yields in between, so concurrent requests can't both slip under) and given
    back when the command fails.
AdminService.new with opts.Admins and no opts.Roles (every existing spec harness) makes every admin an Owner.
New: AdminService.Roles (pure) + Audit/Server/AdminRoles.spec.
Check: python3 tools/check_draft.py tools/draft_d2_admin_roles.py
"""

NAME = "D2"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, decision 5)"

ADMIN_CONFIG = [
    ("⇥* Admins: the ONLY way to be an admin. One role, every command. The two UserIds were given by the\n"
     "⇥  user on 2026-10-08. An empty list means nobody (every command refused, Studio included).\n"
     "⇥  A change takes effect on servers started after the update.\n",
     "⇥* Admins: the ONLY way to be an admin. The two UserIds were given by the user on 2026-10-08. An\n"
     "⇥  empty list means nobody (every command refused, Studio included). A change takes effect on\n"
     "⇥  servers started after the update.\n"
     "⇥* " + NOTE[:-1] + "; server_meta#13) Roles: what each admin may run (AdminService.Roles).\n"
     "⇥  To add a helper, put the UserId in Admins AND in Members with its role.\n"
     "⇥    Members       UserId -> role. Both developers are Owner: every command, exactly as before.\n"
     "⇥    DefaultRole   the role of an admin missing from Members (Helper, the least)\n"
     "⇥    Roles         Owner = { All = true }; any other role lists its capabilities (Can)\n"
     "⇥    Capabilities  command -> the capability it needs; a command not listed needs the one named after\n"
     "⇥                  its Group (Movement, Players, Match, Data, Moderation, Tools), so a new Data or\n"
     "⇥                  Moderation command is Owner-only until it is listed here\n"
     "⇥    EconomyDaily  what a role that isn't Owner may hand out per day with its Economy commands (they\n"
     "⇥                  also ask it to confirm); counted per admin in each server's memory, from UTC midnight\n"),
    ("export type Config = {\n⇥Admins: { number },\n⇥Limits: Limits,\n}\n",
     "export type Role = { All: boolean?, Can: { string }? } -- " + NOTE + "\n\n"
     "export type Config = {\n"
     "⇥Admins: { number },\n"
     "⇥Members: { [number]: string }, -- " + NOTE + " roles\n"
     "⇥DefaultRole: string,\n"
     "⇥Roles: { [string]: Role },\n"
     "⇥Capabilities: { [string]: string },\n"
     "⇥EconomyDaily: { [string]: number },\n"
     "⇥Limits: Limits,\n"
     "}\n"),
    ("⇥⇥68666864,\n⇥},\n⇥Limits = {\n",
     "⇥⇥68666864,\n⇥},\n"
     "⇥-- " + NOTE + " both developers are Owner: unrestricted, so nothing changes for them\n"
     "⇥Members = {\n"
     "⇥⇥[2353469988] = \"Owner\",\n"
     "⇥⇥[68666864] = \"Owner\",\n"
     "⇥},\n"
     "⇥DefaultRole = \"Helper\",\n"
     "⇥Roles = {\n"
     "⇥⇥Owner = { All = true },\n"
     "⇥⇥Moderator = { Can = { \"Movement\", \"Players\", \"Match\", \"Tools\", \"ViewData\", \"Kick\", \"Ban\", \"Economy\" } },\n"
     "⇥⇥Helper = { Can = { \"Tools\", \"ViewData\" } },\n"
     "⇥},\n"
     "⇥Capabilities = {\n"
     "⇥⇥-- Economy: a role that isn't Owner confirms these and has daily totals on them (EconomyDaily)\n"
     "⇥⇥give = \"Economy\",\n"
     "⇥⇥setlevel = \"Economy\",\n"
     "⇥⇥crate = \"Economy\",\n"
     "⇥⇥item = \"Economy\",\n"
     "⇥⇥title = \"Economy\",\n"
     "⇥⇥quest = \"Economy\",\n"
     "⇥⇥questweek = \"Economy\",\n"
     "⇥⇥missions = \"Economy\",\n"
     "⇥⇥opencrate = \"Economy\",\n"
     "⇥⇥craterig = \"Economy\",\n"
     "⇥⇥stats = \"ViewData\",\n"
     "⇥⇥quests = \"ViewData\",\n"
     "⇥⇥resetdata = \"ResetData\",\n"
     "⇥⇥kick = \"Kick\",\n"
     "⇥⇥ban = \"Ban\",\n"
     "⇥⇥unban = \"Ban\",\n"
     "⇥⇥shutdown = \"Shutdown\",\n"
     "⇥},\n"
     "⇥-- the most per admin per UTC day (this server's memory), for a role that isn't Owner\n"
     "⇥EconomyDaily = {\n"
     "⇥⇥Coins = 100000,\n"
     "⇥⇥Xp = 100000, -- give's XP and missions' season-track XP\n"
     "⇥⇥Crates = 50,\n"
     "⇥⇥Items = 50,\n"
     "⇥⇥Levels = 20, -- players whose level is set\n"
     "⇥⇥Quests = 20, -- quest / questweek / missions changes\n"
     "⇥},\n"
     "⇥Limits = {\n"),
]

DISPATCHER = [
    ("⇥ 2. The caller must be on the admin list (a synchronous lookup; nothing else counts, not Studio).\n"
     "⇥ 3. Confirm commands: the last wire arg must be `true` (CONTRACT: Args[#active + 1]); it is taken off.\n",
     "⇥ 2. The caller must be on the admin list (a synchronous lookup; nothing else counts, not Studio).\n"
     "⇥    " + NOTE + " Their role must have the command's capability (deps.Roles = AdminService.Roles;\n"
     "⇥    an Owner has every one).\n"
     "⇥ 3. Confirm commands: the last wire arg must be `true` (CONTRACT: Args[#active + 1]); it is taken off.\n"
     "⇥    " + NOTE + " A role that isn't Owner confirms its Economy commands too.\n"),
    ("⇥ 8. Run(ctx, ...values) inside pcall. An error answers \"Something went wrong\" and warns [Admin].\n",
     "⇥ 8. " + NOTE + " A role that isn't Owner: its Economy command's cost comes off today's totals\n"
     "⇥    (Roles:Take; over the limit refuses) right before Run, nothing yielding in between, and goes back if it fails.\n"
     "⇥    Run(ctx, ...values) inside pcall. An error answers \"Something went wrong\" and warns [Admin].\n"),
    ("⇥`deps` (built by AdminService.new): Registry, Admins, Hooks, Limits, Logger, Warn, Audit,\n"
     "⇥GetEffects(), GetArgTypes(), GetArgWalk(), GetServices(), GetActions(), GetCatalog(), BuildEnv(caller).\n",
     "⇥`deps` (built by AdminService.new): Registry, Admins, Roles, Hooks, Limits, Logger, Warn, Audit,\n"
     "⇥GetEffects(), GetArgTypes(), GetArgWalk(), GetServices(), GetActions(), GetCatalog(caller?), BuildEnv(caller).\n"),
    ("⇥if not deps.Admins:IsPlayer(caller) then\n⇥⇥return refuse(Dispatcher.NotAdmin), def, false\n⇥end\n",
     "⇥if not deps.Admins:IsPlayer(caller) then\n⇥⇥return refuse(Dispatcher.NotAdmin), def, false\n⇥end\n"
     "⇥-- " + NOTE + " the caller's role must have the command's capability (an Owner has every one)\n"
     "⇥local roles = deps.Roles\n"
     "⇥if roles ~= nil and not roles:Can(caller, def) then\n"
     "⇥⇥return refuse(string.format(\"Your role (%s) can't run %s\", roles:RoleOf(caller), def.Name)), def, false\n"
     "⇥end\n"),
    ("⇥-- 3. the confirm flag\n⇥if def.Confirm then\n",
     "⇥-- 3. the confirm flag; " + NOTE + " also an Economy command for a role that isn't Owner\n"
     "⇥if def.Confirm or (roles ~= nil and roles:NeedsConfirm(caller, def)) then\n"),
    ("⇥⇥Catalog = deps.GetCatalog,\n",
     "⇥⇥Catalog = function(): any\n"
     "⇥⇥⇥return deps.GetCatalog(caller) -- " + NOTE + " the caller's role's catalog (an Owner's: the one)\n"
     "⇥⇥end,\n"),
    ("⇥-- 8. run\n⇥local ran, value = pcall(def.Run, ctx, table.unpack(parsed, 1, #active))\n",
     "⇥-- " + NOTE + " a role that isn't Owner: its Economy command's cost comes off today's totals here,\n"
     "⇥-- after every check and right before Run (nothing yields in between, so two requests can't both slip under the limit)\n"
     "⇥local taken: any = nil\n"
     "⇥if roles ~= nil and not ctx.DryRun then\n"
     "⇥⇥local over: string? = nil\n"
     "⇥⇥over, taken = roles:Take(caller, def, parsed)\n"
     "⇥⇥if over ~= nil then\n"
     "⇥⇥⇥return refuse(over), def, false\n"
     "⇥⇥end\n"
     "⇥end\n"
     "\n"
     "⇥-- 8. run\n⇥local ran, value = pcall(def.Run, ctx, table.unpack(parsed, 1, #active))\n"),
    ("⇥⇥result = refuse(Dispatcher.Broken)\n⇥end\n\n⇥-- 9. after-run hooks (audit)\n",
     "⇥⇥result = refuse(Dispatcher.Broken)\n⇥end\n"
     "⇥if taken ~= nil and not result.Ok then\n"
     "⇥⇥roles:Refund(taken) -- " + NOTE + " a command that failed spends nothing of the daily total\n"
     "⇥end\n"
     "\n⇥-- 9. after-run hooks (audit)\n"),
]

ADMIN_SERVICE = [
    ("⇥Admins get the Player attribute IsAdmin = true on join (never set for anyone else), and their\n"
     "⇥catalog is pushed right after.\n",
     "⇥Admins get the Player attribute IsAdmin = true on join (never set for anyone else), and their\n"
     "⇥catalog is pushed right after.\n"
     "⇥" + NOTE + " Roles (AdminService.Roles; AdminConfig Members, Roles, Capabilities, EconomyDaily): an\n"
     "⇥Owner (both developers) runs every command exactly as before and gets the one cached catalog; any other role gets only\n"
     "⇥its capabilities' commands (a copy of the catalog, Confirm on its Economy ones) and daily totals on its Economy commands\n"
     "⇥(this server's memory). The Dispatcher checks the capability, the confirm and the totals.\n"),
    ("local Registry = require(script.Registry)\n",
     "local Registry = require(script.Registry)\n"
     "local Roles = require(script.Roles) -- " + NOTE + "\n"),
    ("⇥Admins: { number }?, -- default AdminConfig.Admins\n",
     "⇥Admins: { number }?, -- default AdminConfig.Admins\n"
     "⇥Roles: any?, -- " + NOTE + " role config in AdminConfig's shape; default AdminConfig, or none (every\n"
     "⇥-- admin an Owner, as before) when Admins is given (the specs)\n"),
    ("⇥local function getCatalog(): any\n⇥⇥return getRegistry():Catalog()\n⇥end\n",
     "⇥-- " + NOTE + " an Owner (or no caller) gets the one cached catalog; another role a copy with only its\n"
     "⇥-- commands, Confirm on its Economy ones\n"
     "⇥local function getCatalog(caller: any?): any\n"
     "⇥⇥local catalog = getRegistry():Catalog()\n"
     "⇥⇥if caller == nil or runtime.Roles == nil then\n"
     "⇥⇥⇥return catalog\n"
     "⇥⇥end\n"
     "⇥⇥return runtime.Roles:CatalogFor(caller, catalog)\n"
     "⇥end\n"),
    ("⇥local deps = {\n⇥⇥Admins = runtime.Admins,\n",
     "⇥-- " + NOTE + " the roles: AdminConfig's, or opts.Roles; a runtime given its own Admins and no Roles\n"
     "⇥-- (the specs) makes every admin an Owner, exactly as before. The daily totals read the effects' clock (UTC days).\n"
     "⇥local roleConfig: any = if opts.Roles ~= nil then opts.Roles elseif opts.Admins ~= nil then nil else AdminConfig\n"
     "⇥runtime.Roles = Roles.new(roleConfig, function(): number\n"
     "⇥⇥return effects.Now()\n"
     "⇥end)\n"
     "\n"
     "⇥local deps = {\n⇥⇥Admins = runtime.Admins,\n"
     "⇥⇥Roles = runtime.Roles, -- " + NOTE + "\n"),
    ("⇥⇥return fire(player, { Kind = KIND_CATALOG, Data = getCatalog() })\n",
     "⇥⇥return fire(player, { Kind = KIND_CATALOG, Data = getCatalog(player) }) -- " + NOTE + " their role's\n"),
]

JOBS = [
    (S + "AdminService.AdminConfig", "pull", ADMIN_CONFIG),
    (S + "AdminService.Dispatcher", "pull", DISPATCHER),
    (S + "AdminService", "after", ADMIN_SERVICE),
]

ROLES_SOURCE = r"""--!strict
--[[
⇥Roles — what each admin may run (audit 2026-11-13, decision 5; server_meta#13). Pure: plain tables, no services,
⇥nothing yields. Being an admin at all is still only AdminConfig.Admins (AdminService.Admins); a role narrows what an
⇥admin may run.

⇥Roles.new(config, now?) -> RoleSet
⇥⇥config  AdminConfig's role fields (AdminService passes AdminConfig itself):
⇥⇥          Members       { [UserId] = role }; an admin missing from it has DefaultRole
⇥⇥          Roles         { [role] = { All = true } or { Can = { capability, ... } } }
⇥⇥          Capabilities  { [command] = capability }; a command not listed needs the capability named after its Group
⇥⇥          EconomyDaily  { [kind] = the most a day }; a kind without a number allows none
⇥⇥        nil: every admin is an Owner (spec runtimes built with their own Admins and no Roles). A role name that
⇥⇥        isn't in Roles (a typo, no DefaultRole) can run nothing.
⇥⇥now     () -> seconds (AdminService passes effects.Now: os.time); the daily totals reset at UTC midnight
⇥RoleSet:
⇥⇥:RoleOf(player) -> string
⇥⇥:IsOwner(player) -> boolean            a role with All: every command exactly as before (no confirm added, no
⇥⇥                                       daily total, the one cached catalog)
⇥⇥:Can(player, def) -> boolean           the role has the command's capability
⇥⇥:NeedsConfirm(player, def) -> boolean  an Economy command, for a role that isn't Owner
⇥⇥:Take(player, def, args) -> (refusal?, Taken?)   an Economy command, for a role that isn't Owner: today's totals plus
⇥⇥                                       this run's cost (Roles.cost) must stay within EconomyDaily, else the refusal
⇥⇥                                       text; the cost is taken at once (the Dispatcher calls it right before Run)
⇥⇥:Refund(taken)                         gives a Taken back (the command failed); one from an earlier day is dropped
⇥⇥:Spent(player) -> Cost                 today's totals (a copy)
⇥⇥:CatalogFor(player, catalog) -> catalog   an Owner: the same table; another role: a copy with only the commands
⇥⇥                                       it can run, Confirm = true on its Economy ones
⇥Roles.capabilityOf(def, config?) -> string   Capabilities[def.Name], else def.Group
⇥Roles.cost(def, args) -> Cost?   what one run hands out by kind (Coins, Xp, Crates, Items, Levels, Quests); args = the
⇥                                 parsed ACTIVE args (ctx.Args); bots are never counted; nil = nothing counted
⇥Roles.day(seconds) -> number     the UTC day
⇥The daily totals are kept in THIS server's memory, per admin UserId: each server counts its own and a restart clears
⇥them (no profile field). A command that fails gives its cost back; one that partly worked (2 of 3 players) keeps it.
]]

local Admins = require(script.Parent.Admins)
local Guards = require(script.Parent.Guards)

export type Cost = { [string]: number }
export type Taken = { UserId: number, Day: number, Cost: Cost }

export type RoleSet = {
⇥RoleOf: (self: RoleSet, player: any) -> string,
⇥IsOwner: (self: RoleSet, player: any) -> boolean,
⇥Can: (self: RoleSet, player: any, def: any) -> boolean,
⇥NeedsConfirm: (self: RoleSet, player: any, def: any) -> boolean,
⇥Take: (self: RoleSet, player: any, def: any, args: { any }?) -> (string?, Taken?),
⇥Refund: (self: RoleSet, taken: Taken?) -> (),
⇥Spent: (self: RoleSet, player: any) -> Cost,
⇥CatalogFor: (self: RoleSet, player: any, catalog: any) -> any,
}

type Spec = { All: boolean, Can: { [string]: boolean } }
type Ledger = { Day: number, Totals: Cost }

local Roles = {}

Roles.Owner = "Owner" -- every admin's role when there is no role config
Roles.Economy = "Economy" -- the capability a role that isn't Owner confirms and counts (EconomyDaily)
Roles.Kinds = table.freeze({ "Coins", "Xp", "Crates", "Items", "Levels", "Quests" }) -- what Roles.cost counts

local NO_ROLE = "None" -- no DefaultRole: such an admin can run nothing
local SECONDS_PER_DAY = 86400
local LABELS: { [string]: string } = {
⇥Coins = "coins",
⇥Xp = "XP",
⇥Crates = "crates",
⇥Items = "items",
⇥Levels = "level changes",
⇥Quests = "quest changes",
}

-- The players among a parsed Player / Players arg (bots are never paid).
local function playerCount(value: any): number
⇥local count = 0
⇥for _, target in Guards.targetsOf(value) do
⇥⇥if target.Kind == "Player" then
⇥⇥⇥count += 1
⇥⇥end
⇥end
⇥return count
end

local function amountOf(value: any): number
⇥if type(value) == "number" and value == value and value > 0 and value < math.huge then
⇥⇥return math.floor(value)
⇥end
⇥return 0
end

-- How many kinds a Choice arg gives: "all" is every other choice of that arg (crate, item).
local function kindsOf(def: any, index: number, choice: any): number
⇥if choice ~= "all" then
⇥⇥return 1
⇥end
⇥local argDef = if type(def.Args) == "table" then def.Args[index] else nil
⇥local options = if type(argDef) == "table" then argDef.Options else nil
⇥local choices = if type(options) == "table" then options.Choices else nil
⇥return if type(choices) == "table" then math.max(#choices - 1, 1) else 1
end

-- What one run of each economy command hands out (args = its parsed active args, in order). An Economy command missing
-- here (opencrate opens the caller's own crates; craterig is Studio only) counts nothing but still asks to confirm.
local COSTS: { [string]: (def: any, args: { any }) -> Cost? } = {
⇥give = function(_def: any, args: { any }): Cost?
⇥⇥local item = args[2]
⇥⇥local players = playerCount(args[1])
⇥⇥if type(item) ~= "table" then
⇥⇥⇥return nil
⇥⇥elseif item.Kind == "Coins" then
⇥⇥⇥return { Coins = amountOf(args[3]) * players }
⇥⇥elseif item.Kind == "Xp" then
⇥⇥⇥return { Xp = amountOf(args[3]) * players }
⇥⇥end
⇥⇥return { Items = players }
⇥end,
⇥setlevel = function(_def: any, args: { any }): Cost?
⇥⇥return { Levels = playerCount(args[1]) }
⇥end,
⇥crate = function(def: any, args: { any }): Cost?
⇥⇥return { Crates = amountOf(args[3]) * playerCount(args[1]) * kindsOf(def, 2, args[2]) }
⇥end,
⇥item = function(def: any, args: { any }): Cost?
⇥⇥return { Items = amountOf(args[3]) * playerCount(args[1]) * kindsOf(def, 2, args[2]) }
⇥end,
⇥title = function(_def: any, args: { any }): Cost?
⇥⇥if args[1] == "none" then
⇥⇥⇥return nil
⇥⇥end
⇥⇥return { Items = playerCount(args[2]) }
⇥end,
⇥quest = function(_def: any, _args: { any }): Cost?
⇥⇥return { Quests = 1 }
⇥end,
⇥questweek = function(_def: any, _args: { any }): Cost?
⇥⇥return { Quests = 1 }
⇥end,
⇥missions = function(_def: any, args: { any }): Cost?
⇥⇥if args[2] == "xp" then
⇥⇥⇥return { Quests = 1, Xp = amountOf(args[3]) } -- season-track XP counts as XP
⇥⇥end
⇥⇥return { Quests = 1 }
⇥end,
}

function Roles.day(seconds: number): number
⇥return math.floor(seconds / SECONDS_PER_DAY)
end

function Roles.capabilityOf(def: any, config: any): string
⇥if type(def) ~= "table" then
⇥⇥return Roles.Owner
⇥end
⇥local capabilities = if type(config) == "table" then config.Capabilities else nil
⇥local listed = if type(capabilities) == "table" and type(def.Name) == "string" then capabilities[def.Name] else nil
⇥if type(listed) == "string" then
⇥⇥return listed
⇥end
⇥return if type(def.Group) == "string" then def.Group else Roles.Owner
end

function Roles.cost(def: any, args: { any }?): Cost?
⇥local rule = if type(def) == "table" and type(def.Name) == "string" then COSTS[def.Name] else nil
⇥if rule == nil then
⇥⇥return nil
⇥end
⇥local counted = rule(def, args or {})
⇥if counted == nil then
⇥⇥return nil
⇥end
⇥local out: Cost = {}
⇥local some = false
⇥for kind, amount in counted do
⇥⇥if amount > 0 then
⇥⇥⇥out[kind] = amount
⇥⇥⇥some = true
⇥⇥end
⇥end
⇥return if some then out else nil
end

function Roles.new(config: any, now: (() -> number)?): RoleSet
⇥local open = config == nil -- no role config: every admin is an Owner, as before roles existed
⇥local members: { [number]: string } = {}
⇥local specs: { [string]: Spec } = {}
⇥local daily: { [string]: number } = {}
⇥local defaultRole = NO_ROLE
⇥if type(config) == "table" then
⇥⇥if type(config.Members) == "table" then
⇥⇥⇥for userId, role in config.Members do
⇥⇥⇥⇥if type(userId) == "number" and type(role) == "string" then
⇥⇥⇥⇥⇥members[userId] = role
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥if type(config.Roles) == "table" then
⇥⇥⇥for name, spec in config.Roles do
⇥⇥⇥⇥if type(name) == "string" and type(spec) == "table" then
⇥⇥⇥⇥⇥local can: { [string]: boolean } = {}
⇥⇥⇥⇥⇥if type(spec.Can) == "table" then
⇥⇥⇥⇥⇥⇥for _, capability in spec.Can do
⇥⇥⇥⇥⇥⇥⇥if type(capability) == "string" then
⇥⇥⇥⇥⇥⇥⇥⇥can[capability] = true
⇥⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥specs[name] = { All = spec.All == true, Can = can }
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥if type(config.EconomyDaily) == "table" then
⇥⇥⇥for kind, most in config.EconomyDaily do
⇥⇥⇥⇥if type(kind) == "string" and type(most) == "number" and most >= 0 then
⇥⇥⇥⇥⇥daily[kind] = most
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥if type(config.DefaultRole) == "string" then
⇥⇥⇥defaultRole = config.DefaultRole
⇥⇥end
⇥end
⇥local spent: { [number]: Ledger } = {}

⇥local function clock(): number
⇥⇥if now ~= nil then
⇥⇥⇥local ok, value = pcall(now)
⇥⇥⇥if ok and type(value) == "number" and value == value then
⇥⇥⇥⇥return value
⇥⇥⇥end
⇥⇥end
⇥⇥return os.time()
⇥end

⇥local function roleOf(player: any): string
⇥⇥if open then
⇥⇥⇥return Roles.Owner
⇥⇥end
⇥⇥local userId = Admins.userIdOf(player)
⇥⇥local role = if userId ~= nil then members[userId] else nil
⇥⇥return role or defaultRole
⇥end

⇥local function isOwner(player: any): boolean
⇥⇥if open then
⇥⇥⇥return true
⇥⇥end
⇥⇥local spec = specs[roleOf(player)]
⇥⇥return spec ~= nil and spec.All
⇥end

⇥local function can(player: any, def: any): boolean
⇥⇥if open then
⇥⇥⇥return true
⇥⇥end
⇥⇥local spec = specs[roleOf(player)]
⇥⇥if spec == nil then
⇥⇥⇥return false
⇥⇥end
⇥⇥return spec.All or spec.Can[Roles.capabilityOf(def, config)] == true
⇥end

⇥-- An Economy command for a role that isn't Owner: it asks to confirm and counts toward the daily totals.
⇥local function capped(player: any, def: any): boolean
⇥⇥return not isOwner(player) and Roles.capabilityOf(def, config) == Roles.Economy
⇥end

⇥local function totalsOf(userId: number, day: number): Cost
⇥⇥local ledger = spent[userId]
⇥⇥if ledger ~= nil and ledger.Day == day then
⇥⇥⇥return ledger.Totals
⇥⇥end
⇥⇥local fresh: Cost = {}
⇥⇥spent[userId] = { Day = day, Totals = fresh }
⇥⇥return fresh
⇥end

⇥local set = {} :: RoleSet

⇥function set.RoleOf(_self: RoleSet, player: any): string
⇥⇥return roleOf(player)
⇥end

⇥function set.IsOwner(_self: RoleSet, player: any): boolean
⇥⇥return isOwner(player)
⇥end

⇥function set.Can(_self: RoleSet, player: any, def: any): boolean
⇥⇥return can(player, def)
⇥end

⇥function set.NeedsConfirm(_self: RoleSet, player: any, def: any): boolean
⇥⇥return capped(player, def)
⇥end

⇥function set.Take(_self: RoleSet, player: any, def: any, args: { any }?): (string?, Taken?)
⇥⇥if not capped(player, def) then
⇥⇥⇥return nil, nil
⇥⇥end
⇥⇥local cost = Roles.cost(def, args)
⇥⇥if cost == nil then
⇥⇥⇥return nil, nil
⇥⇥end
⇥⇥local userId = Admins.userIdOf(player)
⇥⇥if userId == nil then
⇥⇥⇥return "Couldn't count that toward your daily limit", nil
⇥⇥end
⇥⇥local day = Roles.day(clock())
⇥⇥local totals = totalsOf(userId, day)
⇥⇥for kind, amount in cost do
⇥⇥⇥local most = daily[kind] or 0
⇥⇥⇥local used = totals[kind] or 0
⇥⇥⇥if used + amount > most then
⇥⇥⇥⇥local left = math.floor(math.max(most - used, 0))
⇥⇥⇥⇥return string.format("Over your role's daily limit: %d %s left today (of %d)", left, LABELS[kind] or kind, math.floor(most)), nil
⇥⇥⇥end
⇥⇥end
⇥⇥for kind, amount in cost do
⇥⇥⇥totals[kind] = (totals[kind] or 0) + amount
⇥⇥end
⇥⇥return nil, { UserId = userId, Day = day, Cost = cost }
⇥end

⇥function set.Refund(_self: RoleSet, taken: Taken?)
⇥⇥if taken == nil then
⇥⇥⇥return
⇥⇥end
⇥⇥local ledger = spent[taken.UserId]
⇥⇥if ledger == nil or ledger.Day ~= taken.Day then
⇥⇥⇥return -- a new UTC day began: its totals start from zero anyway
⇥⇥end
⇥⇥for kind, amount in taken.Cost do
⇥⇥⇥ledger.Totals[kind] = math.max((ledger.Totals[kind] or 0) - amount, 0)
⇥⇥end
⇥end

⇥function set.Spent(_self: RoleSet, player: any): Cost
⇥⇥local userId = Admins.userIdOf(player)
⇥⇥if userId == nil then
⇥⇥⇥return {}
⇥⇥end
⇥⇥return table.clone(totalsOf(userId, Roles.day(clock())))
⇥end

⇥function set.CatalogFor(_self: RoleSet, player: any, catalog: any): any
⇥⇥if isOwner(player) then
⇥⇥⇥return catalog
⇥⇥end
⇥⇥local source: { any } = if type(catalog) == "table" and type(catalog.Commands) == "table" then catalog.Commands else {}
⇥⇥local commands: { any } = {}
⇥⇥for _, entry in source do
⇥⇥⇥if type(entry) == "table" and can(player, entry) then
⇥⇥⇥⇥local copy = table.clone(entry)
⇥⇥⇥⇥if capped(player, entry) then
⇥⇥⇥⇥⇥copy.Confirm = true
⇥⇥⇥⇥end
⇥⇥⇥⇥table.insert(commands, copy)
⇥⇥⇥end
⇥⇥end
⇥⇥return { Version = if type(catalog) == "table" then catalog.Version else nil, Commands = commands }
⇥end

⇥return table.freeze(set)
end

return table.freeze(Roles)
"""

SPEC_SOURCE = r"""--!strict
-- Audit/Server (2026-11-13) decision 5 / server_meta#13: admin roles. Each command needs a capability (AdminConfig
-- Capabilities, else its Group). Both developers are Owner: every command exactly as before (no confirm added, no daily
-- total, the one cached catalog). A role that isn't Owner runs only its capabilities' commands, confirms its Economy
-- commands and has daily totals on them (this server's memory, per admin, from UTC midnight); a failed run spends
-- nothing. A runtime given its own Admins and no Roles (the other specs) makes every admin an Owner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Admin = ServerScriptService.Server.Services.AdminService
local AdminConfig = require(Admin.AdminConfig) :: any
local AdminService = require(Admin) :: any
local Registry = require(Admin.Registry) :: any
local Roles = require(Admin.Roles) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local OWNER, OTHER_OWNER = 2353469988, 68666864
local MOD, HELPER = 3001, 3002
local DAY = 86400
local QUIET = { Debug = function() end, Info = function() end, Warn = function() end, Error = function() end }

-- A small role config: a Moderator with Tools + Economy (2 quest changes a day); any other admin a Helper (Tools).
local ROLES = {
⇥Members = { [OWNER] = "Owner", [MOD] = "Moderator" },
⇥DefaultRole = "Helper",
⇥Roles = {
⇥⇥Owner = { All = true },
⇥⇥Moderator = { Can = { "Tools", "Economy" } },
⇥⇥Helper = { Can = { "Tools" } },
⇥},
⇥Capabilities = { questweek = "Economy" },
⇥EconomyDaily = { Quests = 2 },
}

local function sharedModule(name: string): any
⇥local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
⇥local module = if folder then folder:FindFirstChild(name) else nil
⇥if module == nil then
⇥⇥return nil
⇥end
⇥local ok, value = pcall(require, module)
⇥return if ok then value else nil
end

local function fakePlayer(userId: number, name: string): any
⇥local attributes: { [string]: any } = { Deployed = true }
⇥return {
⇥⇥Name = name,
⇥⇥DisplayName = name,
⇥⇥UserId = userId,
⇥⇥GetAttribute = function(_self: any, key: string): any
⇥⇥⇥return attributes[key]
⇥⇥end,
⇥⇥SetAttribute = function(_self: any, key: string, value: any)
⇥⇥⇥attributes[key] = value
⇥⇥end,
⇥}
end

local function command(name: string, group: string, run: ((ctx: any) -> any)?): any
⇥return {
⇥⇥Name = name,
⇥⇥Group = group,
⇥⇥Description = "test command " .. name,
⇥⇥Args = {},
⇥⇥Run = run or function(ctx: any): any
⇥⇥⇥return ctx.Ok("ran %s", name)
⇥⇥end,
⇥}
end

-- An isolated runtime. admins and roles nil: the live AdminConfig (its Admins and its roles), as the live server builds it.
local function harness(commands: { any }, admins: { number }?, roles: any?): any
⇥local h: any = { Clock = 20000 * DAY + 3600, Sent = {} }
⇥h.Runtime = AdminService.new({
⇥⇥Admins = admins,
⇥⇥Roles = roles,
⇥⇥Commands = commands,
⇥⇥ArgTypes = sharedModule("ArgTypes"),
⇥⇥ArgWalk = sharedModule("ArgWalk"),
⇥⇥Services = {
⇥⇥⇥CharacterService = {
⇥⇥⇥⇥GetCombatantByPlayer = function(): any
⇥⇥⇥⇥⇥return nil
⇥⇥⇥⇥end,
⇥⇥⇥},
⇥⇥⇥MatchService = {
⇥⇥⇥⇥GetMatchSettings = function(_self: any): any
⇥⇥⇥⇥⇥return { Ranked = false }
⇥⇥⇥⇥end,
⇥⇥⇥},
⇥⇥},
⇥⇥Actions = false,
⇥⇥Logger = QUIET,
⇥⇥Warn = function(_message: string) end,
⇥⇥Effects = {
⇥⇥⇥IsStudio = function(): boolean
⇥⇥⇥⇥return false
⇥⇥⇥end,
⇥⇥⇥Now = function(): number
⇥⇥⇥⇥return h.Clock
⇥⇥⇥end,
⇥⇥⇥Fire = function(target: any, payload: any)
⇥⇥⇥⇥table.insert(h.Sent, { Player = target, Payload = payload })
⇥⇥⇥end,
⇥⇥⇥FireAll = function(_payload: any) end,
⇥⇥⇥GetEnv = function(caller: any): { [string]: any }
⇥⇥⇥⇥return { Caller = caller, Players = { caller }, Teams = {}, Bots = {} }
⇥⇥⇥end,
⇥⇥},
⇥})
⇥return h
end

local function lastPayload(h: any): any
⇥local entry = h.Sent[#h.Sent]
⇥return if entry then entry.Payload else nil
end

local function byName(catalog: any): { [string]: any }
⇥local out: { [string]: any } = {}
⇥for _, entry in catalog.Commands do
⇥⇥out[entry.Name] = entry
⇥end
⇥return out
end

return function(t: TestKit.Context)
⇥t.describe("AdminConfig roles", function()
⇥⇥t.it("both developers are Owner, every role named exists, and the admin list is unchanged", function()
⇥⇥⇥t.expect(AdminConfig.Admins).toEqual({ OWNER, OTHER_OWNER })
⇥⇥⇥t.expect(AdminConfig.Members[OWNER]).toBe("Owner")
⇥⇥⇥t.expect(AdminConfig.Members[OTHER_OWNER]).toBe("Owner")
⇥⇥⇥t.expect(AdminConfig.Roles.Owner.All).toBe(true)
⇥⇥⇥t.expect(AdminConfig.Roles[AdminConfig.DefaultRole]).never.toBeNil()
⇥⇥⇥for _, role in AdminConfig.Members do
⇥⇥⇥⇥t.expect(AdminConfig.Roles[role]).never.toBeNil()
⇥⇥⇥end
⇥⇥⇥for _, kind in Roles.Kinds do
⇥⇥⇥⇥t.expect(type(AdminConfig.EconomyDaily[kind])).toBe("number")
⇥⇥⇥end
⇥⇥⇥t.expect(table.isfrozen(AdminConfig.Members)).toBe(true)
⇥⇥end)

⇥⇥t.it("classes the economy and read-only data commands; an unlisted command needs its Group", function()
⇥⇥⇥for _, name in { "give", "setlevel", "crate", "item", "title", "quest", "questweek", "missions", "opencrate", "craterig" } do
⇥⇥⇥⇥t.expect(Roles.capabilityOf({ Name = name, Group = "Data" }, AdminConfig)).toBe("Economy")
⇥⇥⇥end
⇥⇥⇥t.expect(Roles.capabilityOf({ Name = "stats", Group = "Data" }, AdminConfig)).toBe("ViewData")
⇥⇥⇥t.expect(Roles.capabilityOf({ Name = "quests", Group = "Data" }, AdminConfig)).toBe("ViewData")
⇥⇥⇥t.expect(Roles.capabilityOf({ Name = "somethingnew", Group = "Data" }, AdminConfig)).toBe("Data")
⇥⇥⇥t.expect(Roles.capabilityOf({ Name = "heal", Group = "Players" }, AdminConfig)).toBe("Players")
⇥⇥end)
⇥end)

⇥t.describe("an Owner: nothing changes", function()
⇥⇥t.it("every real command: an Owner can run it, with no confirm added and no daily total", function()
⇥⇥⇥local roles = Roles.new(AdminConfig)
⇥⇥⇥local owner = fakePlayer(OWNER, "Boss")
⇥⇥⇥local targets = { { Kind = "Player", Player = owner, UserId = OWNER, Name = "Boss" } }
⇥⇥⇥local count = 0
⇥⇥⇥for _, module in Admin.Commands:GetChildren() do
⇥⇥⇥⇥local def = if module:IsA("ModuleScript") then Registry.loadModule(module) else nil
⇥⇥⇥⇥if type(def) == "table" then
⇥⇥⇥⇥⇥count += 1
⇥⇥⇥⇥⇥t.expect(roles:Can(owner, def)).toBe(true)
⇥⇥⇥⇥⇥t.expect(roles:NeedsConfirm(owner, def)).toBe(false)
⇥⇥⇥⇥⇥local refusal, taken = roles:Take(owner, def, { targets, { Kind = "Coins" }, 1e9 })
⇥⇥⇥⇥⇥t.expect(refusal).toBeNil()
⇥⇥⇥⇥⇥t.expect(taken).toBeNil()
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(count).toBeGreaterThanOrEqual(10)
⇥⇥⇥t.expect(roles:Spent(owner)).toEqual({})
⇥⇥end)

⇥⇥t.it("the live config: the one cached catalog, Economy commands with no confirm flag and no total", function()
⇥⇥⇥local h = harness({ command("questweek", "Data"), command("ping", "Tools") })
⇥⇥⇥local owner = fakePlayer(OWNER, "Boss")
⇥⇥⇥t.expect(h.Runtime:SendCatalog(owner)).toBe(true)
⇥⇥⇥t.expect(lastPayload(h).Data).toBe(h.Runtime:GetCatalog()) -- the same cached table, not a copy
⇥⇥⇥t.expect(byName(h.Runtime:GetCatalog()).questweek.Confirm).toBe(false)
⇥⇥⇥for _ = 1, 30 do
⇥⇥⇥⇥t.expect(h.Runtime:Dispatch(owner, "questweek", {}).Ok).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(h.Runtime:Dispatch(owner, "questweek", { true }).Text).toBe("Too many arguments") -- no confirm slot, as before
⇥⇥⇥t.expect(h.Runtime.Roles:Spent(owner)).toEqual({})
⇥⇥end)
⇥end)

⇥t.describe("a role that isn't Owner", function()
⇥⇥t.it("an admin missing from Members gets DefaultRole: only its commands run, and its catalog lists only those", function()
⇥⇥⇥local h = harness({ command("questweek", "Data"), command("ping", "Tools"), command("poke", "Players") }, { OWNER, MOD, HELPER }, ROLES)
⇥⇥⇥local helper = fakePlayer(HELPER, "Help")
⇥⇥⇥t.expect(h.Runtime.Roles:RoleOf(helper)).toBe("Helper")
⇥⇥⇥t.expect(h.Runtime:Dispatch(helper, "ping", {}).Ok).toBe(true)
⇥⇥⇥local refused = h.Runtime:Dispatch(helper, "poke", {})
⇥⇥⇥t.expect(refused.Ok).toBe(false)
⇥⇥⇥t.expect(refused.Text).toBe("Your role (Helper) can't run poke")
⇥⇥⇥t.expect(h.Runtime:Dispatch(helper, "questweek", { true }).Text).toBe("Your role (Helper) can't run questweek")
⇥⇥⇥t.expect(h.Runtime:GetAudit():List(1)[1].Refused).toBe(true)
⇥⇥⇥t.expect(h.Runtime:SendCatalog(helper)).toBe(true)
⇥⇥⇥local names: { string } = {}
⇥⇥⇥for _, entry in lastPayload(h).Data.Commands do
⇥⇥⇥⇥table.insert(names, entry.Name)
⇥⇥⇥end
⇥⇥⇥t.expect(names).toEqual({ "ping" })
⇥⇥end)

⇥⇥t.it("an Economy command asks to confirm and has a daily total per admin; a failed run spends nothing", function()
⇥⇥⇥local failing = { On = false }
⇥⇥⇥local h = harness({
⇥⇥⇥⇥command("questweek", "Data", function(ctx: any): any
⇥⇥⇥⇥⇥return if failing.On then ctx.Fail("no quests") else ctx.Ok("drawn")
⇥⇥⇥⇥end),
⇥⇥⇥⇥command("ping", "Tools"),
⇥⇥⇥}, { OWNER, MOD, HELPER }, ROLES)
⇥⇥⇥local mod = fakePlayer(MOD, "Mod")
⇥⇥⇥local owner = fakePlayer(OWNER, "Boss")
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "questweek", {}).Text).toBe("Confirm to run questweek")
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "ping", {}).Ok).toBe(true) -- not Economy: no confirm
⇥⇥⇥-- the catalog: a copy with Confirm on the Economy command; the cached one is untouched
⇥⇥⇥t.expect(h.Runtime:SendCatalog(mod)).toBe(true)
⇥⇥⇥local mine = lastPayload(h).Data
⇥⇥⇥t.expect(mine).never.toBe(h.Runtime:GetCatalog())
⇥⇥⇥t.expect(byName(mine).questweek.Confirm).toBe(true)
⇥⇥⇥t.expect(byName(mine).ping.Confirm).toBe(false)
⇥⇥⇥t.expect(byName(h.Runtime:GetCatalog()).questweek.Confirm).toBe(false)
⇥⇥⇥-- the daily total (2 quest changes); a failed run gives its cost back
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
⇥⇥⇥failing.On = true
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(false)
⇥⇥⇥failing.On = false
⇥⇥⇥t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 1 })
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
⇥⇥⇥local over = h.Runtime:Dispatch(mod, "questweek", { true })
⇥⇥⇥t.expect(over.Ok).toBe(false)
⇥⇥⇥t.expect(over.Text).toContain("daily limit")
⇥⇥⇥t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 2 })
⇥⇥⇥-- an Owner is never counted and needs no confirm
⇥⇥⇥t.expect(h.Runtime:Dispatch(owner, "questweek", {}).Ok).toBe(true)
⇥⇥⇥-- the next UTC day starts from zero
⇥⇥⇥h.Clock += DAY
⇥⇥⇥t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
⇥⇥⇥t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 1 })
⇥⇥end)
⇥end)

⇥t.describe("Roles", function()
⇥⇥t.it("counts what each economy command hands out: players only, all = every kind", function()
⇥⇥⇥local a = { Kind = "Player", Player = {}, UserId = 1, Name = "A" }
⇥⇥⇥local b = { Kind = "Player", Player = {}, UserId = 2, Name = "B" }
⇥⇥⇥local bot = { Kind = "Bot", CombatantId = 9, Name = "Bot" }
⇥⇥⇥t.expect(Roles.cost({ Name = "give" }, { { a, b, bot }, { Kind = "Coins" }, 1000 })).toEqual({ Coins = 2000 })
⇥⇥⇥t.expect(Roles.cost({ Name = "give" }, { a, { Kind = "Xp" }, 50 })).toEqual({ Xp = 50 })
⇥⇥⇥t.expect(Roles.cost({ Name = "give" }, { { a, b }, { Kind = "Item", Id = "x" } })).toEqual({ Items = 2 })
⇥⇥⇥t.expect(Roles.cost({ Name = "setlevel" }, { { a, b, bot }, 50 })).toEqual({ Levels = 2 })
⇥⇥⇥t.expect(Roles.cost({ Name = "title" }, { "none", { a } })).toBeNil()
⇥⇥⇥t.expect(Roles.cost({ Name = "title" }, { "Champion", { a, bot } })).toEqual({ Items = 1 })
⇥⇥⇥t.expect(Roles.cost({ Name = "quest" }, { a, 1, "complete" })).toEqual({ Quests = 1 })
⇥⇥⇥t.expect(Roles.cost({ Name = "missions" }, { a, "xp", 500 })).toEqual({ Quests = 1, Xp = 500 })
⇥⇥⇥t.expect(Roles.cost({ Name = "missions" }, { a, "newday" })).toEqual({ Quests = 1 })
⇥⇥⇥t.expect(Roles.cost({ Name = "stats" }, { a })).toBeNil()
⇥⇥⇥t.expect(Roles.cost({ Name = "opencrate" }, { "x", 5 })).toBeNil()
⇥⇥⇥local crate = require(Admin.Commands.crate) :: any
⇥⇥⇥local choices = crate.Args[2].Options.Choices
⇥⇥⇥t.expect(Roles.cost(crate, { { a }, "all", 2 })).toEqual({ Crates = 2 * (#choices - 1) })
⇥⇥⇥t.expect(Roles.cost(crate, { { a, b }, choices[1], 3 })).toEqual({ Crates = 6 })
⇥⇥end)

⇥⇥t.it("no role config makes every admin an Owner; an unknown role or a missing limit allows nothing", function()
⇥⇥⇥local open = Roles.new(nil)
⇥⇥⇥local someone = fakePlayer(4242, "Someone")
⇥⇥⇥local give = { Name = "give", Group = "Data" }
⇥⇥⇥t.expect(open:IsOwner(someone)).toBe(true)
⇥⇥⇥t.expect(open:Can(someone, give)).toBe(true)
⇥⇥⇥t.expect(open:NeedsConfirm(someone, give)).toBe(false)
⇥⇥⇥local closed = Roles.new({ Members = { [5] = "Typo" }, Roles = { Owner = { All = true } } })
⇥⇥⇥t.expect(closed:IsOwner(fakePlayer(5, "T"))).toBe(false)
⇥⇥⇥t.expect(closed:Can(fakePlayer(5, "T"), { Name = "ping", Group = "Tools" })).toBe(false)
⇥⇥⇥t.expect(closed:Can(fakePlayer(6, "U"), { Name = "ping", Group = "Tools" })).toBe(false) -- no DefaultRole
⇥⇥⇥local unlimited = Roles.new({ Members = { [7] = "M" }, Roles = { M = { Can = { "Economy" } } }, Capabilities = { setlevel = "Economy" } })
⇥⇥⇥local refusal = unlimited:Take(fakePlayer(7, "M"), { Name = "setlevel", Group = "Data" }, { { { Kind = "Player", Name = "A" } }, 5 })
⇥⇥⇥t.expect(refusal).toContain("daily limit") -- no EconomyDaily number for Levels: none allowed
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerScriptService.Server.Services.AdminService", "Roles", ROLES_SOURCE),
    ("ServerStorage.Tests.Audit.Server", "AdminRoles.spec", SPEC_SOURCE),
]
