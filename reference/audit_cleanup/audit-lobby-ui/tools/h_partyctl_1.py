# PartyController: #14 one Roblox invite per friend per GameInviteSpacing s, #21 one PartyBlur, #22 friends refresh
# while shown + join / leave refresh, #41 display names escaped inside RichText news.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController"
HUNKS = [
    (
        """PartyController.FriendsEvery = 30 -- s between GetFriendsOnline refreshes while the screen is shown
""",
        """PartyController.FriendsEvery = 30 -- s between GetFriendsOnline refreshes while the screen is shown
PartyController.GameInviteSpacing = 5 -- (2026-11-12, audit client_ui_lobby#14) s between two Roblox invites to one friend
""",
    ),
    (
        """local friendsAt = -1e9
""",
        """local friendsAt = -1e9
local gameInvitedAt: { [number]: number } = {} -- (audit client_ui_lobby#14) friend -> when their last Roblox invite went
""",
    ),
    (
        """                news(string.format('<font color="#49F365">%s</font> joined your party', name))""",
        """                news(string.format('<font color="#49F365">%s</font> joined your party', PartyToast.escape(name)))""",
    ),
    (
        """                news(string.format("%s left the party", name))""",
        """                news(string.format("%s left the party", PartyToast.escape(name)))""",
    ),
    (
        """        news(string.format('You joined <font color="#49F365">%s</font>\\'s party', if leader then leader.Name else "a"))""",
        """        news(string.format('You joined <font color="#49F365">%s</font>\\'s party', PartyToast.escape(if leader then leader.Name else "a")))""",
    ),
    (
        """function PartyController:GameInvite(userId: number)
    task.spawn(function()""",
        """function PartyController:GameInvite(userId: number)
    -- (2026-11-12, audit client_ui_lobby#14) one Roblox invite per friend per GameInviteSpacing s: each click used to fire
    -- the remote, ask CanSendGameInviteAsync and open another prompt
    local t = now()
    if t - (gameInvitedAt[userId] or -math.huge) < PartyController.GameInviteSpacing then
        return
    end
    gameInvitedAt[userId] = t
    task.spawn(function()""",
    ),
    (
        """local startBody: () -> ()
function PartyController:Start()""",
        """-- (2026-11-12, audit client_ui_lobby#21) the one PartyBlur: Shown reuses it (a second Shown in a row used to add another
-- that Hidden never removed, leaving the lobby blurred for the session)
local function partyBlur(): BlurEffect
    local lighting = game:GetService("Lighting")
    local blur = lighting:FindFirstChild("PartyBlur")
    if blur ~= nil and blur:IsA("BlurEffect") then
        return blur
    end
    local made = Instance.new("BlurEffect")
    made.Name = "PartyBlur"
    made.Size = 0
    made.Parent = lighting
    return made
end

local startBody: () -> ()
function PartyController:Start()""",
    ),
    (
        """        local blur = Instance.new("BlurEffect")
        blur.Name = "PartyBlur"
        blur.Size = 0
        blur.Parent = game:GetService("Lighting")
        local size = tonumber(boundGui and boundGui:GetAttribute("Blur")) or 12""",
        """        local blur = partyBlur() -- (audit client_ui_lobby#21)
        local size = tonumber(boundGui and boundGui:GetAttribute("Blur")) or 12""",
    ),
    (
        """            game:GetService("TweenService"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = 0 }):Play()
            task.delay(0.2, function() blur:Destroy() end)""",
        """            game:GetService("TweenService"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = 0 }):Play()
            -- (audit client_ui_lobby#21) every PartyBlur goes, unless the screen came back meanwhile (it reuses the blur)
            task.delay(0.2, function()
                if shown then return end
                for _, b in game:GetService("Lighting"):GetChildren() do
                    if b.Name == "PartyBlur" and b:IsA("BlurEffect") then b:Destroy() end
                end
            end)""",
    ),
    (
        """            if searching() ~= (state.Searching == true) then PartyController.Refresh() end
            screenBinder:Step(now())
        end
        stepToast()
    end)
    refreshFriends(true)
end""",
        """            if searching() ~= (state.Searching == true) then PartyController.Refresh() end
            refreshFriends() -- (2026-11-12, audit client_ui_lobby#22) every FriendsEvery s while shown (it only ran forced)
            screenBinder:Step(now())
        end
        stepToast()
    end)
    -- (2026-11-12, audit client_ui_lobby#22) a player joining or leaving this server changes the ALL list while it is up
    local function playersChanged()
        if shown and screenBinder then
            PartyController.Refresh()
        end
    end
    Players.PlayerAdded:Connect(playersChanged)
    Players.PlayerRemoving:Connect(function()
        task.delay(0.1, playersChanged) -- once the player is out of Players:GetPlayers()
    end)
    refreshFriends(true)
end""",
    ),
]
