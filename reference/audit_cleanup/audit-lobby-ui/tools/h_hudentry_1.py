# client_ui_meta#28 (the HudEntry part), AdminDashboardController.HudEntry: the lobby and match screens are looked up as
# PlayerGui's direct children first (a recursive search of the whole PlayerGui ran twice a second for admins).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry"
HUNKS = [
    (
        """    local lobby = playerGui:FindFirstChild("LobbyScreen", true)""",
        """    -- (2026-11-12, audit client_ui_meta#28) a direct child first: the recursive search walked all of PlayerGui each time
    local lobby = playerGui:FindFirstChild("LobbyScreen") or playerGui:FindFirstChild("LobbyScreen", true)""",
    ),
    (
        """    local hud = playerGui:FindFirstChild("GameplayHUDScreen", true)""",
        """    local hud = playerGui:FindFirstChild("GameplayHUDScreen") or playerGui:FindFirstChild("GameplayHUDScreen", true) -- (meta#28)""",
    ),
]
