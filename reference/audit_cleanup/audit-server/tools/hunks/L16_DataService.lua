-- path: ServerScriptService.Server.Services.DataService
-- server_meta#24: SettingsChanged fires only when the settings update went through.
-- server_meta#16: one error in an autosave tick no longer ends autosaves (and lock heartbeats) for the server.
-- Chained after D3_11_DataService.lua.
return {
	{ [==[⇥current:Update(player, function(profile)
⇥⇥profile.Settings = settings
⇥end)
⇥DataService.SettingsChanged:Fire(player) -- (2026-11-08)]==], [==[⇥local updated = current:Update(player, function(profile)
⇥⇥profile.Settings = settings
⇥end)
⇥if updated then -- (audit 2026-11-12, server_meta#24) only a change that went through
⇥⇥DataService.SettingsChanged:Fire(player) -- (2026-11-08)
⇥end]==] },
	{ [==[⇥⇥⇥task.wait(DataConfig.AutosaveTick)
⇥⇥⇥if running then
⇥⇥⇥⇥current:AutosaveStep()
⇥⇥⇥⇥counter:Step(#current:GetProfiles() > 0)
⇥⇥⇥⇥if countsDirty then
⇥⇥⇥⇥⇥countsDirty = false
⇥⇥⇥⇥⇥syncAll()
⇥⇥⇥⇥end
⇥⇥⇥end]==], [==[⇥⇥⇥task.wait(DataConfig.AutosaveTick)
⇥⇥⇥if running then
⇥⇥⇥⇥-- (audit 2026-11-12, server_meta#16) one error must not end autosaves and lock heartbeats for the whole server
⇥⇥⇥⇥local ok, problem = pcall(function()
⇥⇥⇥⇥⇥current:AutosaveStep()
⇥⇥⇥⇥⇥counter:Step(#current:GetProfiles() > 0)
⇥⇥⇥⇥⇥if countsDirty then
⇥⇥⇥⇥⇥⇥countsDirty = false
⇥⇥⇥⇥⇥⇥syncAll()
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end)
⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥log:Error("autosave tick failed: %s", tostring(problem))
⇥⇥⇥⇥end
⇥⇥⇥end]==] },
}
