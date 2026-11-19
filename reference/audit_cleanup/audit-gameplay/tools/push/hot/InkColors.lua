local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#43 (Low): one Changed connection per colour value was kept for good (a replaced value added another)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.InkColors", 1713600469, {
{ [==[            self._folderMaid:Add(child.Changed:Connect(function()
                self.Changed:Fire(ownerId)
            end))]==], [==[            -- (audit 2026-11-12, client_gameplay#43) one slot per value name: a replaced value's watch goes with it
            self._folderMaid:Set("value:" .. child.Name, child.Changed:Connect(function()
                self.Changed:Fire(ownerId)
            end))]==] },
}

end)()
return E(path, before, hunks, { Expect = 522449029 })
