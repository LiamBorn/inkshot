-- audit-gameplay Round 4: MODULAR.md view-gun dedupe (unblocked 11-13 12:5xZ): MathUtil.clampVector (one copy) and
-- ViewFeel.breath (the breathing figure eight, exported once; ViewGun reads it). Bit-identical drafts from 11-12 on the
-- same live befores. DRY = true: dry run of all three; false: write all three (each pinned to its after).
local DRY = true
local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local results = {}
do
	local p, before, hunks = (function()
-- Modular (view-gun feel code in two files): ViewGun and ViewFeel each had the same per-axis vector clamp (additive here)
return "ReplicatedStorage.Shared.Utilities.MathUtil", 1205170446, {
{ [==[function MathUtil.clamp(x: number, min: number, max: number): number
    if x < min then
        return min
    elseif x > max then
        return max
    end
    return x
end
]==], [==[function MathUtil.clamp(x: number, min: number, max: number): number
    if x < min then
        return min
    elseif x > max then
        return max
    end
    return x
end

-- (audit 2026-11-12, Modular) Each component of `v` clamped to [-limit, limit] (math.clamp per axis; ViewGun and
-- ViewFeel had a copy each).
function MathUtil.clampVector(v: Vector3, limit: Vector3): Vector3
    return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end
]==] },
}
	end)()
	local r = edit(p, before, hunks, { DryRun = DRY, Expect = 1629719359 })
	table.insert(results, r)
	if string.sub(r, 1, 2) ~= "OK" and string.sub(r, 1, 3) ~= "DRY" then return table.concat(results, "\n") end
end
do
	local p, before, hunks = (function()
-- Modular (view-gun feel code in two files; HOT: first-person polish's file, weapon inspect's OK): the vector clamp ->
-- MathUtil.clampVector; the breathing figure eight exported once (ViewFeel.breath) for ViewGun to read too
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewFeel", 604165972, {
{ [==[local function clampVector(v: Vector3, limit: Vector3): Vector3
    return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end]==], [==[local clampVector = MathUtil.clampVector -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/MathUtil]==] },
{ [==[function ViewFeel.step(state: State, input: Input): Output]==], [==[-- (audit 2026-11-12, Modular) The breathing figure eight at phase `w` (radians) of a Breath block (Amount, Roll) scaled
-- by `k`: the offset (camera space, studs) and the roll (radians). ViewGun reads it too (it had its own copy).
function ViewFeel.breath(w: number, breath: any, k: number): (Vector3, number)
    return Vector3.new(math.sin(w) * breath.Amount.X, math.sin(2 * w) * breath.Amount.Y, 0) * k,
        math.rad(math.sin(w) * breath.Roll * k)
end

function ViewFeel.step(state: State, input: Input): Output]==] },
{ [==[        local w = TAU * BREATH.Hz * state.Breath
        offset += Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idle
        turn *= CFrame.fromOrientation(0, 0, math.rad(math.sin(w) * BREATH.Roll * idle))]==], [==[        local breathOffset, breathRoll = ViewFeel.breath(TAU * BREATH.Hz * state.Breath, BREATH, idle)
        offset += breathOffset
        turn *= CFrame.fromOrientation(0, 0, breathRoll)]==] },
}
	end)()
	local r = edit(p, before, hunks, { DryRun = DRY, Expect = 869582038 })
	table.insert(results, r)
	if string.sub(r, 1, 2) ~= "OK" and string.sub(r, 1, 3) ~= "DRY" then return table.concat(results, "\n") end
end
do
	local p, before, hunks = (function()
-- Modular (view-gun feel code in two files; HOT: CVC child, weapon inspect's OK): the vector clamp -> MathUtil.clampVector;
-- the breathing figure eight -> ViewFeel.breath (the same formula, each with its own Breath numbers)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun", 408995289, {
{ [==[local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
]==], [==[local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local ViewFeel = require(script.Parent.ViewFeel) -- (audit 2026-11-12, Modular) the breathing figure eight
]==] },
{ [==[local function clampVector(v: Vector3, limit: Vector3): Vector3
    return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end]==], [==[local clampVector = MathUtil.clampVector -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/MathUtil]==] },
{ [==[    local w = TAU * BREATH.Hz * state.Breath
    local breathOffset = Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idleK
    local breathRoll = math.rad(math.sin(w) * BREATH.Roll * idleK)]==], [==[    local breathOffset, breathRoll = ViewFeel.breath(TAU * BREATH.Hz * state.Breath, BREATH, idleK)]==] },
}
	end)()
	local r = edit(p, before, hunks, { DryRun = DRY, Expect = 1732764681 })
	table.insert(results, r)
	if string.sub(r, 1, 2) ~= "OK" and string.sub(r, 1, 3) ~= "DRY" then return table.concat(results, "\n") end
end
return table.concat(results, "\n")
