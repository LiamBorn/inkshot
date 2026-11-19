# client_gameplay#48 (Low): ProjectileRenderer's graphics-tier lookup still falls back to Medium, but a failed lookup
# (FXController.Quality missing, or the lookup erroring) is logged once instead of silently. Same tier as before.
C = 'StarterPlayer.StarterPlayerScripts.Client.'
EDITS = [
    (C + 'Rendering.ProjectileRenderer', [
        ('''-- (shot VFX) the client's graphics tier, FXController's rules (GraphicsQuality setting + Roblox level); the
-- units are read on demand (no Loader dependency: this renderer stays a leaf)
local function graphicsTier(): string
''', '''-- (shot VFX) the client's graphics tier, FXController's rules (GraphicsQuality setting + Roblox level); the
-- units are read on demand (no Loader dependency: this renderer stays a leaf)
local warnedTier = false -- (audit 2026-11-13, Round 5, client_gameplay#48) a failed lookup is logged once
local function graphicsTier(): string
'''),
        ('''<T><T>if qualityModule == nil then
<T><T><T>return "Medium"
<T><T>end
<T><T>local Quality = require(qualityModule :: ModuleScript) :: any
''', '''<T><T>if qualityModule == nil then
<T><T><T>error("FXController.Quality not found", 0) -- (cg#48) Medium, logged once below
<T><T>end
<T><T>local Quality = require(qualityModule :: ModuleScript) :: any
'''),
        ('''<T><T>return resolved
<T>end)
<T>return if ok and type(tier) == "string" then tier else "Medium"
end
''', '''<T><T>return resolved
<T>end)
<T>if ok and type(tier) == "string" then
<T><T>return tier
<T>end
<T>if not warnedTier then
<T><T>warnedTier = true
<T><T>log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
<T>end
<T>return "Medium"
end
'''),
    ]),
]
