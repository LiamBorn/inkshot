-- Edit-mode smoke test of AdminDashboardController.DashView on a preview copy (non-Archivable, StarterGui).
-- Leaves the preview in place when _G-less flag KEEP is true (for a capture), else destroys it.
local KEEP = ...
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local ctrl = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController
local DashView = fr:Require(ctrl.DashView)
local DashModel = fr:Require(ctrl.DashModel)
local Config = fr:Require(game.ReplicatedStorage.Shared.Config.AdminDashboardConfig)
local old = game.StarterGui:FindFirstChild("AdminDashPreview")
if old then old:Destroy() end
local gui = game.ServerStorage.AdminUi.AdminDashboardScreen:Clone()
gui.Name = "AdminDashPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Parent = game.StarterGui
local acts = {}
local view = DashView.new(gui, {
	Act = function(rv, what, payload)
		table.insert(acts, (rv and rv.Row.Title or "-") .. ":" .. what .. ":" .. tostring(if type(payload) == "table" then (payload.Label or "tbl") else payload))
	end,
	Options = function(rv)
		return DashModel.options({ Catalog = {}, Env = {}, ArgTypes = {} }, rv.Row)
	end,
	Lobby = function() return false end,
})
local function run(sec)
	local n = math.floor(sec * 60 + 0.5)
	for _ = 1, n do view:Step(1 / 60) end
end
view:Open()
run(0.9)
local ink = view:Find("Powers", "Infinite Ink")
view:Press(ink, "On")
run(0.1)
view:Answer(ink, true, "Infinite Ink on: you")
local speed = view:Find("Powers", "Movement Speed")
view:Press(speed, "Value", 2)
run(0.3)
view:Answer(speed, true, "Speed 2.00x: you")
local tags = view:Find("Powers", "Name Tags")
view:Press(tags, "Open")
run(0.3)
local listOpen = view.List ~= nil
local items = view.List and #view.List.Items or 0
view:Press(tags, "Pick", 2)
run(0.5)
local god = view:Find("Powers", "Invincibility")
view:Press(god, "On")
run(0.1)
view:Answer(god, false, "Refused for a test")
run(0.6)
local state1 = view:Inspect()
view:SetPage("Match")
run(0.8)
local timer = view:Find("Match", "Round Timer")
view:Press(timer, "Plus")
view:Press(timer, "Plus")
run(0.6)
local endr = view:Find("Match", "End Round")
view:Press(endr, "Confirm")
run(0.2)
local armed = endr.ArmedAt >= 0
view:Press(endr, "Confirm")
run(0.2)
local state2 = view:Inspect()
if not KEEP then
	view:SetPage("Powers")
	view:Destroy()
	gui:Destroy()
else
	view:SetPage("Powers")
	run(0.9)
	view:Press(view:Find("Powers", "Equip Weapon"), "Open")
	run(0.4)
end
local onCount = 0
for _, r in state1.Rows do if r.On then onCount += 1 end end
return string.format("acts=%s | list open=%s items=%d | powers on=%d toasts=%d page=%s | match: timer=%s armed=%s rows=%d | enabled=%s",
	table.concat(acts, ", "), tostring(listOpen), items, onCount, state1.Toasts, state2.Page, tostring(timer.Value), tostring(armed), #state2.Rows, tostring(state2.Enabled))
