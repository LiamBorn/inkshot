-- shared#29 (Low): "ActiveMap" hard-coded (Types.Keys owns it); splatReach copied TurfGrid's footprint reach formula
return "ReplicatedStorage.Shared.Maps.BaseFields", 272630489, {
{ [==[local BaseFieldConfig = require(script.Parent.Parent.Config.BaseFieldConfig)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
]==], [==[local BaseFieldConfig = require(script.Parent.Parent.Config.BaseFieldConfig)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
local Keys = require(script.Parent.Parent.Types.Keys)
local TurfGrid = require(script.Parent.Parent.Paint.TurfGrid)
]==] },
{ [==[local ACTIVE_MAP = "ActiveMap" -- Keys.Instances.ActiveMap]==], [==[local ACTIVE_MAP = Keys.Instances.ActiveMap -- (audit 2026-11-12, shared#29) was a copy of the name]==] },
{ [==[function BaseFields.splatReach(spec: SplatLike): number
    local radius = spec.Radius
    local reach: number
    if spec.Shape == "Stripe" then
        local length = spec.Length
        local halfLength = if type(length) == "number" then length * 0.5 else PaintConfig.StripeHalfLength * radius
        local halfWidth = PaintConfig.StripeHalfWidth * radius
        reach = math.sqrt(halfLength * halfLength + halfWidth * halfWidth)
            + (PaintConfig.StripeCorner + PaintConfig.StripeExtentMargin) * radius
    else
        reach = radius * (1 + math.max(0, spec.Stretch or 0)) * PaintConfig.WobbleClip
    end
    reach = math.max(reach, radius) + 0.01
    return math.sqrt(reach * reach + radius * radius) + CLIP_MARGIN
end]==], [==[function BaseFields.splatReach(spec: SplatLike): number
    local radius = spec.Radius
    -- (audit 2026-11-12, shared#29) the footprint reach is TurfGrid's own formula (it was a copy here)
    local stripe = spec.Shape == "Stripe"
    local length = spec.Length
    local reach = TurfGrid.Reach(
        radius,
        stripe,
        if stripe and type(length) == "number" then length else nil,
        if stripe then 0 else math.max(0, spec.Stretch or 0)
    )
    return math.sqrt(reach * reach + radius * radius) + CLIP_MARGIN
end]==] },
}
