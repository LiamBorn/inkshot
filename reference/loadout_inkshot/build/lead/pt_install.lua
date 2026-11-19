_G.PT = (function()
-- Client datamodel, during the live playtest: drives the InkShot Loadout through LobbyController.DevBridge.
-- Returns function(step, arg). Steps: "state", "open", "press" <path under the screen>, "search" <text>, "back",
-- "watch" <seconds> (logs every change of Shown / page / item / buttons / purchase / coins / toasts).
return function(step: string, arg: any)
	local Players = game:GetService("Players")
	local player = Players.LocalPlayer
	local controller = player.PlayerScripts:FindFirstChild("LobbyController", true)
	local bridge = controller and controller:FindFirstChild("DevBridge")
	assert(bridge, "no LobbyController.DevBridge")
	local function state(): any
		return bridge:Invoke("State")
	end
	local function brief(s: any): string
		local w = s.Weapons or {}
		local btn = {}
		for _, b in w.Buttons or {} do
			table.insert(btn, string.format("%s/%s%s", tostring(b.Role), tostring(b.Text), if b.Enabled == false then "(off)" else ""))
		end
		return string.format("shown=%s design=%s page=%s slot=%s item=%s skin=%s mode=%s q='%s' tiles=%d btn=[%s] coins=%s purchase=%s/%s primary=%s toasts=[%s] room=%s",
			tostring(s.Shown), tostring(w.Design), tostring(w.Page), tostring(w.Slot), tostring(w.Item), tostring(w.Skin),
			tostring(w.ListMode), tostring(w.Search), #(w.Tiles or {}), table.concat(btn, " "), tostring(s.Data and s.Data.Coins),
			tostring(s.Purchase and s.Purchase.Phase), tostring(s.Purchase and s.Purchase.ItemId),
			tostring(s.Data and s.Data.Loadout and s.Data.Loadout.Primary), table.concat(w.Toasts or {}, " | "),
			tostring(s.Showroom and (s.Showroom.RoomOpen or s.Showroom.Room or s.Showroom.Open)))
	end
	if step == "state" then
		local s = state()
		local owned = table.concat((s.Data and s.Data.Owned) or {}, ",")
		local hist = s.ScreenHistory or {}
		local tail = {}
		for i = math.max(1, #hist - 6), #hist do
			table.insert(tail, tostring(hist[i]))
		end
		return brief(s) .. "\nowned=" .. owned .. "\nhistory tail: " .. table.concat(tail, ", ")
	elseif step == "open" then
		bridge:Invoke("Open", "WeaponsScreen")
	elseif step == "press" then
		local ok = bridge:Invoke("Press", { Screen = arg.Screen or "WeaponsScreen", Path = arg.Path or arg })
		if not ok then
			return "press failed: " .. tostring(arg.Path or arg)
		end
	elseif step == "search" then
		local gui = player.PlayerGui:FindFirstChild("WeaponsScreen", true)
		local input = gui and gui:FindFirstChild("Input", true)
		assert(input and input:IsA("TextBox"), "no search box")
		input.Text = tostring(arg)
	elseif step == "back" then
		bridge:Invoke("Back")
	elseif step == "showroom" then
		local s = state()
		local out = {}
		for k, v in s.Showroom or {} do
			table.insert(out, k .. "=" .. (if type(v) == "table" then "{…}" else tostring(v)))
		end
		table.sort(out)
		return table.concat(out, " ")
	elseif step == "watch" then
		local t0 = os.clock()
		local last = ""
		local log = {}
		while os.clock() - t0 < (tonumber(arg) or 5) do
			local line = brief(state())
			if line ~= last then
				table.insert(log, string.format("%.1f %s", os.clock() - t0, line))
				last = line
			end
			task.wait(0.25)
		end
		return table.concat(log, "\n")
	end
	task.wait(tonumber(type(arg) == "table" and arg.Wait) or 1.2)
	return brief(state())
end

end)()
return _G.PT("state")