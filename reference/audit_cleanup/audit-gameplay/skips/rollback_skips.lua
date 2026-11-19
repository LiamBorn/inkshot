-- audit-gameplay skips pass ROLLBACK (2026-11-13): KeyBindsController back to 1067045808 (its audit after; the
-- main rollback.lua expects that). Run this BEFORE ../rollback.lua. Gated on 426793604; needs DevTools.AgEdit.
-- Set REMOVE_SPEC = true to also remove Tests.Audit.Gameplay["KeyCaptureFocus.spec"] (it pins the fix and would fail).
local REMOVE_SPEC = false
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController"
local HUNKS = {
	{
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
	},
	{
		[==[<T><T>                                          ignores its own buttons' clicks meanwhile; audit 2026-11-13: the
<T><T>                                          window losing focus ends the hold too)]==],
		[==[<T><T>                                          ignores its own buttons' clicks meanwhile)]==],
	},
}
local result = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, 426793604, HUNKS, { Raw = true, Expect = 1067045808 })
if REMOVE_SPEC and string.sub(result, 1, 2) == "OK" then
	local spec = game.ServerStorage.Tests.Audit.Gameplay:FindFirstChild("KeyCaptureFocus.spec")
	if spec ~= nil then
		spec.Parent = nil
		result ..= "; KeyCaptureFocus.spec removed"
	end
end
return result
