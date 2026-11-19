-- audit-gameplay skips pass (2026-11-13), client_gameplay#52: a capture's mouse-button hold also ends when the window
-- loses focus (the release can be lost then, and the Settings panel stayed busy until that button was clicked again).
-- Checksum-gated through DevTools.AgEdit; DRY = true is the dry run.
local DRY = false
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController"
local BEFORE = 1067045808
local HUNKS = {
	{
		[==[<T><T>                                          ignores its own buttons' clicks meanwhile)]==],
		[==[<T><T>                                          ignores its own buttons' clicks meanwhile; audit 2026-11-13: the
<T><T>                                          window losing focus ends the hold too)]==],
	},
	{
		[==[<T><T><T>local release: RBXScriptConnection? = nil
<T><T><T>release = UserInputService.InputEnded:Connect(function(ended: InputObject)
<T><T><T><T>if ended.UserInputType == button then
<T><T><T><T><T>task.defer(function()
<T><T><T><T><T><T>if heldMouse == button then
<T><T><T><T><T><T><T>heldMouse = nil
<T><T><T><T><T><T>end
<T><T><T><T><T>end)
<T><T><T><T><T>if release ~= nil then
<T><T><T><T><T><T>release:Disconnect()
<T><T><T><T><T>end
<T><T><T><T>end
<T><T><T>end)
<T><T>end]==],
		[==[<T><T><T>local release: RBXScriptConnection? = nil
<T><T><T>-- (audit 2026-11-13, client_gameplay#52) the window losing focus can swallow the release: the hold ends then too
<T><T><T>local blurred: RBXScriptConnection? = nil
<T><T><T>release = UserInputService.InputEnded:Connect(function(ended: InputObject)
<T><T><T><T>if ended.UserInputType == button then
<T><T><T><T><T>task.defer(function()
<T><T><T><T><T><T>if heldMouse == button then
<T><T><T><T><T><T><T>heldMouse = nil
<T><T><T><T><T><T>end
<T><T><T><T><T>end)
<T><T><T><T><T>if release ~= nil then
<T><T><T><T><T><T>release:Disconnect()
<T><T><T><T><T>end
<T><T><T><T><T>if blurred ~= nil then
<T><T><T><T><T><T>blurred:Disconnect()
<T><T><T><T><T>end
<T><T><T><T>end
<T><T><T>end)
<T><T><T>blurred = UserInputService.WindowFocusReleased:Connect(function()
<T><T><T><T>if heldMouse == button then
<T><T><T><T><T>heldMouse = nil
<T><T><T><T>end
<T><T><T><T>if release ~= nil then
<T><T><T><T><T>release:Disconnect()
<T><T><T><T>end
<T><T><T><T>if blurred ~= nil then
<T><T><T><T><T>blurred:Disconnect()
<T><T><T><T>end
<T><T><T>end)
<T><T>end]==],
	},
}
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, BEFORE, HUNKS, { Raw = true, DryRun = DRY, Expect = 426793604 })
