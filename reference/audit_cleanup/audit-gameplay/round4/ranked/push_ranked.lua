-- audit-gameplay Round 4, "Remove Ranked" (the user, 13:5xZ): RankedController does nothing while RankedConfig.Enabled is
-- false (audit-server's switch): no RankedStatus / RankedLeaderboard listeners, no ranked playlists (so the menus host no
-- ranked panel), JoinQueue refuses "Disabled". Unset = on, as before. Checksum-gated; DRY = true is the dry run.
local DRY = true
local EXPECT = 2926302451 -- 11375 B, computed offline 21:1xZ from the live base (autosave10 dump = live 2466693460)
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()("StarterPlayer.StarterPlayerScripts.Client.Controllers.RankedController", 2466693460, {
	{
		[==[<T>  :CreatePanel(options?) -> RankedPanel   a self-contained ranked panel (RankedPanel.luau)
]==],
		[==[<T>  :CreatePanel(options?) -> RankedPanel   a self-contained ranked panel (RankedPanel.luau)
<T>  :IsEnabled() -> boolean                 (audit 2026-11-13, "Remove Ranked") false while RankedConfig.Enabled is
<T>                                          false: then nothing listens, GetPlaylists is empty (no ranked panel in
<T>                                          the menus) and JoinQueue refuses "Disabled"; unset = on, as before
]==],
	},
	{
		[==[local RankedPanel = require(script.RankedPanel)
]==],
		[==[local RankedPanel = require(script.RankedPanel)

-- (audit 2026-11-13, Round 4, "Remove Ranked") ranked is on unless RankedConfig.Enabled is false (audit-server's switch)
local function enabled(): boolean
<T>return (RankedConfig :: any).Enabled ~= false
end
]==],
	},
	{
		[==[function RankedController:Init()
<T>maid:Add(Net.Client.On("RankedStatus", onStatus))
<T>maid:Add(Net.Client.On("RankedLeaderboard", onLeaderboard))
<T>installDevBridge()
end]==],
		[==[function RankedController:Init()
<T>-- (audit 2026-11-13, Round 4, "Remove Ranked") off: nothing listens (the Studio DevBridge still reports the state)
<T>if enabled() then
<T><T>maid:Add(Net.Client.On("RankedStatus", onStatus))
<T><T>maid:Add(Net.Client.On("RankedLeaderboard", onLeaderboard))
<T>end
<T>installDevBridge()
end]==],
	},
	{
		[==[function RankedController:GetStatus(): RankedStatus?]==],
		[==[-- (audit 2026-11-13, Round 4, "Remove Ranked") false while RankedConfig.Enabled is false
function RankedController:IsEnabled(): boolean
<T>return enabled()
end

function RankedController:GetStatus(): RankedStatus?]==],
	},
	{
		[==[function RankedController:GetPlaylists(): { Playlist }
<T>local list: { Playlist } = {}
]==],
		[==[function RankedController:GetPlaylists(): { Playlist }
<T>local list: { Playlist } = {}
<T>if not enabled() then
<T><T>return list -- (audit 2026-11-13, "Remove Ranked") off: no ranked playlists, so the menus host no ranked panel
<T>end
]==],
	},
	{
		[==[function RankedController:JoinQueue(queueId: string): (boolean, string?)
<T>local playlist = QueueConfig.Playlists[queueId]]==],
		[==[function RankedController:JoinQueue(queueId: string): (boolean, string?)
<T>if not enabled() then
<T><T>return false, "Disabled" -- (audit 2026-11-13, "Remove Ranked") off: no request is sent
<T>end
<T>local playlist = QueueConfig.Playlists[queueId]]==],
	},
}, { Raw = true, DryRun = DRY, Expect = EXPECT })
