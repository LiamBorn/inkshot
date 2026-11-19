# client_ui_lobby#24: WeaponsScreenFinal drops skin cards that leave the grid (their 3-D picture, frame and wire
# connections) instead of keeping every skin list's cards hidden until Destroy.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal"
HUNKS = [
    (
        """    local wireCard: (c: Card) -> ()
""",
        """    local wireCard: (c: Card) -> ()
    local dropCard: (key: string, c: Card) -> () -- (audit client_ui_lobby#24) defined with wireCard
""",
    ),
    (
        """        for _, c in cards do
            if not keep[c] then
                c.Frame.Parent = nil
            end
        end
        cards = newCards""",
        """        for _, c in cards do
            if not keep[c] then
                c.Frame.Parent = nil
            end
        end
        -- (2026-11-12, audit client_ui_lobby#24) skin cards no longer in the grid go (opening SKINS on 20 guns used to
        -- keep ~200 hidden cards, each with its own 3-D picture, until Destroy); gun cards stay cached as before
        for key, c in cardCache do
            if not keep[c] and string.sub(key, 1, 5) == "skin:" then
                dropCard(key, c)
            end
        end
        cards = newCards""",
    ),
    (
        """    wireCard = function(c: Card)
        if c.Wired then
            return
        end
        c.Wired = true
        wire(c.Frame, function()""",
        """    -- (2026-11-12, audit client_ui_lobby#24) a dropped card: its wire's connections, its 3-D picture and its frame
    dropCard = function(key: string, c: Card)
        cardCache[key] = nil
        local w = c.Wire
        if w ~= nil then
            for _, conn in w.Connections do
                conn:Disconnect()
            end
            local at = table.find(wires, w)
            if at ~= nil then
                table.remove(wires, at)
            end
        end
        if c.Picture ~= nil then
            safe(function()
                c.Picture:Destroy()
            end)
        end
        c.Frame:Destroy()
    end
    wireCard = function(c: Card)
        if c.Wired then
            return
        end
        c.Wired = true
        c.Wire = wire(c.Frame, function()""",
    ),
]
