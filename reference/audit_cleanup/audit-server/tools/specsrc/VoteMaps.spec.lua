--!strict
-- Audit/Server (2026-11-12) audit fix 10: the arcade map vote offered "SpecArena: Free For All". Its maps now come from the
-- configs' map lists only (MatchVote.listedMaps: the arcade playlist's MapPool, else the RotationConfig maps hosting the
-- mode), present in the place, real maps first; TestingMap (IsTestMap, yet the live free-for-all map) keeps its FFA card.
-- And the specs' arena (DevTools/MapBuilders/SpecArena) no longer outlives a run that never released it.

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local MatchVote = require(ServerScriptService.Server.Services.MatchmakingService.MatchVote)
local SpecArena = require(ServerStorage.DevTools.MapBuilders.SpecArena) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }

-- The place as Studio had it: SpecArena (test map, every mode), TestingMap (test map: CTF, TDM, FFA), Tidewater (CTF, TDM).
local INFO: { [string]: any } = {
⇥SpecArena = { DisplayName = "SpecArena", IsTestMap = true },
⇥TestingMap = { DisplayName = "Testing Map", IsTestMap = true },
⇥TidewaterPlaza = { DisplayName = "Tidewater Plaza" },
}
local FOLDER: { [string]: { string } } = {
⇥CaptureTheFlag = { "SpecArena", "TestingMap", "TidewaterPlaza" },
⇥TeamDeathmatch = { "SpecArena", "TestingMap", "TidewaterPlaza" },
⇥FreeForAll = { "SpecArena", "TestingMap" },
}

local function catalog(): any
⇥return {
⇥⇥IsModeAllowed = function(_modeId: string): boolean
⇥⇥⇥return true
⇥⇥end,
⇥⇥GetMapsForMode = function(modeId: string): { string }
⇥⇥⇥return table.clone(FOLDER[modeId] or {})
⇥⇥end,
⇥⇥-- the old pool's source (real maps first, else every map): SpecArena + TestingMap for free-for-all
⇥⇥GetQuickPlayMaps = function(modeId: string): { string }
⇥⇥⇥local real: { string } = {}
⇥⇥⇥for _, mapId in FOLDER[modeId] or {} do
⇥⇥⇥⇥if INFO[mapId].IsTestMap ~= true then
⇥⇥⇥⇥⇥table.insert(real, mapId)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥return if #real > 0 then real else table.clone(FOLDER[modeId] or {})
⇥⇥end,
⇥}
end

local MAPS = {
⇥GetMapInfo = function(_self: any, mapId: string): any
⇥⇥return INFO[mapId]
⇥end,
}

return function(t: TestKit.Context)
⇥t.describe("the arcade map vote (fix 10)", function()
⇥⇥t.it("never offers a map no config lists; TestingMap keeps free-for-all, Tidewater the team modes", function()
⇥⇥⇥local pool = MatchVote.arcadeCandidates(catalog(), MAPS, MODES)
⇥⇥⇥local byMap: { [string]: { string } } = {}
⇥⇥⇥for _, candidate in pool do
⇥⇥⇥⇥byMap[candidate.MapId] = candidate.Modes
⇥⇥⇥end
⇥⇥⇥t.expect(byMap.SpecArena).toBeNil()
⇥⇥⇥t.expect(byMap.TestingMap).toEqual({ "FreeForAll" })
⇥⇥⇥t.expect(byMap.TidewaterPlaza).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
⇥⇥⇥for _, candidate in pool do
⇥⇥⇥⇥for _, modeId in candidate.Modes do
⇥⇥⇥⇥⇥t.expect(table.find(MatchVote.listedMaps(modeId), candidate.MapId)).never.toBeNil()
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("lists the configs' maps: the arcade playlist's pool first, else the rotation's", function()
⇥⇥⇥t.expect(MatchVote.listedMaps("FreeForAll")).toEqual({ "TestingMap" })
⇥⇥⇥t.expect(table.find(MatchVote.listedMaps("TeamDeathmatch"), "TidewaterPlaza")).never.toBeNil()
⇥⇥⇥for _, modeId in MODES do
⇥⇥⇥⇥t.expect(table.find(MatchVote.listedMaps(modeId), "SpecArena")).toBeNil()
⇥⇥⇥end
⇥⇥end)
⇥end)

⇥t.describe("the specs' arena (fix 10)", function()
⇥⇥-- every case works in a scratch folder (Hold's Folder option), never ServerStorage.Maps, which this run holds
⇥⇥local function scratch(): Folder
⇥⇥⇥local folder = Instance.new("Folder")
⇥⇥⇥folder.Name = "AuditSpecArenaScratch"
⇥⇥⇥return folder
⇥⇥end

⇥⇥t.it("the last release removes it", function()
⇥⇥⇥local folder = scratch()
⇥⇥⇥local now = 1000
⇥⇥⇥local function clock(): number
⇥⇥⇥⇥return now
⇥⇥⇥end
⇥⇥⇥local function never(_seconds: number, _fn: () -> ()) end
⇥⇥⇥local first = SpecArena.Hold({ Folder = folder, Now = clock, Delay = never })
⇥⇥⇥local second = SpecArena.Hold({ Folder = folder, Now = clock, Delay = never })
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).never.toBeNil()
⇥⇥⇥first()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).never.toBeNil()
⇥⇥⇥second()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).toBeNil()
⇥⇥⇥folder:Destroy()
⇥⇥end)

⇥⇥t.it("a hold whose run died stops counting after HoldMax: the next run's release removes the arena", function()
⇥⇥⇥local folder = scratch()
⇥⇥⇥local now = 1000
⇥⇥⇥local function clock(): number
⇥⇥⇥⇥return now
⇥⇥⇥end
⇥⇥⇥local function never(_seconds: number, _fn: () -> ()) end
⇥⇥⇥SpecArena.Hold({ Folder = folder, Now = clock, Delay = never }) -- this run dies: never released
⇥⇥⇥now += SpecArena.HoldMax + 1
⇥⇥⇥local release = SpecArena.Hold({ Folder = folder, Now = clock, Delay = never })
⇥⇥⇥release()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).toBeNil()
⇥⇥⇥folder:Destroy()
⇥⇥end)

⇥⇥t.it("a dead run's own hold also lets go by itself HoldMax later", function()
⇥⇥⇥local folder = scratch()
⇥⇥⇥local later: { () -> () } = {}
⇥⇥⇥SpecArena.Hold({
⇥⇥⇥⇥Folder = folder,
⇥⇥⇥⇥Now = function(): number
⇥⇥⇥⇥⇥return 1000
⇥⇥⇥⇥end,
⇥⇥⇥⇥Delay = function(seconds: number, fn: () -> ())
⇥⇥⇥⇥⇥t.expect(seconds).toBe(SpecArena.HoldMax)
⇥⇥⇥⇥⇥table.insert(later, fn)
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect(#later).toBe(1)
⇥⇥⇥later[1]()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).toBeNil()
⇥⇥⇥folder:Destroy()
⇥⇥end)

⇥⇥t.it("a copy saved with holds but no hold time (before this rule) is taken over; a hand-installed copy stays", function()
⇥⇥⇥local folder = scratch()
⇥⇥⇥local function never(_seconds: number, _fn: () -> ()) end
⇥⇥⇥local saved = SpecArena.Make()
⇥⇥⇥saved:SetAttribute("SpecHolds", 3)
⇥⇥⇥saved.Parent = folder
⇥⇥⇥SpecArena.Hold({ Folder = folder, Delay = never })()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).toBeNil()
⇥⇥⇥local byHand = SpecArena.Make() -- Build: no SpecHolds
⇥⇥⇥byHand.Parent = folder
⇥⇥⇥SpecArena.Hold({ Folder = folder, Delay = never })()
⇥⇥⇥t.expect(folder:FindFirstChild("SpecArena")).toBe(byHand)
⇥⇥⇥folder:Destroy()
⇥⇥end)
⇥end)
end
