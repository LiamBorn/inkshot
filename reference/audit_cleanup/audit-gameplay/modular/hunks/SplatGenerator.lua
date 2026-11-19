-- client_gameplay#65 (Low, the config part): the smear's behind factor 0.25 was typed three times; PaintConfig owns it
-- (SmearBehindFactor, which TurfGrid reads for the gameplay grid, so the drawn blob and the grid stay one rule)
return "StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer.SplatGenerator", 1593318273, {
{ [==[local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)
]==], [==[local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)

-- (audit 2026-11-12, client_gameplay#65) a smeared blob reaches 1 + BEHIND * stretch behind its centre: the grid's rule
local BEHIND = PaintConfig.SmearBehindFactor
]==] },
{ [==[    local delta = along * ((if along > 0 then 1 + sa else 1 + 0.25 * sa) - 1)]==], [==[    local delta = along * ((if along > 0 then 1 + sa else 1 + BEHIND * sa) - 1)]==] },
{ [==[        local s = if side > 0 then 1 + params.Stretch else 1 + 0.25 * params.Stretch]==], [==[        local s = if side > 0 then 1 + params.Stretch else 1 + BEHIND * params.Stretch]==] },
{ [==[        InvBehind = 1 / (1 + 0.25 * params.Stretch),]==], [==[        InvBehind = 1 / (1 + BEHIND * params.Stretch),]==] },
}
