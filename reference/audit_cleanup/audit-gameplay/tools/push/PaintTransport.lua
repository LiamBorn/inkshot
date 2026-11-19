local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#12 (Medium): Client() before Net.Client.Init gave a dead transport for good, silently
return "ReplicatedStorage.Shared.Paint.PaintTransport", 3117996202, {
{ [==[    `Available` is false when Net has not been initialised in this VM (Edit-mode tools and specs);
    sends are then dropped instead of raising.
]==], [==[    `Available` is false when Net has not been initialised in this VM (Edit-mode tools and specs);
    sends are then dropped instead of raising. (audit 2026-11-12, shared#12) In a running game that is a boot-order
    bug (the client would never get paint): Client() warns once then.
]==] },
{ [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
]==], [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
]==] },
{ [==[local function noConnection(): Connection?
    return nil
end
]==], [==[local function noConnection(): Connection?
    return nil
end

local warnedInactive = false -- (audit 2026-11-12, shared#12)
]==] },
{ [==[    local client = Net.Client
    if not client.IsInitialized() then
        return PaintTransport.InactiveClient()
    end]==], [==[    local client = Net.Client
    if not client.IsInitialized() then
        if RunService:IsRunning() and not warnedInactive then
            warnedInactive = true
            warn("[PaintTransport] Net.Client is not initialised yet: this client gets no paint (Client() asked too early)")
        end
        return PaintTransport.InactiveClient()
    end]==] },
}

end)()
return E(path, before, hunks, { Expect = 2026041188 })
