# LobbyController.GiftPicker (Shop v2 peer file): #16 a search's answer is dropped when a newer search (or a close)
# took over (a slow "alice" could select alice after a search for "bob"); #17 closing the panel no longer clears a send
# in flight, and reopening keeps it for up to SendHold s (one gift at a time); #18 the rows' click connections are kept
# apart and let go at each refill (they piled up in `connections` until Destroy).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.GiftPicker"
HUNKS = [
    (
        """GiftPicker.DefaultGiftImage = "rbxassetid://78677599692313" -- the card's gift icon (Figma ChestSingle GiftBtn)
""",
        """GiftPicker.DefaultGiftImage = "rbxassetid://78677599692313" -- the card's gift icon (Figma ChestSingle GiftBtn)
-- (2026-11-12, audit client_ui_lobby#17) s a send in flight survives a close and reopen (one gift at a time)
GiftPicker.SendHold = 30
""",
    ),
    (
        """    local sending: { UserId: number, Name: string }? = nil""",
        """    local sending: { UserId: number, Name: string, At: number? }? = nil""",
    ),
    (
        """    local connections: { RBXScriptConnection | any } = {}
    local self = {} :: Picker""",
        """    local connections: { RBXScriptConnection | any } = {}
    local rowConnections: { RBXScriptConnection | any } = {} -- (audit client_ui_lobby#18) the rows' clicks, per refill
    local searchToken = 0 -- (audit client_ui_lobby#16) the newest search; older answers are dropped
    local self = {} :: Picker""",
    ),
    (
        """        local handle = UiFx.Button(b, { HoverScale = 1.02, PressScale = 0.98 })
        table.insert(connections, handle.Activated:Connect(function()
            self:Select(row.UserId)
        end))""",
        """        local handle = UiFx.Button(b, { HoverScale = 1.02, PressScale = 0.98 })
        table.insert(rowConnections, handle.Activated:Connect(function()
            self:Select(row.UserId)
        end))""",
    ),
    (
        """    local function fillRows(stagger: boolean)
        for _, b in rowButtons do
            b:Destroy()
        end""",
        """    local function fillRows(stagger: boolean)
        -- (2026-11-12, audit client_ui_lobby#18) the old rows' clicks go with them (they stayed until Destroy)
        for _, connection in rowConnections do
            connection:Disconnect()
        end
        table.clear(rowConnections)
        for _, b in rowButtons do
            b:Destroy()
        end""",
    ),
    (
        """            sending = { UserId = row.UserId, Name = row.Name }
            paintSend()""",
        """            sending = { UserId = row.UserId, Name = row.Name, At = os.clock() }
            paintSend()""",
    ),
    (
        """        build(host)
        open = true
        sending = nil
        local r = root :: Frame""",
        """        build(host)
        open = true
        -- (2026-11-12, audit client_ui_lobby#17) a send still in flight stays (one gift at a time) unless it is older than
        -- SendHold s (a purchase answer that never came)
        if sending ~= nil and os.clock() - ((sending :: any).At or -math.huge) > GiftPicker.SendHold then
            sending = nil
        end
        local r = root :: Frame""",
    ),
    (
        """        open = false
        sending = nil
        token += 1
        local mine = token""",
        """        open = false -- (audit client_ui_lobby#17) a send in flight stays: its answer (Result) ends it
        token += 1
        local mine = token""",
    ),
    (
        """        setStatus("Looking for @" .. name .. "...", nil)
        local lookUp = options.LookUp or defaultLookUp
        local userId, exact = lookUp(name)
        if not open then
            return false
        end""",
        """        searchToken += 1
        local mine = searchToken
        setStatus("Looking for @" .. name .. "...", nil)
        local lookUp = options.LookUp or defaultLookUp
        local userId, exact = lookUp(name)
        -- (2026-11-12, audit client_ui_lobby#16) a newer search (or a close) took over: this answer is dropped (a slow
        -- answer for "alice" used to select alice after a search for "bob": a paid gift's recipient)
        if not open or mine ~= searchToken then
            return false
        end""",
    ),
    (
        """    function self.Destroy(_self: Picker)
        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)""",
        """    function self.Destroy(_self: Picker)
        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)
        for _, connection in rowConnections do
            connection:Disconnect()
        end
        table.clear(rowConnections)""",
    ),
]
