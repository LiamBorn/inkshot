local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#19 (Medium): a removed record's connection and a gone player's maid stayed in the binder's maids for good
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Binder", 3450880511, {
{ [==[    local hideCharacters = options.HideCharacters ~= false
    local started = false
]==], [==[    local hideCharacters = options.HideCharacters ~= false
    local started = false
    -- (audit 2026-11-12, client_gameplay#19) each record's Id watch sits in a named slot of its folder maid, emptied when
    -- the record goes; each player's maid in a slot of the binder's maid, emptied when the player leaves
    local recordSlots: { [Instance]: string } = {}
    local slotCount = 0
]==] },
{ [==[        folderMaid:Add(record:GetAttributeChangedSignal(ATTR.Id):Connect(register))
        register()
    end

    local function removeRecord(record: Instance)
        local id = recordIds[record]]==], [==[        slotCount += 1
        local slot = "record" .. slotCount
        recordSlots[record] = slot
        folderMaid:Set(slot, record:GetAttributeChangedSignal(ATTR.Id):Connect(register))
        register()
    end

    local function removeRecord(record: Instance, folderMaid: any?)
        local slot = recordSlots[record]
        recordSlots[record] = nil
        if slot ~= nil and folderMaid ~= nil then
            folderMaid:Remove(slot)
        end
        local id = recordIds[record]]==] },
{ [==[        folderMaid:Add(folder.ChildRemoved:Connect(removeRecord))]==], [==[        folderMaid:Add(folder.ChildRemoved:Connect(function(child)
            removeRecord(child, folderMaid)
        end))]==] },
{ [==[    local function watchPlayer(player: Player)
        local playerMaid = maid:Add(Maid.new())]==], [==[    local function watchPlayer(player: Player)
        local playerSlot = "player" .. player.UserId
        local playerMaid = maid:Set(playerSlot, Maid.new())]==] },
{ [==[                if character then
                    removeCharacter(character)
                end
                playerMaid:Cleanup()]==], [==[                if character then
                    removeCharacter(character)
                end
                maid:Remove(playerSlot)]==] },
}

end)()
return E(path, before, hunks, { Expect = 3735266902 })
