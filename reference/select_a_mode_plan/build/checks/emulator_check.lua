-- Select A Mode under Studio's Device Emulator (2026-11-18): run on the CLIENT datamodel of a playtest started while the
-- emulator shows a phone / console. Waits for the loading screen, opens the screen through GamemodesController.DevBridge,
-- then reports what the engine says the device is (touch / keyboard / gamepad / ten-foot, the safe area and its insets),
-- what the binder detected and fitted (no ForceDevice / SetDevice: the real detection), every part's box inside the safe
-- area, and the pad focus. Touch taps and pad buttons are sent separately (user_mouse_input / user_keyboard_input).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GS = game:GetService("GuiService")
local p = Players.LocalPlayer
local pg = p:WaitForChild("PlayerGui")
local t0 = os.clock()
while os.clock() - t0 < 45 and pg:GetAttribute("LoadingDoneAt") == nil do
	task.wait(0.25)
end
local bridge = p.PlayerScripts.Client.Controllers.GamemodesController:WaitForChild("DevBridge", 10)
bridge:Invoke("Open")
local st
local t1 = os.clock()
while os.clock() - t1 < 8 do
	st = bridge:Invoke("State")
	if st.Binder and st.Binder.Phase == "Open" then
		break
	end
	task.wait(0.1)
end
task.wait(0.8)
st = bridge:Invoke("State")
local b = st.Binder or {}
local gui = pg:FindFirstChild("GamemodesScreen")
local cam = workspace.CurrentCamera
local o, S = gui.AbsolutePosition, gui.AbsoluteSize
local content = gui.Screen.Board.Content
local function rect(g)
	return { X = g.AbsolutePosition.X - o.X, Y = g.AbsolutePosition.Y - o.Y, W = g.AbsoluteSize.X, H = g.AbsoluteSize.Y }
end
local parts = {
	Title = content.Header.Title.Text, X = content.CloseX, CTF = content.Cards.CaptureTheFlagCard,
	TDM = content.Cards.TeamDeathmatchCard, FFA = content.Cards.FreeForAllCard, You = gui.Screen.Party.Me, Plus = gui.Screen.Party.InviteBtn,
}
local probs, sizes = {}, {}
for n, g in parts do
	local r = rect(g)
	if r.X < -0.5 or r.Y < -0.5 or r.X + r.W > S.X + 0.5 or r.Y + r.H > S.Y + 0.5 then
		table.insert(probs, n .. " outside the safe area")
	end
	table.insert(sizes, string.format("%s %.0fx%.0f@%.0f,%.0f", n, r.W, r.H, r.X, r.Y))
end
local sel = GS.SelectedObject
return string.format(
	"loaded %.1fs | viewport %s | safe area %s at %s | top-bar inset %s | Touch %s Keyboard %s Gamepad %s TenFoot %s | binder: Phase %s Device %s Board %.3f Content %.3f PartyScale %.3f X touch x%.2f pills x%.2f | pad focus %s | %s | %s",
	os.clock() - t0, tostring(cam.ViewportSize), tostring(S), tostring(o), tostring(GS:GetGuiInset()), tostring(UIS.TouchEnabled),
	tostring(UIS.KeyboardEnabled), tostring(UIS.GamepadEnabled), tostring(GS:IsTenFootInterface()), tostring(b.Phase), tostring(b.Device),
	b.Board or -1, b.Content or -1, b.PartyScale or -1, b.CloseXTouch or -1, b.PillScale or -1, tostring(sel and sel.Name),
	table.concat(sizes, " "), if #probs == 0 then "all inside the safe area" else table.concat(probs, "; "))
