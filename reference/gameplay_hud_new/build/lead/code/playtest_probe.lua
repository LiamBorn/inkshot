-- GameplayHUDNew playtest probe (Client datamodel): the live HUD's state through UIController's DevBridge Inspect, plus
-- the record attributes the cooldowns read. Read-only.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local out = {}
local ok, inspect = pcall(function()
	local bridge = player.PlayerScripts.Client.Controllers.UIController:FindFirstChild("DevBridge")
	return bridge and bridge:Invoke("Inspect")
end)
local hud = ok and type(inspect) == "table" and (inspect.GameplayNew or (inspect.Screens and inspect.Screens.GameplayNew)) or nil
table.insert(out, "inspect ok " .. tostring(ok) .. " design " .. tostring(hud and hud.Design))
if hud then
	table.insert(out, "time " .. tostring(hud.Time) .. " clock " .. tostring(hud.ClockColor) .. " leading " .. tostring(hud.Leading))
	if hud.Slots then
		table.insert(out, "held " .. tostring(hud.Slots.Held) .. " name " .. tostring(hud.Slots.Name) .. " tier " .. tostring(hud.Slots.Tier) .. " sizes " .. table.concat(hud.Slots.Sizes or {}, "/"))
	end
	for _, key in { "X", "G", "Z" } do
		local a = hud.Abilities and hud.Abilities[key]
		if a then
			table.insert(out, string.format("%s %s %s locked %s count %s level %.2f", key, tostring(a.Item), tostring(a.Tier), tostring(a.Locked), tostring(a.Count), a.Level or 0))
		end
	end
	if hud.Hp then
		table.insert(out, string.format("hp %.2f shown %.2f", hud.Hp.Fraction or 0, hud.Hp.Shown or 0))
	end
	table.insert(out, "coins " .. table.concat(hud.Coins or {}, " | "))
	local cards = 0
	for _ in hud.Cards or {} do
		cards += 1
	end
	table.insert(out, "cards shown " .. cards .. " version " .. tostring(hud.Version))
	local keys = {}
	for name, k in hud.Keys or {} do
		table.insert(keys, name .. "=" .. tostring(k.Word) .. "[" .. tostring(k.Text) .. "]")
	end
	table.insert(out, "keys " .. table.concat(keys, " "))
end
local id = player:GetAttribute("CombatantId")
local record = id and RS:FindFirstChild("Combatants") and RS.Combatants:FindFirstChild(tostring(id))
if record then
	local now = workspace:GetServerTimeNow()
	table.insert(out, string.format("record %s: SpecialLockedUntil %+.1f GrenadeLockedUntil %+.1f SpecialReady %s", tostring(id), (record:GetAttribute("SpecialLockedUntil") or 0) - now, (record:GetAttribute("GrenadeLockedUntil") or 0) - now, tostring(record:GetAttribute("SpecialReady"))))
end
local cam = workspace.CurrentCamera
table.insert(out, "viewport " .. tostring(cam and cam.ViewportSize))
return table.concat(out, "\n")
