-- shared#29 (Low): BaseFields.splatReach copied the footprint reach formula of prepare; one exported formula now
return "ReplicatedStorage.Shared.Paint.TurfGrid", 2234917296, {
{ [==[local function prepare(record: SplatRecord): Prepared]==], [==[--[[
    (audit 2026-11-12, shared#29) How far from its centre a record can claim a cell on a face (the footprint reach):
    the one formula, used by prepare below and by Maps/BaseFields.splatReach. `length` = a Stripe's Length (nil = the
    default), `stretch` = a Round's smear (>= 0; 0 for a Stripe).
]]
function TurfGrid.Reach(radius: number, stripe: boolean, length: number?, stretch: number): number
    local reach
    if stripe then
        local halfLength = if length ~= nil then length * 0.5 else STRIPE_HALF_LENGTH * radius
        local halfWidth = STRIPE_HALF_WIDTH * radius
        reach = sqrt(halfLength * halfLength + halfWidth * halfWidth) + (STRIPE_CORNER + STRIPE_MARGIN) * radius
    else
        reach = radius * (1 + stretch) * WOBBLE_CLIP
    end
    return max(reach, radius) + 0.01
end

local function prepare(record: SplatRecord): Prepared]==] },
{ [==[    local reach
    if stripe then
        local halfLength = if length ~= nil then length * 0.5 else STRIPE_HALF_LENGTH * radius
        local halfWidth = STRIPE_HALF_WIDTH * radius
        reach = sqrt(halfLength * halfLength + halfWidth * halfWidth) + (STRIPE_CORNER + STRIPE_MARGIN) * radius
    else
        reach = radius * (1 + stretch) * WOBBLE_CLIP
    end
    reach = max(reach, radius) + 0.01
]==], [==[    local reach = TurfGrid.Reach(radius, stripe, length, stretch)
]==] },
}
