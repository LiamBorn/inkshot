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
