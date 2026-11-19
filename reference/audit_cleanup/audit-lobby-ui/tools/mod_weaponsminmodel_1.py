# Modular (2026-11-13, client_ui_lobby#46), LobbyController.WeaponsMinModel: the ability card's lock after use and the
# passives' "N of 2" read their configs (SpecialConfig.Lock, PassiveConfig.Slots) instead of copies; same texts today
# ("10 s", "of 2").
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMinModel"
HUNKS = [
    (
        """local LobbyController = script.Parent
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any

local WeaponsMinModel = {}""",
        """local LobbyController = script.Parent
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any
-- (2026-11-13, audit Modular client_ui_lobby#46) the rules these texts tell, from their one owner
local SpecialConfig = require(game:GetService("ReplicatedStorage").Shared.Config.SpecialConfig) :: any
local PassiveConfig = require(game:GetService("ReplicatedStorage").Shared.Config.PassiveConfig) :: any

local WeaponsMinModel = {}""",
    ),
    (
        """-- (W11) abilities lock 10 s after a use (SpecialConfig.Lock; today's card read the 5 s spawn lock)
WeaponsMinModel.AbilityLock = "10 s"
""",
        """-- (W11) abilities lock 10 s after a use (SpecialConfig.Lock; today's card read the 5 s spawn lock); (2026-11-13, audit
-- Modular client_ui_lobby#46) read from SpecialConfig.Lock: UseSeconds, else Seconds (as SpecialService)
WeaponsMinModel.AbilityLock = tostring(if type(SpecialConfig.Lock.UseSeconds) == "number" then SpecialConfig.Lock.UseSeconds else SpecialConfig.Lock.Seconds) .. " s"
""",
    ),
    (
        """        out.Line = if owned then string.format("%d of 2 on %s they unlock with kills", WeaponsMinModel.passiveCount(id, data), DOT)
            else "Buy the " .. name .. " to unlock its passives"
        if phone and owned then
            out.Line = string.format("%d of 2 on", WeaponsMinModel.passiveCount(id, data))
        end""",
        """        -- (2026-11-13, audit Modular client_ui_lobby#46) how many can be on: PassiveConfig.Slots
        out.Line = if owned then string.format("%d of %d on %s they unlock with kills", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots, DOT)
            else "Buy the " .. name .. " to unlock its passives"
        if phone and owned then
            out.Line = string.format("%d of %d on", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots)
        end""",
    ),
]
