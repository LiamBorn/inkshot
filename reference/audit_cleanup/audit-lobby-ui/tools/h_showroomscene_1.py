# client_ui_lobby#28 (part): Showroom.Scene's lighting restore compares numbers and colours within a tolerance (Lighting
# stores float32: a preset of 2.2 reads back 2.2000000476837 and the exact compare skipped the restore). The Range.Scene
# copy already does this (Scene.Tolerance 1e-4).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Scene"
HUNKS = [
    (
        """function Scene.restorePlan(snapshot: Snapshot, preset: Preset, current: { [string]: any }): { [string]: any }
    local plan: { [string]: any } = {}
    for key, value in snapshot do
        if current[key] == preset[key] then
            plan[key] = value
        end
    end
    return plan
end""",
        """function Scene.restorePlan(snapshot: Snapshot, preset: Preset, current: { [string]: any }): { [string]: any }
    -- (2026-11-12, audit client_ui_lobby#28) numbers and colours within Scene.Tolerance (Lighting stores float32; the
    -- Range.Scene copy compares the same way)
    local function same(a: any, b: any): boolean
        if type(a) == "number" and type(b) == "number" then
            return math.abs(a - b) <= Scene.Tolerance * math.max(1, math.abs(b))
        elseif typeof(a) == "Color3" and typeof(b) == "Color3" then
            return math.abs(a.R - b.R) <= Scene.Tolerance and math.abs(a.G - b.G) <= Scene.Tolerance and math.abs(a.B - b.B) <= Scene.Tolerance
        end
        return a == b
    end
    local plan: { [string]: any } = {}
    for key, value in snapshot do
        if same(current[key], preset[key]) then
            plan[key] = value
        end
    end
    return plan
end""",
    ),
    (
        """Scene.AimMargin = 1 -- studs the aim point stays inside the back wall's border""",
        """Scene.AimMargin = 1 -- studs the aim point stays inside the back wall's border
Scene.Tolerance = 1e-4 -- (audit client_ui_lobby#28) restorePlan's float32 compare (as Range.Scene)""",
    ),
]
