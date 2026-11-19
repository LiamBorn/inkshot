-- Switches the open Missions preview (preview_open.lua) to one layout, then screen_capture.
-- Replace DEVICE with one of: PC, Wide, Console, Phone, Tablet, Real. Stills to compare: reference/missions/page/stills/
-- rest_pc.jpg, rest_ultra.jpg, rest_tv.jpg, rest_phone.jpg, rest_tablet.jpg (REWARDS: SetTab below, rest_rewards.jpg).
local DEVICE = "PC"
local b = _G.MissionsPreview
if b == nil then
	return "no preview: run preview_open.lua first"
end
local map = {
	PC = { nil, Vector2.new(1920, 1080) },
	Wide = { nil, Vector2.new(2520, 1080) },
	Console = { "Gamepad", Vector2.new(1920, 1080) },
	Phone = { "Phone", Vector2.new(844, 390) },
	Tablet = { "Tablet", Vector2.new(1024, 768) },
	Real = { nil, nil },
}
local d = map[DEVICE]
b:SetDevice(d[1], d[2])
if DEVICE == "Console" then
	b:Select("Claim.Daily.1") -- the focus ring on the first CLAIM (E9)
end
-- b:SetTab("Rewards") -- the REWARDS page
for _ = 1, 30 do
	b:Step(1 / 60)
end
local s = b:Inspect()
return DEVICE .. ": device=" .. tostring(s.Device) .. " board=" .. tostring(s.Layout.Board) .. " fit=" .. tostring(s.Fit)
