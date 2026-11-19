# client_gameplay#8 (Medium), behind a switch: ONE meaning of "Auto" graphics quality. Switch `SharedAuto` on
# FXController.Quality (unset = off = today's: FX and shots use the Roblox level else Medium, puppets Medium, paint
# by touch / desktop, diagnostics report "Auto"). On: the player's Roblox graphics level when they set one, else the
# screen (GuiService.ViewportDisplaySize: Small -> Low, Medium -> Medium, Large -> High) for the FX, the shots, the
# puppets' LOD and the paint; the diagnostics report the tier in use (in their GraphicsQuality field: a new field
# would need AnalyticsService's schema). The map / minimap have no per-tier work: unchanged (note). Off = every
# caller gets nil from the new helpers and keeps its own rule, so today's tiers are unchanged.
C = 'StarterPlayer.StarterPlayerScripts.Client.'
Q = C + 'Controllers.FXController.Quality'
EDITS = [
    (Q, [
        ('''<T>(Low / Medium cap the particles; High = the graphics tier alone).
<T>Owner: Chat 19.
]]
''', '''<T>(Low / Medium cap the particles; High = the graphics tier alone).
<T>(audit 2026-11-13, Round 5, client_gameplay#8) sharedDevice / sharedAuto: one meaning of "Auto" for the FX, the
<T>shots, the puppets, the paint and the diagnostics while the switch SharedAuto (this module's attribute; unset = off)
<T>is on: the Roblox graphics level when the player set one, else the screen size. Off: nil, each keeps its own rule.
<T>Owner: Chat 19.
]]
'''),
        ('''local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
''', '''local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local GuiService = game:GetService("GuiService")
'''),
        ('''-- Tier from the GraphicsQuality setting and the Roblox saved graphics level (nil = Automatic).
function Quality.resolve(setting: any, savedLevel: number?, rules: AutoRules?): Tier
''', '''-- Tier from the GraphicsQuality setting and the Roblox saved graphics level (nil = Automatic). (audit 2026-11-13,
-- client_gameplay#8) `device`: the screen's tier (sharedDevice), used for Automatic instead of AutoQuality.Default.
function Quality.resolve(setting: any, savedLevel: number?, rules: AutoRules?, device: Tier?): Tier
'''),
        ('''<T>local default = auto.Default
<T>if default == "Low" or default == "Medium" or default == "High" then
<T><T>return default
<T>end
<T>return "Medium"
end
''', '''<T>if device == "Low" or device == "Medium" or device == "High" then
<T><T>return device
<T>end
<T>local default = auto.Default
<T>if default == "Low" or default == "Medium" or default == "High" then
<T><T>return default
<T>end
<T>return "Medium"
end

-- (audit 2026-11-13, Round 5, client_gameplay#8) A screen size (Enum.DisplaySize or its name) -> its tier: Small (phones)
-- Low, Medium (tablets) Medium, Large or unknown High.
function Quality.deviceTier(displaySize: any): Tier
<T>local name = if typeof(displaySize) == "EnumItem" then (displaySize :: EnumItem).Name else displaySize
<T>if name == "Small" then
<T><T>return "Low"
<T>elseif name == "Medium" then
<T><T>return "Medium"
<T>end
<T>return "High"
end

-- The screen's tier for "Auto" while the switch SharedAuto is on; nil while it is off (callers keep their own rule).
function Quality.sharedDevice(): Tier?
<T>if script:GetAttribute("SharedAuto") ~= true then
<T><T>return nil
<T>end
<T>local ok, size = pcall(function(): any
<T><T>return GuiService.ViewportDisplaySize
<T>end)
<T>return Quality.deviceTier(if ok then size else nil)
end

-- What "Auto" means on this device while SharedAuto is on (the Roblox level the player set, else the screen); nil off.
function Quality.sharedAuto(): Tier?
<T>local device = Quality.sharedDevice()
<T>if device == nil then
<T><T>return nil
<T>end
<T>local saved: number? = nil
<T>pcall(function()
<T><T>saved = Quality.levelFromSaved(UserSettings():GetService("UserGameSettings").SavedQualityLevel)
<T>end)
<T>return Quality.resolve("Auto", saved, nil, device)
end
'''),
    ]),
    (C + 'Controllers.FXController', [
        ('''<T>tier = tierOverride or Quality.resolve(if ok then value else "Auto", saved)
''', '''<T>tier = tierOverride or Quality.resolve(if ok then value else "Auto", saved, nil, Quality.sharedDevice()) -- (cg#8) nil = off
'''),
    ]),
    (C + 'Rendering.ProjectileRenderer', [
        ('''<T><T>local resolved = Quality.resolve(setting, saved)
''', '''<T><T>-- (audit 2026-11-13, client_gameplay#8) the screen's tier for Automatic while SharedAuto is on (nil = off)
<T><T>local device = if type(Quality.sharedDevice) == "function" then Quality.sharedDevice() else nil
<T><T>local resolved = Quality.resolve(setting, saved, nil, device)
'''),
    ]),
    (C + 'Controllers.CharacterVisualController', [
        ('''local SettingsController = require(script.Parent.SettingsController)

type Puppet = Puppet.Puppet
''', '''local SettingsController = require(script.Parent.SettingsController)
local FxQuality = require(script.Parent.FXController.Quality) -- (audit 2026-11-13, cg#8) the shared "Auto" (pure)

type Puppet = Puppet.Puppet
'''),
        ('''<T>local level = if value == "Auto" then "Medium" else value
''', '''<T>-- (audit 2026-11-13, Round 5, client_gameplay#8) "Auto" = the shared tier while SharedAuto is on (else Medium)
<T>local level = if value == "Auto" then (FxQuality.sharedAuto() or "Medium") else value
'''),
    ]),
    (C + 'Rendering.PaintRenderer', [
        ('''-- "Low" / "Medium" / "High" as set; "Auto" (or anything unknown) by device.
local function resolveQuality(setting: any): QualityName
<T>if setting == "Low" or setting == "Medium" or setting == "High" then
<T><T>return setting
<T>end
<T>return deviceQuality()
end
''', '''-- (audit 2026-11-13, Round 5, client_gameplay#8) FXController.Quality's shared "Auto" while its switch SharedAuto is on;
-- nil while it is off (or the module is missing): read on demand, this renderer stays a leaf
local function sharedAuto(): QualityName?
<T>local ok, tier = pcall(function(): any
<T><T>local controllers = script.Parent.Parent:FindFirstChild("Controllers")
<T><T>local fx = controllers and controllers:FindFirstChild("FXController")
<T><T>local module = fx and fx:FindFirstChild("Quality")
<T><T>return if module ~= nil then (require(module :: ModuleScript) :: any).sharedAuto() else nil
<T>end)
<T>return if ok and (tier == "Low" or tier == "Medium" or tier == "High") then tier else nil
end

-- "Low" / "Medium" / "High" as set; "Auto" (or anything unknown) by device.
local function resolveQuality(setting: any): QualityName
<T>if setting == "Low" or setting == "Medium" or setting == "High" then
<T><T>return setting
<T>end
<T>return sharedAuto() or deviceQuality()
end
'''),
    ]),
    (C + 'Controllers.DiagnosticsController', [
        ('''local SettingsController = require(script.Parent.SettingsController)
''', '''local SettingsController = require(script.Parent.SettingsController)
local FxQuality = require(script.Parent.FXController.Quality) -- (audit 2026-11-13, cg#8) the shared "Auto" (pure)
'''),
        ('''<T>local quality = SettingsController:GetValue("GraphicsQuality")
''', '''<T>local quality = SettingsController:GetValue("GraphicsQuality")
<T>if quality == "Auto" then
<T><T>quality = FxQuality.sharedAuto() or quality -- (audit 2026-11-13, cg#8) the tier in use while SharedAuto is on
<T>end
'''),
    ]),
]
