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
