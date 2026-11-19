# Modular (2026-11-13, client_ui_lobby#46), LobbyController.WeaponsFinalModel: the ability card's KEY row reads the
# Special's key from Shared.Input.KeyBinds (its default binding, "X" today; the GameplayNewInput rollback's F / Q follows
# it) instead of a copy.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalModel"
HUNKS = [
    (
        """Model.AbilityKey = "X" -- (D21) Shared/Input/KeyBinds: the Special is X
""",
        """-- (D21) the Special's key; (2026-11-13, audit Modular client_ui_lobby#46) read from Shared.Input.KeyBinds (the Special's
-- default binding: "X" today), "–" if it can't be read
Model.AbilityKey = (function(): string
    local ok, text = pcall(function(): string
        local KeyBinds = require(game:GetService("ReplicatedStorage").Shared.Input.KeyBinds) :: any
        return KeyBinds.DisplayName(KeyBinds.ById.Special.Default[1])
    end)
    return if ok and type(text) == "string" and text ~= "" then text else "–"
end)()
""",
    ),
]
