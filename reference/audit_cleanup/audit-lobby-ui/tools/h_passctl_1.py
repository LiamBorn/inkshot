# client_ui_meta#26, PassController: with Missions bound (and the Minimal style off) the older quests panel's Screen frame
# is hidden too (only SoonMinimal.bind hid it, so both designs could draw on top of each other).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController"
HUNKS = [
    (
        """    if missions ~= nil then
        local missionsBound: Bound = {""",
        """    if missions ~= nil then
        -- (2026-11-12, audit client_ui_meta#26) the older quests panel (Screen) never draws under Missions (Missions'
        -- root is the gui's Missions frame, beside it)
        if screen ~= gui and screen:IsA("GuiObject") then
            (screen :: GuiObject).Visible = false
        end
        local missionsBound: Bound = {""",
    ),
]
