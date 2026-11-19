-- shared#29 (Low): three PAINT_API thresholds and the dead-cell probe were copies of PaintConfig's numbers
return "ReplicatedStorage.Shared.Maps.MapConventions", 3079678231, {
{ [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
]==], [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
-- (audit 2026-11-12, shared#29) the paint thresholds below are PaintConfig's (they were copies)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
]==] },
{ [==[        WallMaxNormalY = 0.5, -- |ny| below this is a wall (PAINT_API kinds)
        TurfMinNormalY = 0.7, -- default Scoreable threshold (PAINT_API)
        FloorMinNormalY = 0.96, -- PAINT_API Floor kind]==], [==[        WallMaxNormalY = PaintConfig.SlopeMinNormalY, -- |ny| below this is a wall (PAINT_API kinds; 0.5)
        TurfMinNormalY = PaintConfig.ScoreableMinNormalY, -- default Scoreable threshold (PAINT_API; 0.7)
        FloorMinNormalY = PaintConfig.FloorMinNormalY, -- PAINT_API Floor kind (0.96)]==] },
{ [==[        DeadCellProbe = 0.24,]==], [==[        DeadCellProbe = PaintConfig.DeadCellProbeOffset, -- (0.24)]==] },
}
