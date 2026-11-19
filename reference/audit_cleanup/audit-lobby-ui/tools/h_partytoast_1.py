# PartyToast: #36 no unbounded WaitForChild inside Start; #41 the inviter's name escaped inside RichText (+ PartyToast.escape).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"
HUNKS = [
    (
        """function PartyToast.new(env: any): any""",
        """-- (2026-11-12, audit client_ui_lobby#41) a display name inside RichText markup: & < > and quotes as entities
function PartyToast.escape(text: string): string
    return (string.gsub(text, "[&<>\\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end

function PartyToast.new(env: any): any""",
    ),
    (
        """    gui.Parent = if env.Parent ~= nil then env.Parent else Players.LocalPlayer:WaitForChild("PlayerGui") -- (env.Parent: a spec's holder)""",
        """    -- (env.Parent: a spec's holder) (2026-11-12, audit client_ui_lobby#36) no yield inside the controller's Start: without a
    -- PlayerGui yet, the toast goes in once it exists
    local playerGui = if env.Parent ~= nil then env.Parent else Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if playerGui ~= nil then
        gui.Parent = playerGui
    else
        task.spawn(function()
            local later = Players.LocalPlayer:WaitForChild("PlayerGui")
            pcall(function()
                if gui.Parent == nil then
                    gui.Parent = later
                end
            end)
        end)
    end""",
    ),
    (
        """        who.Text = string.format('%s <font transparency="0.4">invited you!</font>', invite.Name)""",
        """        who.Text = string.format('%s <font transparency="0.4">invited you!</font>', PartyToast.escape(invite.Name))""",
    ),
    (
        """    local lastAnchor = { Right = 0, Top = 0, K = 1 }
    local function anchor(): (number, number, number)
        local cam = workspace.CurrentCamera
        local view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
        local lobby = env.Lobby()
        local players = if lobby then lobby:FindFirstChild("Players", true) else nil""",
        """    local lastAnchor = { Right = 0, Top = 0, K = 1 }
    local playersFrame: Instance? = nil -- (2026-11-12, audit client_ui_lobby#31) the lobby's Players list, found once
    local function anchor(): (number, number, number)
        local cam = workspace.CurrentCamera
        local view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
        local lobby = env.Lobby()
        -- (audit client_ui_lobby#31) a recursive search of the lobby ran every frame while an invite showed
        local players = playersFrame
        if lobby == nil then
            players = nil
        elseif players == nil or not players:IsDescendantOf(lobby) then
            players = lobby:FindFirstChild("Players", true)
            playersFrame = players
        end""",
    ),
]
