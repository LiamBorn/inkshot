-- Modular (3+ identical copies of the comma formatter): this module's own copy -> Shared/Utilities/Format.commas
return "ReplicatedStorage.Shared.Missions.MissionsTrack", 577975506, {
{ [==[local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
]==], [==[local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
local Format = require(script.Parent.Parent.Utilities.Format)
]==] },
{ [==[local function commas(n: number): string
    local text = tostring(math.floor(n))
    local sign, digits = string.match(text, "^(%-?)(%d+)$")
    if digits == nil then
        return text
    end
    local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
    if string.sub(out, 1, 1) == "," then
        out = string.sub(out, 2)
    end
    return (sign or "") .. out
end]==], [==[local commas = Format.commas -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/Format]==] },
}
