#!/usr/bin/env python3
"""Batches M and M2 (Modular, MODULAR.md 2026-11-13): audit-server's items, each "one owner, same behaviour".

M (independent; my Modular window):
  L1 admin command groups      AdminService.Registry owns the ordered list (Registry.GroupOrder); Commands/help reads it
  L2 spawn strategies          SpawnService.SpawnModel owns the set (SpawnModel.Strategies); ModeValidator reads it
  L3 never-retried DataStore codes + isRetryable   DataService.Util owns both; ProfileManager and ItemExists use them
  L4 legacy accessory properties  AvatarService.AssetVetting owns the list; AvatarPool reads it
  #35 MatchMachine reads RewardPolicy.UnrewardedSources (was a hand copy); Environment logs a missing method at Error
  #39 MatchmakingService reads Keys.PlayerAttributes.CombatantId (was "CombatantId")
  #54 the spec-only hooks error outside Studio. The admin paths that used two of them do the work themselves now:
      WeaponService RefillAmmo / Infinite Ink -> local setAmmo (the method _SetAmmo = guard + setAmmo);
      SpecialService ClearLock -> recordFor + setLock (the method _SetLockedUntil = guard + the same).
      Left free (production callers): ProjectileService _CancelInFlight, SpecialService _AdminRefill, BotService's
      admin / DevBridge setters.
  meta#34 (audit-lobby-ui's request) CrateConfig crates carry Icon + Rarity (the UI copies go)
  shared#47 (a) the ranked DataStore names and key prefixes move to the server-only RankedService.RankedStoreNames
  shared#46 (audit-gameplay's offer) MovementValidator's Form type = RigContract.Form
  + new spec Audit/Server/Modular.spec
M2 (after audit-gameplay's Modular window: MatchPhases.IsUnderway, Keys.PlayerAttributes.CanPickR15):
  phase set {Loading, Intro, Playing, FinalPhase}: MatchmakingService LIVE_PHASES, MatchPlaceReceiver LIVE_PHASES,
      LeaveRules QUITTABLE, RotationMachine JOINING_PHASES -> MatchPhases.IsUnderway
  shared#47 (b) who may pick R15 beyond the admins: the server-only AvatarService.RigAccess (AvatarConfig's list stays
      empty, ids left there still count, with a warning); AvatarService sets the player attribute CanPickR15
  + new spec Audit/Server/ModularPhases.spec
Bases: pull/ (12:25Z), after/ (live after this session's pushes), tests/ (12:25Z), staged_m/ (M2 on top of M). The
window re-checks every live checksum (H.splice refuses a different one; nothing is applied unless every job dry-runs).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
NOTE = "-- (audit 2026-11-12, modular)"

# audit-gameplay's MatchPhases after (their 14:41Z copy; they send the live value after their window)
MATCHPHASES_AFTER = 533048212
# "keys": Keys.PlayerAttributes.CanPickR15 (asked of audit-gameplay); "literal": the attribute name as a string
CAN_PICK_MODE = "keys"
CAN_PICK = "Keys.PlayerAttributes.CanPickR15" if CAN_PICK_MODE == "keys" else '"CanPickR15"'


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def guard(svc: str, header: str) -> tuple:
    name = header.split(":")[1].split("(")[0]
    return (header + "\n", header + "\n" + f"⇥assert(RunService:IsStudio(), \"{svc}:{name} is a spec hook (Studio only)\") -- (audit 2026-11-12, server_match#54)\n")


LEGACY = "local LEGACY_ACCESSORY_PROPERTIES = {\n⇥\"HatAccessory\",\n⇥\"HairAccessory\",\n⇥\"FaceAccessory\",\n⇥\"NeckAccessory\",\n⇥\"ShouldersAccessory\",\n⇥\"FrontAccessory\",\n⇥\"BackAccessory\",\n⇥\"WaistAccessory\",\n}\n"
RETRY_FN = "local function isRetryable(message: string): boolean\n⇥for _, code in NON_RETRYABLE do\n⇥⇥if string.find(message, code, 1, true) then\n⇥⇥⇥return false\n⇥⇥end\n⇥end\n⇥return true\nend\n"
PHASES_REQ = f"local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) {NOTE} the phase sets' one owner\n"
UNDERWAY = "{ Loading = true, Intro = true, Playing = true, FinalPhase = true }"

JOBS = [
    (S + "AdminService.Registry", "pull", [
        ("local GROUPS: { [string]: boolean } = {\n⇥Movement = true,\n⇥Players = true,\n⇥Match = true,\n⇥Data = true,\n⇥Moderation = true,\n⇥Tools = true,\n}\n",
         f"{NOTE} the command groups in display order: the one list (Commands/help reads Registry.GroupOrder)\n"
         "local GROUP_ORDER: { string } = { \"Movement\", \"Players\", \"Match\", \"Data\", \"Moderation\", \"Tools\" }\n"
         "local GROUPS: { [string]: boolean } = {}\nfor _, group in GROUP_ORDER do\n⇥GROUPS[group] = true\nend\n"),
        ("Registry.Groups = table.freeze(table.clone(GROUPS))\n",
         "Registry.Groups = table.freeze(table.clone(GROUPS))\nRegistry.GroupOrder = table.freeze(table.clone(GROUP_ORDER)) " + NOTE + "\n"),
    ]),
    (S + "AdminService.Commands.help", "pull", [
        ("local GROUPS = { \"Movement\", \"Players\", \"Match\", \"Data\", \"Moderation\", \"Tools\" }\n",
         f"local GROUPS = require(script.Parent.Parent.Registry).GroupOrder {NOTE} the one list: AdminService.Registry\n"),
    ]),
    (S + "SpawnService.SpawnModel", "pull", [
        ("local SpawnModel = {}\nSpawnModel.__index = SpawnModel\n",
         f"local SpawnModel = {{}}\nSpawnModel.__index = SpawnModel\nSpawnModel.Strategies = table.freeze(table.clone(STRATEGIES)) {NOTE} the one set (ModeValidator reads it)\n"),
    ]),
    (S + "ModeService.ModeValidator", "pull", [
        ("local SPAWN_STRATEGIES = table.freeze({ TeamBase = true, Dispersed = true, FarthestFromEnemies = true, Random = true })\n",
         f"local SPAWN_STRATEGIES = require(script.Parent.Parent.SpawnService.SpawnModel).Strategies {NOTE} the one set: SpawnModel\n"),
    ]),
    (S + "DataService.Util", "pull", [
        ("⇥return check(value, \"value\", 0)\nend\n\nreturn Util",
         "⇥return check(value, \"value\", 0)\nend\n\n"
         f"{NOTE} DataStore error codes that retrying cannot fix (invalid key / name / value, value too large):\n"
         "-- the one list and test (ProfileManager and ItemExists use them).\n"
         "local NON_RETRYABLE = { \"101:\", \"102:\", \"103:\", \"104:\", \"105:\", \"106:\" }\n\n"
         "function Util.isRetryable(message: string): boolean\n⇥for _, code in NON_RETRYABLE do\n⇥⇥if string.find(message, code, 1, true) then\n⇥⇥⇥return false\n⇥⇥end\n⇥end\n⇥return true\nend\n\nreturn Util"),
    ]),
    (S + "DataService.ProfileManager", "after", [
        ("-- Error codes that retrying cannot fix (invalid key/name/value, value too large).\nlocal NON_RETRYABLE = { \"101:\", \"102:\", \"103:\", \"104:\", \"105:\", \"106:\" }\n\n" + RETRY_FN,
         f"-- Error codes that retrying cannot fix (invalid key/name/value, value too large). {NOTE[3:]}: the one list\n-- and test live in DataService/Util.\nlocal isRetryable = Util.isRetryable\n"),
    ]),
    (S + "DataService.ItemExists", "pull", [
        ("local NON_RETRYABLE = { \"101:\", \"102:\", \"103:\", \"104:\", \"105:\", \"106:\" }\n\nlocal ItemExists = {}\n", "local ItemExists = {}\n"),
        (RETRY_FN, f"local isRetryable = Util.isRetryable {NOTE} the one list and test: DataService/Util\n"),
    ]),
    (S + "AvatarService.AssetVetting", "pull", [
        (LEGACY + "local ITEM_NUMBER_PROPERTIES",
         LEGACY + f"AssetVetting.LegacyAccessoryProperties = table.freeze(table.clone(LEGACY_ACCESSORY_PROPERTIES)) {NOTE} the one list (AvatarPool reads it)\nlocal ITEM_NUMBER_PROPERTIES"),
    ]),
    (S + "AvatarService.AvatarPool", "pull", [
        (LEGACY + "local CLOTHING_PROPERTIES",
         f"local LEGACY_ACCESSORY_PROPERTIES = require(script.Parent.AssetVetting).LegacyAccessoryProperties {NOTE} the one list: AssetVetting\nlocal CLOTHING_PROPERTIES"),
    ]),
    (S + "MatchService.MatchMachine", "after", [
        ("-- source. Mirrored here so a plate shows what the profile holds a moment later (MatchEndShowcase.spec checks it\n",
         "-- source. Applied here too so a plate shows what the profile holds a moment later (MatchEndShowcase.spec checks it\n"),
        ("local UNREWARDED_SOURCES: { [string]: boolean } = { Custom = true, Test = true } -- RewardPolicy.UnrewardedSources\n",
         "local UNREWARDED_SOURCES: { [string]: boolean } = require(game:GetService(\"ServerScriptService\").Server.Services.ProgressionService.RewardPolicy).UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list\n"),
    ]),
    (S + "MatchService.Environment", "pull", [
        ("⇥⇥⇥⇥log:Debug(\"%s is not implemented yet; skipped\", key)\n",
         "⇥⇥⇥⇥log:Error(\"%s is not implemented; skipped\", key) -- (audit 2026-11-12, server_match#35: was a Debug line)\n"),
    ]),
    (S + "MatchmakingService", "pull", [
        ("return CharacterService:IsClientReady(player:GetAttribute(\"CombatantId\")) == true",
         "return CharacterService:IsClientReady(player:GetAttribute(Keys.PlayerAttributes.CombatantId)) == true -- (audit 2026-11-12, server_match#39)"),
    ]),
    (S + "BombService", "after", [
        guard("BombService", "function BombService:_SetThrowSequence(combatantId: CombatantId, seq: number)"),
        guard("BombService", "function BombService:_SetCooldownEnforced(enforced: boolean?)"),
        guard("BombService", "function BombService:_SetGrenadeLockedUntil(combatantId: CombatantId, untilTime: number?)"),
        guard("BombService", "function BombService:_SetDamageSink(sink: DamageSink?)"),
        guard("BombService", "function BombService:_SetLatencyOverride(override: ((player: Player) -> number?)?)"),
    ]),
    (S + "SpecialService", "pull", [
        guard("SpecialService", "function SpecialService:_LockAfter(id: CombatantId, kind: \"Spawn\" | \"Use\", time: number?)"),
        guard("SpecialService", "function SpecialService:_SetLockEnforced(enforced: boolean?)"),
        guard("SpecialService", "function SpecialService:_SetLockedUntil(id: CombatantId, untilTime: number?)"),
        guard("SpecialService", "function SpecialService:_SetUseSequence(id: CombatantId, seq: number, stream: string?)"),
        guard("SpecialService", "function SpecialService:_SetDamageSink(sink: DamageSink?)"),
        ("-- lock now (_SetLockedUntil(id, nil): LockedUntil and SpecialLockedUntil cleared). The gauge is left as it\n",
         "-- lock now (as _SetLockedUntil(id, nil) does: LockedUntil and SpecialLockedUntil cleared). The gauge is left as it\n"),
        ("function SpecialService:ClearLock(id: CombatantId)\n⇥self:_SetLockedUntil(id, nil)\nend\n",
         "function SpecialService:ClearLock(id: CombatantId)\n⇥local record = recordFor(id) -- (audit 2026-11-12, server_match#54) not through the Studio-only _SetLockedUntil\n"
         "⇥if record ~= nil then\n⇥⇥setLock(record, nil)\n⇥end\nend\n"),
    ]),
    (S + "BotService", "after", [
        guard("BotService", "function BotService:_SetGoal(combatantId: CombatantId, position: Vector3, hold: number?)"),
    ]),
    (S + "WeaponService", "after", [
        guard("WeaponService", "function WeaponService:_StepMelee(time: number?): number"),
        guard("WeaponService", "function WeaponService:_SetFireSequence(combatantId: CombatantId, seq: number)"),
        guard("WeaponService", "function WeaponService:SetLatencyOverride(override: ((player: Player) -> number?)?)"),
        guard("WeaponService", "function WeaponService:_SetSequence(combatantId: CombatantId, stream: string, seq: number)"),
        guard("WeaponService", "function WeaponService:_StepInspects(time: number?)"),
        ("-- Wave H (Chat 32, specs only): ammo of a slot (default: the active one; math.huge = a full magazine),\n"
         "-- cancelling that slot's running reload, published at once.\n"
         "function WeaponService:_SetAmmo(combatantId: CombatantId, ammo: number, index: number?)\n",
         "-- Wave H (Chat 32): ammo of a slot (default: the active one; math.huge = a full magazine),\n"
         "-- cancelling that slot's running reload, published at once. (audit 2026-11-12, server_match#54) RefillAmmo and\n"
         "-- Infinite Ink (keepLoaded) call this; the method :_SetAmmo is the Studio-only spec hook.\n"
         "local function setAmmo(combatantId: CombatantId, ammo: number, index: number?)\n"),
        ("⇥⇥publishArsenal(combatantId, record)\n⇥end\nend\n\n"
         "-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.\n"
         "-- Each slot goes through _SetAmmo(id, math.huge, slot): math.huge clamps",
         "⇥⇥publishArsenal(combatantId, record)\n⇥end\nend\n\n"
         "-- Wave H (Chat 32, specs only): setAmmo for specs.\n"
         "function WeaponService:_SetAmmo(combatantId: CombatantId, ammo: number, index: number?)\n"
         "⇥assert(RunService:IsStudio(), \"WeaponService:_SetAmmo is a spec hook (Studio only)\") -- (audit 2026-11-12, server_match#54)\n"
         "⇥setAmmo(combatantId, ammo, index)\nend\n\n"
         "-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.\n"
         "-- Each slot goes through setAmmo(id, math.huge, slot): math.huge clamps"),
        ("⇥⇥self:_SetAmmo(combatantId, math.huge, index)\n", "⇥⇥setAmmo(combatantId, math.huge, index)\n"),
        ("⇥⇥WeaponService:_SetAmmo(combatantId, math.huge)\n", "⇥⇥setAmmo(combatantId, math.huge)\n"),
    ]),
    (S + "ProjectileService", "after", [
        guard("ProjectileService", "function ProjectileService:_SetDamageSink(sink: DamageSink?)"),
    ]),
    ("ReplicatedStorage.Shared.Config.CrateConfig", "after", [
        ("⇥Style: string, -- the opening animation: \"Default\" (Part-built placeholder crates) or \"Koi\" (the user's chest model)\n",
         "⇥Style: string, -- the opening animation: \"Default\" (Part-built placeholder crates) or \"Koi\" (the user's chest model)\n"
         "⇥Icon: string, -- (audit 2026-11-12, modular / client_ui_meta#34) the crate's picture: the one copy (Inventory, crate opening)\n"
         "⇥Rarity: Tier, -- (audit 2026-11-12, modular) the tier colour of the crate's card\n"),
        ("⇥⇥Accent = \"#C6FF3D\", Accent2 = \"#FF4FA3\", Value = 1500,\n",
         "⇥⇥Accent = \"#C6FF3D\", Accent2 = \"#FF4FA3\", Value = 1500,\n⇥⇥Icon = \"rbxassetid://103799298909626\", Rarity = \"Common\", " + NOTE + "\n"),
        ("⇥⇥Accent = \"#2EF2FF\", Accent2 = \"#FF38D1\", Value = 3000,\n",
         "⇥⇥Accent = \"#2EF2FF\", Accent2 = \"#FF38D1\", Value = 3000,\n⇥⇥Icon = \"rbxassetid://103735045190258\", Rarity = \"Uncommon\", " + NOTE + "\n"),
        ("⇥⇥Accent = \"#FFD166\", Accent2 = \"#8A5CFF\", Value = 6000,\n",
         "⇥⇥Accent = \"#FFD166\", Accent2 = \"#8A5CFF\", Value = 6000,\n⇥⇥Icon = \"rbxassetid://78237156454492\", Rarity = \"Epic\", " + NOTE + "\n"),
        ("⇥⇥Accent = \"#FF3B3B\", Accent2 = \"#FFF3E2\", Value = 5000,\n",
         "⇥⇥Accent = \"#FF3B3B\", Accent2 = \"#FFF3E2\", Value = 5000,\n⇥⇥Icon = \"rbxassetid://84947905280829\", Rarity = \"Legendary\", " + NOTE + " (the user's art)\n"),
        ("⇥⇥Style = def.Style or \"Default\",\n",
         "⇥⇥Style = def.Style or \"Default\",\n⇥⇥Icon = def.Icon, " + NOTE + "\n⇥⇥Rarity = def.Rarity,\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.RankedConfig", "pull", [
        ("⇥⇥UseDataStores = false,\n⇥⇥StoreName = \"InkwaveRanked\",\n⇥⇥StudioStoreName = \"InkwaveRanked_Studio\",\n",
         "⇥⇥UseDataStores = false,\n⇥⇥-- (audit 2026-11-12, shared#47) the store names and key prefixes are server-only: RankedService.RankedStoreNames\n"),
        ("⇥⇥KeyPrefix = \"Ranked_\",\n⇥⇥StudioKeyPrefix = \"Sandbox_\",\n", ""),
        ("⇥⇥StorePrefix = \"InkwaveRankedLadder_S\", -- OrderedDataStore per season\n⇥⇥StudioStorePrefix = \"InkwaveRankedLadder_Studio_S\",\n",
         "⇥⇥-- (audit 2026-11-12, shared#47) the OrderedDataStore names (one per season): RankedService.RankedStoreNames\n"),
    ]),
    (S + "RankedService", "after", [
        ("local MatchTracker = require(script.MatchTracker)\n",
         "local MatchTracker = require(script.MatchTracker)\nlocal RankedStoreNames = require(script.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only\n"),
        ("(if isStudio() then config.StudioStorePrefix else config.StorePrefix)",
         "(if isStudio() then RankedStoreNames.StudioLadderPrefix else RankedStoreNames.LadderPrefix)"),
        ("⇥⇥⇥KeyPrefix = storage.StudioKeyPrefix,\n", "⇥⇥⇥KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) server only\n"),
        ("local name = if isStudio() then storage.StudioStoreName else storage.StoreName",
         "local name = if isStudio() then RankedStoreNames.StudioStoreName else RankedStoreNames.StoreName"),
        ("KeyPrefix = if isStudio() then storage.StudioKeyPrefix else storage.KeyPrefix,",
         "KeyPrefix = if isStudio() then RankedStoreNames.StudioKeyPrefix else RankedStoreNames.KeyPrefix,"),
        ("KeyPrefix = RankedConfig.Storage.StudioKeyPrefix,", "KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) the Studio keys"),
    ]),
    (T + "Ranked.Structure.spec", "tests", [
        ("⇥⇥⇥t.expect(RankedConfig.Storage.KeyPrefix).never.toBe(RankedConfig.Storage.StudioKeyPrefix)\n",
         "⇥⇥⇥local names = require(ServerScriptService.Server.Services.RankedService.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only\n"
         "⇥⇥⇥t.expect(names.KeyPrefix).never.toBe(names.StudioKeyPrefix)\n"),
    ]),
    (S + "MovementValidationService.MovementValidator", "after", [
        ("local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)\n",
         "local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)\n"
         "local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract) -- (audit 2026-11-12, shared#46) the Form type's owner\n"),
        ("export type Form = \"Kid\" | \"Squid\" -- probe form of a sample (Chat 06B: squid probes pass grates)",
         "export type Form = RigContract.Form -- probe form of a sample (Chat 06B: squid probes pass grates); one owner (audit 2026-11-12, shared#46)"),
    ]),
]

RANKED_STORE_NAMES = (
    "--!strict\n"
    "--[[\n"
    "⇥RankedStoreNames — (audit 2026-11-12, shared#47) the ranked DataStore / OrderedDataStore names and key prefixes.\n"
    "⇥SERVER ONLY: they were in the replicated RankedConfig.Storage / .Leaderboard (values unchanged). Studio keys never\n"
    "⇥collide with live keys (KeyPrefix vs StudioKeyPrefix).\n"
    "]]\n\n"
    "return table.freeze({\n"
    "⇥StoreName = \"InkwaveRanked\",\n"
    "⇥StudioStoreName = \"InkwaveRanked_Studio\",\n"
    "⇥KeyPrefix = \"Ranked_\",\n"
    "⇥StudioKeyPrefix = \"Sandbox_\",\n"
    "⇥LadderPrefix = \"InkwaveRankedLadder_S\", -- OrderedDataStore per season (+ the season id)\n"
    "⇥StudioLadderPrefix = \"InkwaveRankedLadder_Studio_S\",\n"
    "})\n"
)

MODULAR_SPEC = """--!strict
-- Audit/Server (2026-11-12) Modular: one owner for each server constant (MODULAR.md, audit-server), same behaviour.
--   L1 the admin command groups: AdminService.Registry.GroupOrder (Commands/help reads it)
--   L2 the spawn strategies: SpawnService.SpawnModel.Strategies (ModeValidator reads it)
--   L3 the DataStore codes never retried: DataService.Util.isRetryable (ProfileManager and ItemExists use it)
--   L4 the legacy accessory properties: AvatarService.AssetVetting.LegacyAccessoryProperties (AvatarPool reads it)
--   server_match#35 RewardPolicy.UnrewardedSources is the one list; Environment logs a missing method at Error, once
--   server_match#39 the combatant attribute is Keys.PlayerAttributes.CombatantId
--   server_match#54 the spec hooks still run in Studio; RefillAmmo no longer goes through _SetAmmo
--   client_ui_meta#34 every crate carries its Icon and Rarity (the one copy)
--   shared#47 the ranked DataStore names and key prefixes are server-only (RankedService.RankedStoreNames)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Registry = require(Services.AdminService.Registry)
local SpawnModel = require(Services.SpawnService.SpawnModel)
local ModeValidator = require(Services.ModeService.ModeValidator)
local Util = require(Services.DataService.Util)
local AssetVetting = require(Services.AvatarService.AssetVetting)
local RewardPolicy = require(Services.ProgressionService.RewardPolicy)
local Environment = require(Services.MatchService.Environment)
local RankedStoreNames = require(Services.RankedService.RankedStoreNames)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function strategyProblems(strategy: any): { string }
⇥local found = {}
⇥for _, problem in ModeValidator.Collect({ SpawnRules = { Strategy = strategy, DropHeight = 0 } }) do
⇥⇥if string.find(problem, "SpawnRules.Strategy", 1, true) then
⇥⇥⇥table.insert(found, problem)
⇥⇥end
⇥end
⇥return found
end

return function(t: TestKit.Context)
⇥t.describe("one owner per constant (modular)", function()
⇥⇥t.it("L1: the admin groups come from Registry.GroupOrder, in display order", function()
⇥⇥⇥t.expect(table.concat(Registry.GroupOrder, ",")).toBe("Movement,Players,Match,Data,Moderation,Tools")
⇥⇥⇥t.expect(table.isfrozen(Registry.GroupOrder)).toBe(true)
⇥⇥⇥local count = 0
⇥⇥⇥for group, on in Registry.Groups do
⇥⇥⇥⇥count += 1
⇥⇥⇥⇥t.expect(on).toBe(true)
⇥⇥⇥⇥t.expect(table.find(Registry.GroupOrder, group) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(count).toBe(#Registry.GroupOrder)
⇥⇥end)

⇥⇥t.it("L2: SpawnModel.Strategies is the set ModeValidator accepts", function()
⇥⇥⇥local names = {}
⇥⇥⇥for name, on in SpawnModel.Strategies do
⇥⇥⇥⇥t.expect(on).toBe(true)
⇥⇥⇥⇥table.insert(names, name)
⇥⇥⇥⇥t.expect(#strategyProblems(name)).toBe(0)
⇥⇥⇥end
⇥⇥⇥table.sort(names)
⇥⇥⇥t.expect(table.concat(names, ",")).toBe("Dispersed,FarthestFromEnemies,Random,TeamBase")
⇥⇥⇥t.expect(table.isfrozen(SpawnModel.Strategies)).toBe(true)
⇥⇥⇥t.expect(#strategyProblems("Bogus")).toBe(1)
⇥⇥end)

⇥⇥t.it("L3: the never-retried DataStore codes are Util.isRetryable's", function()
⇥⇥⇥for code = 101, 106 do
⇥⇥⇥⇥t.expect(Util.isRetryable(tostring(code) .. ": the key name exceeds the limit")).toBe(false)
⇥⇥⇥end
⇥⇥⇥t.expect(Util.isRetryable("502: API Services rejected request")).toBe(true)
⇥⇥⇥t.expect(Util.isRetryable("Request was throttled. Try sending fewer requests.")).toBe(true)
⇥⇥⇥t.expect(Util.isRetryable("")).toBe(true)
⇥⇥end)

⇥⇥t.it("L4: AssetVetting owns the legacy accessory properties (real HumanoidDescription fields)", function()
⇥⇥⇥local list = AssetVetting.LegacyAccessoryProperties
⇥⇥⇥t.expect(table.isfrozen(list)).toBe(true)
⇥⇥⇥t.expect(table.concat(list, ",")).toBe(
⇥⇥⇥⇥"HatAccessory,HairAccessory,FaceAccessory,NeckAccessory,ShouldersAccessory,FrontAccessory,BackAccessory,WaistAccessory"
⇥⇥⇥)
⇥⇥⇥local description = Instance.new("HumanoidDescription")
⇥⇥⇥for _, property in list do
⇥⇥⇥⇥t.expect(type((description :: any)[property])).toBe("string")
⇥⇥⇥end
⇥⇥⇥description:Destroy()
⇥⇥end)

⇥⇥t.it("server_match#35: the unrewarded sources are RewardPolicy's; a missing method is one Error line", function()
⇥⇥⇥local sources = {}
⇥⇥⇥for source, on in RewardPolicy.UnrewardedSources do
⇥⇥⇥⇥t.expect(on).toBe(true)
⇥⇥⇥⇥table.insert(sources, source)
⇥⇥⇥end
⇥⇥⇥table.sort(sources)
⇥⇥⇥t.expect(table.concat(sources, ",")).toBe("Custom,Test")
⇥⇥⇥local errors: { string } = {}
⇥⇥⇥local function quiet() end
⇥⇥⇥local log = {
⇥⇥⇥⇥Debug = quiet,
⇥⇥⇥⇥Info = quiet,
⇥⇥⇥⇥Warn = quiet,
⇥⇥⇥⇥Error = function(_self: any, format: string, ...: any)
⇥⇥⇥⇥⇥table.insert(errors, string.format(format, ...))
⇥⇥⇥⇥end,
⇥⇥⇥⇥IsEnabled = function()
⇥⇥⇥⇥⇥return true
⇥⇥⇥⇥end,
⇥⇥⇥}
⇥⇥⇥local root = Instance.new("Folder")
⇥⇥⇥local env = Environment.live({ MapService = {} } :: any, log :: any, root) :: any
⇥⇥⇥t.expect(env.HasMap("Nowhere")).toBe(false)
⇥⇥⇥t.expect(env.HasMap("Nowhere")).toBe(false)
⇥⇥⇥local missing = 0
⇥⇥⇥for _, line in errors do
⇥⇥⇥⇥if line == "MapService:HasMap is not implemented; skipped" then
⇥⇥⇥⇥⇥missing += 1
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(missing).toBe(1)
⇥⇥⇥root:Destroy()
⇥⇥end)

⇥⇥t.it("server_match#39: the combatant attribute name is the Keys one", function()
⇥⇥⇥t.expect(Keys.PlayerAttributes.CombatantId).toBe("CombatantId")
⇥⇥end)

⇥⇥t.it("server_match#54: the spec hooks still run in Studio; RefillAmmo does not need them", function()
⇥⇥⇥t.expect(RunService:IsStudio()).toBe(true)
⇥⇥⇥local WeaponService = require(Services.WeaponService) :: any
⇥⇥⇥local ProjectileService = require(Services.ProjectileService) :: any
⇥⇥⇥ProjectileService:_SetDamageSink(nil)
⇥⇥⇥WeaponService:_SetAmmo(-1, 0)
⇥⇥⇥t.expect(WeaponService:RefillAmmo(-1)).toBe(false)
⇥⇥end)

⇥⇥t.it("client_ui_meta#34: every crate carries its Icon and Rarity", function()
⇥⇥⇥local expected = {
⇥⇥⇥⇥StreetPaint = { "rbxassetid://103799298909626", "Common" },
⇥⇥⇥⇥NeonArcade = { "rbxassetid://103735045190258", "Uncommon" },
⇥⇥⇥⇥CosmicVault = { "rbxassetid://78237156454492", "Epic" },
⇥⇥⇥⇥KoiCrate = { "rbxassetid://84947905280829", "Legendary" },
⇥⇥⇥}
⇥⇥⇥local seen = 0
⇥⇥⇥for _, crate in CrateConfig.List do
⇥⇥⇥⇥t.expect(type(crate.Icon) == "string" and string.match(crate.Icon, "^rbxassetid://%d+$") ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(table.find(CrateConfig.Tiers, crate.Rarity) ~= nil).toBe(true)
⇥⇥⇥⇥local want = expected[crate.Id]
⇥⇥⇥⇥if want ~= nil then
⇥⇥⇥⇥⇥seen += 1
⇥⇥⇥⇥⇥t.expect(crate.Icon).toBe(want[1])
⇥⇥⇥⇥⇥t.expect(crate.Rarity).toBe(want[2])
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(seen).toBe(4)
⇥⇥end)

⇥⇥t.it("shared#47: the ranked DataStore names are server-only", function()
⇥⇥⇥t.expect(RankedStoreNames.StoreName).toBe("InkwaveRanked")
⇥⇥⇥t.expect(RankedStoreNames.StudioStoreName).toBe("InkwaveRanked_Studio")
⇥⇥⇥t.expect(RankedStoreNames.KeyPrefix).toBe("Ranked_")
⇥⇥⇥t.expect(RankedStoreNames.StudioKeyPrefix).toBe("Sandbox_")
⇥⇥⇥t.expect(RankedStoreNames.LadderPrefix).toBe("InkwaveRankedLadder_S")
⇥⇥⇥t.expect(RankedStoreNames.StudioLadderPrefix).toBe("InkwaveRankedLadder_Studio_S")
⇥⇥⇥t.expect(table.isfrozen(RankedStoreNames)).toBe(true)
⇥⇥⇥for _, key in { "StoreName", "StudioStoreName", "KeyPrefix", "StudioKeyPrefix" } do
⇥⇥⇥⇥t.expect(rawget(RankedConfig.Storage :: any, key)).toBeNil()
⇥⇥⇥end
⇥⇥⇥for _, key in { "StorePrefix", "StudioStorePrefix" } do
⇥⇥⇥⇥t.expect(rawget(RankedConfig.Leaderboard :: any, key)).toBeNil()
⇥⇥⇥end
⇥⇥end)
⇥end)
end
"""

# ---------------------------------------------------------------- M2 (after audit-gameplay's window)

JOBS2 = [
    (S + "MatchmakingService", "staged_m", [
        ("local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n", "local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n" + PHASES_REQ),
        (f"local LIVE_PHASES: {{ [string]: boolean }} = {UNDERWAY}\n\n--[[\n⇥(matchmaking 2026-10-20, Arcade) The match server keeps its registry",
         "--[[\n⇥(matchmaking 2026-10-20, Arcade) The match server keeps its registry"),
        ("local live = phase ~= nil and LIVE_PHASES[phase] == true",
         f"local live = MatchPhases.IsUnderway(phase) {NOTE} Loading .. FinalPhase"),
    ]),
    (S + "MatchmakingService.MatchPlaceReceiver", "after", [
        ("local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n", "local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n" + PHASES_REQ),
        ("-- (map voting 2026-10-22) phases a match is live in (QUIT MATCH works there, so no \"leave now\" from the vote)\n"
         f"local LIVE_PHASES: {{ [string]: boolean }} = {UNDERWAY}\n",
         "-- (map voting 2026-10-22) phases a match is live in (QUIT MATCH works there, so no \"leave now\" from the vote):\n"
         f"-- MatchPhases.IsUnderway {NOTE[3:]}\n"),
        ("if now ~= nil and LIVE_PHASES[now] then", "if MatchPhases.IsUnderway(now) then"),
    ]),
    (S + "MatchService.LeaveRules", "pull", [
        ("local Schema = require(ReplicatedStorage.Shared.Networking.Schema)\n", "local Schema = require(ReplicatedStorage.Shared.Networking.Schema)\n" + PHASES_REQ),
        ("-- Phases a participant may quit from (the match exists and is not over yet).\n"
         f"local QUITTABLE: {{ [string]: boolean }} = {UNDERWAY}\n",
         f"-- Phases a participant may quit from (the match exists and is not over yet): MatchPhases.IsUnderway {NOTE[3:]}.\n"),
        ("if phase == nil or not QUITTABLE[phase] or currentMatchId == nil then", "if not MatchPhases.IsUnderway(phase) or currentMatchId == nil then"),
    ]),
    (S + "RotationService.RotationMachine", "pull", [
        ("local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n", "local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n" + PHASES_REQ),
        ("-- (Chat 44) Phases a round's new bots join in (MatchService admits them to the roster from Loading on).\n"
         f"local JOINING_PHASES: {{ [string]: boolean }} = {UNDERWAY}\n",
         "-- (Chat 44) Phases a round's new bots join in (MatchService admits them to the roster from Loading on):\n"
         f"-- MatchPhases.IsUnderway {NOTE[3:]}\n"),
        ("if self._toSpawn > 0 and JOINING_PHASES[self._env.GetMatchPhase()] then",
         "if self._toSpawn > 0 and MatchPhases.IsUnderway(self._env.GetMatchPhase()) then"),
    ]),
    (S + "AvatarService", "pull", [
        ("local Wardrobe = require(script.Wardrobe)\n",
         "local Wardrobe = require(script.Wardrobe)\nlocal RigAccess = require(script.RigAccess) -- (audit 2026-11-12, shared#47) who may pick R15: a server-only list\n"),
        ("⇥return RigChoice.forPlayer(setting, userId, isAdmin)\n",
         "⇥return RigChoice.forPlayer(setting, userId, isAdmin, RigAccess.Config) -- (audit 2026-11-12, shared#47) the server-only list\n"),
        ("local function onPlayerAdded(player: Player)\n⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:AddHuman(player.UserId)\n⇥end\nend\n\n"
         "local function onPlayerRemoving(player: Player)\n⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:RemoveHuman(player.UserId)\n⇥end\nend\n",
         "-- (audit 2026-11-12, shared#47) Clients get a yes / no, never the R15 list: the player attribute CanPickR15 (FinalLayout\n"
         "-- shows the AVATAR TYPE row from it), set at join and again whenever the player's IsAdmin changes.\n"
         f"local CAN_PICK_R15 = {CAN_PICK}\n"
         "local rigAccessWatch: { [Player]: RBXScriptConnection } = {}\n\n"
         "local function publishRigAccess(player: Player)\n"
         "⇥local isAdmin = player:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true\n"
         "⇥player:SetAttribute(CAN_PICK_R15, RigChoice.canPickR15(player.UserId, isAdmin, RigAccess.Config))\n"
         "end\n\n"
         "local function onPlayerAdded(player: Player)\n⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:AddHuman(player.UserId)\n⇥end\n"
         "⇥if rigAccessWatch[player] == nil then -- (audit 2026-11-12, shared#47)\n"
         "⇥⇥rigAccessWatch[player] = player:GetAttributeChangedSignal(Keys.PlayerAttributes.IsAdmin):Connect(function()\n"
         "⇥⇥⇥publishRigAccess(player)\n⇥⇥end)\n⇥⇥publishRigAccess(player)\n⇥end\nend\n\n"
         "local function onPlayerRemoving(player: Player)\n⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:RemoveHuman(player.UserId)\n⇥end\n"
         "⇥local watch = rigAccessWatch[player] -- (audit 2026-11-12, shared#47)\n"
         "⇥if watch ~= nil then\n⇥⇥watch:Disconnect()\n⇥⇥rigAccessWatch[player] = nil\n⇥end\nend\n"),
        ("⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:Stop()\n⇥end\nend\n",
         "⇥local source = friendSource\n⇥if source ~= nil then\n⇥⇥source:Stop()\n⇥end\n"
         "⇥for _, watch in rigAccessWatch do -- (audit 2026-11-12, shared#47)\n⇥⇥watch:Disconnect()\n⇥end\n⇥table.clear(rigAccessWatch)\nend\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.AvatarConfig", "pull", [
        ("⇥⇥SpecialUserIds = {} :: { number }, -- beyond the admins: UserIds allowed to pick R15\n",
         "⇥⇥-- (audit 2026-11-12, shared#47) this list replicates to every client. The server reads AvatarService/RigAccess (which\n"
         "⇥⇥-- includes these ids) and publishes CanPickR15; once FinalLayout reads that attribute, move ids there, keep this empty.\n"
         "⇥⇥SpecialUserIds = {} :: { number }, -- beyond the admins: UserIds allowed to pick R15\n"),
    ]),
]

RIG_ACCESS = """--!strict
--[[
⇥RigAccess — (audit 2026-11-12, shared#47) SERVER ONLY: who may pick R15 (Settings > AVATAR TYPE) beyond the admins
⇥while AvatarConfig.Rig.R15Access is "Special". Config = AvatarConfig.Rig with SpecialUserIds = this list plus the ids
⇥in AvatarConfig.Rig.SpecialUserIds (that one replicates to every client). AvatarService builds bodies with it and
⇥publishes the yes / no player attribute CanPickR15. Until FinalLayout reads that attribute (weapon inspect's file,
⇥after its sign-off) the Settings row still checks AvatarConfig's list, so ids go there for now; afterwards move them
⇥here and keep AvatarConfig's list empty.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)

-- Beyond the admins: UserIds allowed to pick R15 that never reach a client (see above for when to use it).
local SPECIAL_USER_IDS: { number } = {}

local ids = table.clone(SPECIAL_USER_IDS)
for _, id in AvatarConfig.Rig.SpecialUserIds do
⇥if table.find(ids, id) == nil then
⇥⇥table.insert(ids, id)
⇥end
end

local config: { [string]: any } = {}
for key, value in (AvatarConfig.Rig :: any) do
⇥config[key] = value
end
config.SpecialUserIds = table.freeze(ids)

return table.freeze({
⇥SpecialUserIds = table.freeze(table.clone(SPECIAL_USER_IDS)),
⇥Config = table.freeze(config),
})
"""

PHASES_SPEC = """--!strict
-- Audit/Server (2026-11-12) Modular, part 2 (after audit-gameplay's MatchPhases.IsUnderway):
--   the "match underway" phases (Loading, Intro, Playing, FinalPhase) have one owner, MatchPhases.IsUnderway
--   (MatchmakingService, MatchPlaceReceiver, LeaveRules and RotationMachine read it; their four copies are gone);
--   shared#47 the server decides R15 from AvatarService.RigAccess (its own ids + AvatarConfig's) and publishes CanPickR15.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice)
local LeaveRules = require(Services.MatchService.LeaveRules)
local RigAccess = require(Services.AvatarService.RigAccess)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local UNDERWAY = { "Loading", "Intro", "Playing", "FinalPhase" }
local NOT_UNDERWAY = { "Waiting", "Lobby", "Ended", "Results", "Resetting", "Bogus" }

return function(t: TestKit.Context)
⇥t.describe("one owner per constant (modular, part 2)", function()
⇥⇥t.it("IsUnderway holds exactly the four phases the copies held", function()
⇥⇥⇥for _, phase in UNDERWAY do
⇥⇥⇥⇥t.expect(MatchPhases.IsUnderway(phase)).toBe(true)
⇥⇥⇥end
⇥⇥⇥for _, phase in NOT_UNDERWAY do
⇥⇥⇥⇥t.expect(MatchPhases.IsUnderway(phase)).toBe(false)
⇥⇥⇥end
⇥⇥⇥t.expect(MatchPhases.IsUnderway(nil)).toBe(false)
⇥⇥end)

⇥⇥t.it("LeaveRules: a quit is possible in every underway phase, as before", function()
⇥⇥⇥for _, phase in UNDERWAY do
⇥⇥⇥⇥local ok, reason = LeaveRules.check(phase, "m1", "m1", 1, true)
⇥⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥⇥t.expect(reason).toBeNil()
⇥⇥⇥end
⇥⇥⇥for _, phase in { "Waiting", "Lobby", "Resetting" } do
⇥⇥⇥⇥t.expect(select(2, LeaveRules.check(phase, "m1", "m1", 1, true))).toBe("NoMatch")
⇥⇥⇥end
⇥⇥⇥t.expect(select(2, LeaveRules.check(nil, "m1", "m1", 1, true))).toBe("NoMatch")
⇥⇥⇥t.expect(select(2, LeaveRules.check("Ended", "m1", "m1", 1, true))).toBe("MatchOver")
⇥⇥end)

⇥⇥t.it("shared#47: the server's R15 list (RigAccess) holds AvatarConfig's ids and its own; the rules stay AvatarConfig's", function()
⇥⇥⇥for _, id in AvatarConfig.Rig.SpecialUserIds do
⇥⇥⇥⇥t.expect(table.find(RigAccess.Config.SpecialUserIds, id) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(table.isfrozen(RigAccess.Config)).toBe(true)
⇥⇥⇥for key, value in (AvatarConfig.Rig :: any) do
⇥⇥⇥⇥if key ~= "SpecialUserIds" then
⇥⇥⇥⇥⇥t.expect(RigAccess.Config[key]).toBe(value)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥for _, id in RigAccess.SpecialUserIds do
⇥⇥⇥⇥t.expect(table.find(RigAccess.Config.SpecialUserIds, id) ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(RigChoice.canPickR15(id, false, RigAccess.Config)).toBe(RigChoice.isEnabled())
⇥⇥⇥end
⇥⇥⇥t.expect(RigChoice.canPickR15(1, false, RigAccess.Config)).toBe(RigChoice.canPickR15(1, false))
⇥⇥⇥t.expect(RigChoice.canPickR15(1, true, RigAccess.Config)).toBe(RigChoice.canPickR15(1, true))
⇥⇥end)
⇥end)
end
"""

BATCHES = [
    ("M", "staged_m", "batch_M_modular.lua", JOBS, [
        (S + "RankedService", "RankedStoreNames", RANKED_STORE_NAMES),
        (T + "Audit.Server", "Modular.spec", MODULAR_SPEC),
    ], []),
    ("M2", "staged_m2", "batch_M2_modular.lua", JOBS2, [
        (S + "AvatarService", "RigAccess", RIG_ACCESS),
        (T + "Audit.Server", "ModularPhases.spec", PHASES_SPEC),
    ], [
        'local MP = H.resolve("ReplicatedStorage.Shared.Modes.MatchPhases")',
        f'assert(MP ~= nil and H.sum((MP :: any).Source) == {MATCHPHASES_AFTER}, "MatchPhases is not audit-gameplay\'s after yet")',
        'assert(string.find((MP :: any).Source, "function MatchPhases.IsUnderway", 1, true) ~= nil, "no MatchPhases.IsUnderway")',
    ] + ([
        'local KEYS = H.resolve("ReplicatedStorage.Shared.Types.Keys")',
        "assert(KEYS ~= nil and string.find((KEYS :: any).Source, 'CanPickR15 = \"CanPickR15\"', 1, true) ~= nil, \"Keys.PlayerAttributes.CanPickR15 missing\")",
    ] if CAN_PICK_MODE == "keys" else [])),
]


def build(tag, stage_dir, batch_name, jobs, new_modules, gates):
    os.makedirs(os.path.join(ROOT, stage_dir), exist_ok=True)
    lua = [
        "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
        "local APPLY = true",
        "local out = {}",
    ] + gates + ["local jobs = {"]
    for path, base_dir, hunks in jobs:
        raw = open(os.path.join(ROOT, base_dir, path + ".lua"), "rb").read()
        text = raw.decode("utf-8")
        assert TAB not in text
        before = checksum(raw)
        for i, (old, new) in enumerate(hunks, 1):
            o, n = old.replace(TAB, "\t"), new.replace(TAB, "\t")
            a = text.find(o)
            assert a >= 0, f"{path} hunk {i}: not found"
            assert text.find(o, a + len(o)) < 0, f"{path} hunk {i}: matches twice"
            text = text[:a] + n + text[a + len(o):]
        out_b = text.encode("utf-8")
        after = checksum(out_b)
        with open(os.path.join(ROOT, stage_dir, path + ".lua"), "wb") as f:
            f.write(out_b)
        lua.append(f'{{ "{path}", {before}, {after}, {{')
        for old, new in hunks:
            assert "]==]" not in old + new and not old.startswith("\n") and not new.startswith("\n")
            lua.append(f"\t{{ [==[{old}]==], [==[{new}]==] }},")
        lua.append("} },")
        print(f"{tag} {path}: {before} -> {after}")
    lua += [
        "}",
        "for _, j in jobs do",
        "\tlocal r = H.splice(j[1], j[2], j[4], false)",
        '\tlocal want = "-> " .. tostring(j[3])',
        '\tassert(string.sub(r, -#want) == want, "unexpected: " .. r)',
        "end",
    ]
    for parent, name, source in new_modules:
        assert "]=====]" not in source and not source.startswith("\n")
        text = source.replace(TAB, "\t").encode("utf-8")
        s = checksum(text)
        with open(os.path.join(ROOT, stage_dir, f"{parent}.{name}.lua"), "wb") as f:
            f.write(text)
        lua += [
            f'assert(H.resolve("{parent}.{name}") == nil, "{name} already exists")',
            f"table.insert(out, H.write(\"{parent}\", \"{name}\", \"ModuleScript\", [=====[\n{source}]=====], APPLY))",
            f'assert(string.find(out[#out], " {s}$") ~= nil, out[#out])',
        ]
        print(f"{tag} NEW {parent}.{name}: {len(text)} bytes {s}")
    lua += [
        "if APPLY then",
        "\tfor _, j in jobs do",
        "\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "\tend",
        "end",
        'return table.concat(out, "\\n")',
    ]
    chunk = "\n".join(lua) + "\n"
    with open(os.path.join(SCRATCH, batch_name), "w", encoding="utf-8") as f:
        f.write(chunk)
    print(f"{tag}: {batch_name} {len(chunk.encode('utf-8'))} bytes; {len(jobs)} jobs + {len(new_modules)} new")


if __name__ == "__main__":
    for batch in BATCHES:
        build(*batch)
