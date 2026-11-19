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
