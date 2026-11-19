-- gs-binder smoke test (Edit, FreshRequire): binds GamemodesSelector to a bare synthetic gui (3 card buttons, every
-- optional part missing), drives open / hover / press / search / found / close, returns errors and key Inspect fields.
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local GC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController
local okReq, Selector = pcall(function() return loader:Require(GC.GamemodesSelector) end)
if not okReq then return "REQUIRE " .. tostring(Selector) end
local gui = Instance.new("ScreenGui")
gui.Name = "GS_Smoke"
local screen = Instance.new("Frame", gui); screen.Name = "Screen"; screen.Size = UDim2.fromScale(1, 1)
local board = Instance.new("Frame", screen); board.Name = "Board"; board.Size = UDim2.fromOffset(1920, 1080)
local content = Instance.new("Frame", board); content.Name = "Content"; content.Size = UDim2.fromOffset(1212, 536)
local cards = Instance.new("Frame", content); cards.Name = "Cards"; cards.Size = UDim2.fromScale(1, 1)
for i, n in { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" } do
	local b = Instance.new("ImageButton", cards)
	b.Name = n
	b.Size = UDim2.fromOffset(393, 210)
	b.Position = UDim2.fromOffset(196 + (i - 1) * 409, 143)
end
local log = {}
local actions = {
	Queue = function(_c, q) table.insert(log, "Queue " .. q) return true end,
	Cancel = function() table.insert(log, "Cancel") return true end,
	Join = function() end,
	Soon = function(b) table.insert(log, "Soon " .. b.Name) end,
	Back = function() table.insert(log, "Back") end,
}
local steps = {}
local ok, err = pcall(function()
	local b = Selector.bind(gui, actions)
	local now = 1000
	local function run(s) for _ = 1, math.floor(s * 60 + 0.5) do now += 1 / 60; b:Step(1 / 60, now) end end
	b:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150")
	b:SetMatchmaking(nil, now, {})
	b:Reset(); b:Prepare(); b:PlayEntrance(); run(0.7)
	table.insert(steps, "open:" .. b:Inspect().Phase)
	b:Hover("CaptureTheFlagCard"); run(0.3)
	table.insert(steps, "hover:" .. string.format("%.2f", b:Inspect().Cards.CaptureTheFlagCard.Selected))
	b:Hover(nil); run(0.2)
	b:Press("TeamDeathmatchCard"); run(0.2)
	b:SetMatchmaking({ State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = now - 12.3 }, now, {}); run(0.5)
	local t = b:Inspect().Cards.TeamDeathmatchCard
	table.insert(steps, "search:" .. t.Chip .. ":" .. tostring(t.Clock) .. ":" .. string.format("%.2f", t.Ring))
	b:SetMatchmaking({ State = "Found", QueueId = "QuickTeamDeathmatch", StartedAt = now - 14 }, now, {}); run(0.5)
	table.insert(steps, "found:" .. b:Inspect().Cards.TeamDeathmatchCard.Chip)
	table.insert(steps, "back:" .. tostring(b:HandleBack()))
	run(0.5)
	table.insert(steps, "closed:" .. b:Inspect().Phase .. ":" .. tostring(b:Inspect().Closes))
	table.insert(steps, "touchBackdrop:" .. tostring(b:Press("Backdrop", "Touch")))
	b:SetDevice("Phone")
	b:Reset(); b:Prepare(); b:PlayEntrance(); run(0.7)
	local i = b:Inspect()
	table.insert(steps, "phone:" .. i.Device .. ":" .. tostring(i.Subtitles) .. ":" .. string.format("%.3f", i.Content))
	b:Destroy()
end)
gui:Destroy()
return { Ok = ok, Err = if ok then nil else tostring(err), Steps = table.concat(steps, " | "), Log = table.concat(log, ", ") }
