# client_ui_lobby#1 (High): invite cards keep their own click connection and fade value; both go with the card.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyScreen"
HUNKS = [
    (
        """    -- UiFx's Activated covers clicks, taps, pad A and the touch hit areas; a plain Activated without the kit
    local function onActivate(button: GuiButton, fn: () -> ())
        local handle = (UiFx :: any).Button(button)
        if handle ~= nil and handle.Activated ~= nil then
            table.insert(self.Connections, handle.Activated:Connect(fn))
        else
            connect(button.Activated, fn)
        end
    end""",
        """    -- UiFx's Activated covers clicks, taps, pad A and the touch hit areas; a plain Activated without the kit
    -- (audit client_ui_lobby#1) `into`: where the connection is kept (a card keeps its own and lets it go with the card)
    local function onActivate(button: GuiButton, fn: () -> (), into: { any }?)
        local list = into or self.Connections
        local handle = (UiFx :: any).Button(button)
        if handle ~= nil and handle.Activated ~= nil then
            table.insert(list, handle.Activated:Connect(fn))
        else
            table.insert(list, button.Activated:Connect(fn))
        end
    end""",
    ),
    (
        """        inst.Parent = grid
        table.insert(self.Created, inst)
        local card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any }""",
        """        inst.Parent = grid
        -- (audit client_ui_lobby#1) not in self.Created: the card keeps its own connections and releaseCard lets them
        -- go with the card (every old card and its click used to stay referenced until a re-bind)
        local card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any, Connections = {} }""",
    ),
    (
        """                pop(inst, 0.97, 0.2)
                actions.GameInvite(card.UserId)
            end
        end)
        card.Fade = fader(inst)
        return card
    end""",
        """                pop(inst, 0.97, 0.2)
                actions.GameInvite(card.UserId)
            end
        end, card.Connections)
        card.Fade = fader(inst)
        return card
    end
    -- (audit client_ui_lobby#1) a card's click, its fade value and the card itself go together
    local function releaseCard(card: any)
        for _, c in card.Connections do
            c:Disconnect()
        end
        table.clear(card.Connections)
        if card.Fade ~= nil then
            card.Fade.Value:Destroy()
        end
        card.Inst:Destroy()
    end""",
    ),
    (
        """                self.Cards[uid] = nil
                local inst = card.Inst
                tween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })
                task.delay(0.12, function() inst:Destroy() end)""",
        """                self.Cards[uid] = nil
                tween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })
                task.delay(0.12, releaseCard, card)""",
    ),
    (
        """            self.Cards[uid] = nil
            local inst = card.Inst
            tween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })
            task.delay(0.1, function() inst:Destroy() end)""",
        """            self.Cards[uid] = nil
            tween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })
            task.delay(0.1, releaseCard, card)""",
    ),
    (
        """    function self:Destroy()
        for _, c in self.Connections do c:Disconnect() end
        for _, inst in self.Created do inst:Destroy() end""",
        """    function self:Destroy()
        for _, c in self.Connections do c:Disconnect() end
        for _, card in self.Cards do releaseCard(card) end
        for _, inst in self.Created do inst:Destroy() end""",
    ),
]
