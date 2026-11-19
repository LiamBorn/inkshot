-- path: ServerStorage.DevTools.MapBuilders.SpecArena
-- High #6 (audit fix 10): a run that never releases (its thread died) no longer keeps the arena in the saved place.
return {
	{ [==[⇥    release removes it. A copy installed by hand (Build, no SpecHolds) is never removed by a release.]==], [==[⇥    release removes it. A copy installed by hand (Build, no SpecHolds) is never removed by a release.
⇥    (audit 2026-11-12, fix 10) A run whose thread dies never releases, and its count used to keep the arena (and the
⇥    map vote's "SpecArena: Free For All") in the saved place for good: every hold now also releases itself HoldMax s
⇥    later, and a Hold that finds holds older than HoldMax (or of unknown age) treats them as dead. Hold(options?) takes
⇥    { Folder, Now, Delay } for specs (default ServerStorage.Maps, os.time, task.delay).]==] },
	{ [==[local HOLDS = "SpecHolds"]==], [==[local HOLDS = "SpecHolds"
local HELD_AT = "SpecHeldAt" -- (audit 2026-11-12, fix 10) when the newest hold was taken (unix seconds)
SpecArena.HoldMax = 1800 -- (audit 2026-11-12, fix 10) s a hold lives at most (a full suite takes about 6 minutes)

export type HoldOptions = {
⇥Folder: Instance?, -- where the arena lives (default ServerStorage.Maps)
⇥Now: (() -> number)?, -- unix seconds (default os.time)
⇥Delay: ((seconds: number, fn: () -> ()) -> ())?, -- default task.delay
}]==] },
	{ [==[function SpecArena.Hold(): () -> ()
⇥local maps = mapsFolder(true) :: Instance
⇥local model = maps:FindFirstChild(MAP_ID)
⇥if model ~= nil and model:GetAttribute(HOLDS) == nil then
⇥⇥return function() end
⇥end
⇥if model == nil then]==], [==[function SpecArena.Hold(options: HoldOptions?): () -> ()
⇥local opts: HoldOptions = options or {}
⇥local now = opts.Now or os.time
⇥local maps = opts.Folder or (mapsFolder(true) :: Instance)
⇥local model = maps:FindFirstChild(MAP_ID)
⇥if model ~= nil and model:GetAttribute(HOLDS) == nil then
⇥⇥return function() end
⇥end
⇥if model ~= nil then
⇥⇥-- (audit 2026-11-12, fix 10) holds older than HoldMax, or of unknown age (a copy saved before this rule), belong to
⇥⇥-- runs that never released: they no longer count
⇥⇥local heldAt = tonumber(model:GetAttribute(HELD_AT))
⇥⇥if heldAt == nil or now() - heldAt > SpecArena.HoldMax then
⇥⇥⇥model:SetAttribute(HOLDS, 0)
⇥⇥end
⇥end
⇥if model == nil then]==] },
	{ [==[⇥held:SetAttribute(HOLDS, (tonumber(held:GetAttribute(HOLDS)) or 0) + 1)
⇥local released = false
⇥return function()
⇥⇥if released then]==], [==[⇥held:SetAttribute(HOLDS, (tonumber(held:GetAttribute(HOLDS)) or 0) + 1)
⇥held:SetAttribute(HELD_AT, now())
⇥local released = false
⇥local function release()
⇥⇥if released then]==] },
	{ [==[⇥⇥⇥held:SetAttribute(HOLDS, holds)
⇥⇥end
⇥end
end]==], [==[⇥⇥⇥held:SetAttribute(HOLDS, holds)
⇥⇥end
⇥end
⇥-- (audit 2026-11-12, fix 10) a run whose thread dies never calls release: this does, HoldMax later (a no-op after a
⇥-- normal release)
⇥local delay = opts.Delay
⇥if delay ~= nil then
⇥⇥delay(SpecArena.HoldMax, release)
⇥else
⇥⇥task.delay(SpecArena.HoldMax, release)
⇥end
⇥return release
end]==] },
}
