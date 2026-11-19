-- inv-binder Edit check (2026-11-04/05): binds IC.InventoryScreenFinal (through FreshRequire) to a gui parked in
-- ServerStorage (the stand-in, or a clone of the real template when USE_TEMPLATE) and drives every flow by calling
-- methods / test hooks and stepping its own clock; returns a compact report. Leaves nothing behind (~0.2 s).
-- Paste into execute_luau (Edit). Runs both: the real template (a clone of StarterGui.UI.Drafts.InventoryScreen_Final) and the stand-in.
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local Final = F:Require(IC.InventoryScreenFinal)
local function run(USE_TEMPLATE)
	local old = game.ServerStorage:FindFirstChild("BinderCheck")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BinderCheck"
	folder.Archivable = false
	folder.Parent = game.ServerStorage
	local gui
	if USE_TEMPLATE then
		gui = game.StarterGui.UI.Drafts.InventoryScreen_Final:Clone()
		gui.Name = "InventoryScreen"
		gui:SetAttribute("Look", "Final")
		for _, name in { "Screen", "Minimal" } do
			if gui:FindFirstChild(name) == nil then
				local f = Instance.new("Frame")
				f.Name = name
				f.Parent = gui
			end
		end
	else
		gui = F:Require(IC.InventoryFinalStandIn).build()
	end
	gui.Parent = folder
	local t0 = os.clock()
	local calls = {}
	local actions = {
		Back = function()
			table.insert(calls, "Back")
		end,
		Open = function(id, n)
			table.insert(calls, "Open:" .. id .. ":" .. n)
		end,
		Use = function(id, slot)
			table.insert(calls, "Use:" .. id .. ":" .. tostring(slot))
		end,
		Seen = function(id)
			table.insert(calls, "Seen:" .. id)
		end,
	}
	local now = os.time()
	local function state(over)
		local s = {
			Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
			Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
			Coins = 143879,
			Gems = 0,
			Now = now,
			OwnedSkins = {},
			New = {},
		}
		for k, v in over or {} do
			s[k] = v
		end
		return s
	end
	local out = {}
	local ok, err = pcall(function()
		local b = Final.bind(gui, actions)
		-- a gui parked in ServerStorage still measures the Studio window in Edit (inv-specs, 2026-11-05: 1249 x 640 there,
		-- mode "Wide" for a mouse): pin the PC canvas so the results don't depend on the window
		b:SetViewport(Vector2.new(1920, 1080))
		local function step(total)
			local t = 0
			while t < total - 1e-9 do
				b:Step(1 / 60)
				t += 1 / 60
			end
		end
		local function cards(i)
			local list = {}
			for _, c in i.Cards do
				table.insert(list, c.Id .. "=" .. tostring(c.Count) .. "/" .. c.Color .. "@" .. math.floor(c.Box.X) .. "," .. math.floor(c.Box.Y))
			end
			return table.concat(list, " ")
		end
		local function amounts(i)
			local list = {}
			for _, a in i.Popup.Amounts do
				table.insert(list, a.Text)
			end
			return table.concat(list, " ")
		end
		-- M1: a fresh open
		b:SetState(state())
		b:PlayEntrance()
		b:Step(0)
		local mid = b:Inspect()
		step(0.8)
		local i = b:Inspect()
		out.M1 = {
			Moment = i.Moment,
			MidAlpha = mid.Cards[1] and mid.Cards[1].Alpha,
			Cards = cards(i),
			Coins = i.Coins,
			Empty = i.Empty ~= nil,
			Hidden = i.ScreenHidden,
			Helpers = i.Helpers,
			Mode = i.Mode,
			Box = i.Popup.BoxMeasured,
		}
		-- M2: hover a card
		b:_hover("Card_NeonArcade", true)
		step(0.2)
		out.M2 = { Selected = b:Inspect().Cards[3].Selected, Scale = b:Inspect().Cards[3].Scale }
		b:_hover("Card_NeonArcade", false)
		step(0.2)
		-- M2 / M6 and pad focus (the lead's 2026-11-05 find): InventoryPad tracks focus while disabled; it counts only on a
		-- gamepad. Mouse: open -> no amount selected, close -> no card lifted; gamepad: open -> x1 selected; back to the
		-- mouse -> nothing lifted
		local function marks(ii)
			local list = {}
			for _, a in ii.Popup.Amounts do
				table.insert(list, a.Text .. (if a.Selected then "*" else ""))
			end
			return table.concat(list, " ")
		end
		local function lifted(ii)
			local list = {}
			for _, c in ii.Cards do
				if c.Selected or (c.Scale or 1) > 1.001 then
					table.insert(list, c.Id)
				end
			end
			return table.concat(list, ",")
		end
		b:SetDevice("Mouse")
		b:_press("Card_KoiCrate")
		step(0.6)
		local mouseOpen = marks(b:Inspect())
		b:_press("Close")
		step(0.6)
		local mouseClosed = lifted(b:Inspect())
		b:SetDevice("Gamepad")
		b:_press("Card_KoiCrate")
		step(0.6)
		local padOpen = marks(b:Inspect())
		b:_press("Close")
		step(0.6)
		local padClosed = lifted(b:Inspect())
		b:SetDevice("Mouse")
		step(0.3)
		out.Focus = { MouseOpen = mouseOpen, MouseClosedLifted = mouseClosed, PadOpen = padOpen, PadClosedLifted = padClosed,
			BackToMouseLifted = lifted(b:Inspect()) }
		b:SetDevice(nil)
		-- M5: the Koi Crate's pop-up (x7: x1 x5 x7)
		out.M5press = b:_press("Card_KoiCrate")
		b:Step(0)
		local grow = b:Inspect().Popup.Scale
		step(0.6)
		i = b:Inspect()
		out.M5 = { Open = i.Popup.Open, Item = i.Popup.Item, Title = i.Popup.Title, Owned = i.Popup.Owned, Amounts = amounts(i),
			GrowStart = grow, Scale = i.Popup.Scale, Contents = i.Popup.ContentsShown, Catcher = i.Catcher, IsCardOpen = b:IsCardOpen() }
		-- M6: select x5
		b:_hover("Open2", true)
		step(0.2)
		out.M6 = { Selected = b:Inspect().Popup.Amounts[2].Selected }
		b:_hover("Open2", false)
		-- M7: CONTENTS on and off
		out.M7press = b:_press("Contents")
		step(0.6)
		i = b:Inspect()
		local rows = {}
		for _, r in i.Popup.Rows do
			table.insert(rows, tostring(r.Tier) .. ":" .. tostring(r.Chance) .. ":" .. string.format("%.2f", r.Share) .. ":" .. tostring(r.Shown))
		end
		out.M7 = { List = i.Popup.Contents, Rows = table.concat(rows, " | ") }
		b:_press("Contents")
		step(0.4)
		out.M7off = b:Inspect().Popup.Contents
		-- M9: Open x5 -> the hand-off (Reset) -> M10 the return with 2 left, a +2,500 refund
		out.M9press = b:_press("Open2")
		step(0.2)
		i = b:Inspect()
		out.M9 = { Sending = i.Sending, Waiting = i.Popup.Amounts[2].Waiting, Calls = table.concat(calls, ",") }
		b:Reset()
		b:SetState(state({ Crates = { CosmicVault = 12, KoiCrate = 2, NeonArcade = 3, StreetPaint = 1 }, Coins = 146379 }))
		b:PlayEntrance()
		b:PunchCount("KoiCrate")
		b:Step(0)
		i = b:Inspect()
		out.M10start = { Moment = i.Moment, Open = i.Popup.Open, Item = i.Popup.Item, Owned = i.Popup.Owned, Coins = i.Coins,
			Amounts = amounts(i), Card = i.Cards[2].Count }
		step(0.3)
		i = b:Inspect()
		out.M10roll = { Owned = i.Popup.Owned, Card = i.Cards[2].Count, Amounts = amounts(i) }
		step(1.0)
		i = b:Inspect()
		out.M10end = { Coins = i.Coins, Amounts = amounts(i), Owned = i.Popup.Owned }
		-- M8: close with the X
		out.M8press = b:_press("Close")
		out.M8open = b:IsCardOpen()
		step(0.4)
		out.M8 = { Visible = b:Inspect().Popup.Visible }
		-- M11: the last Street Paint Crate: x1 -> open -> back with none left
		b:_press("Card_StreetPaint")
		step(0.5)
		out.M11amounts = amounts(b:Inspect())
		b:_press("Open1")
		step(0.1)
		b:Reset()
		b:SetState(state({ Crates = { CosmicVault = 12, KoiCrate = 2, NeonArcade = 3 }, Coins = 146379 }))
		b:PlayEntrance()
		b:PunchCount("StreetPaint")
		b:Step(0)
		step(0.3)
		out.M11roll = { Owned = b:Inspect().Popup.Owned, Card = b:Inspect().Cards[4].Count, Amounts = amounts(b:Inspect()) }
		step(0.6)
		out.M11closed = { Open = b:Inspect().Popup.Open, Leaving = b:Inspect().Leaving }
		step(0.8)
		i = b:Inspect()
		out.M11 = { Cards = cards(i), Leaving = i.Leaving, Corners = i.Corners }
		-- consumables: the Coin Boost x5 = 5 USE calls, the 4th / 5th 1.05 s apart
		b:_press("Card_CoinBoost")
		step(0.5)
		i = b:Inspect()
		out.Use = { Kind = i.Popup.Kind, Desc = i.Popup.Desc, Amounts = amounts(i), Contents = i.Popup.ContentsShown }
		table.clear(calls)
		b:_press("Open2")
		local left = 5
		local times = {}
		local mids = {}
		for n = 1, 5 do
			-- wait for the n-th call, answer it, count down
			local waited = 0
			while #calls < n and waited < 3 do
				b:Step(1 / 60)
				waited += 1 / 60
			end
			table.insert(times, string.format("%.2f", b:Inspect().Clock))
			left -= 1
			b:SetState(state({ Crates = { CosmicVault = 12, KoiCrate = 2, NeonArcade = 3 }, Coins = 146379,
				Consumables = { XpBoost = 2, CoinBoost = left, QuestReroll = 1 } }))
			b:Feedback("Used", "CoinBoost")
			b:Step(0)
			local ii = b:Inspect()
			table.insert(mids, ii.Popup.Owned .. "[" .. amounts(ii) .. "]")
		end
		step(1.5)
		i = b:Inspect()
		out.UseChain = { Calls = #calls, Times = table.concat(times, " "), Mids = table.concat(mids, " "), Notice = i.Popup.Notice,
			Open = i.Popup.Open, Cards = #i.Cards, Sending = i.Sending }
		-- the empty state: everything gone while on screen
		b:SetState(state({ Crates = {}, Consumables = {}, Coins = 146379 }))
		step(1.6)
		i = b:Inspect()
		out.Empty = { Cards = #i.Cards, Empty = i.Empty, Default = b:GetDefault() and b:GetDefault().Name, Open = i.Popup.Open }
		-- devices: phone / tablet / wide / console / PC on the demo profile
		b:SetState(state())
		step(1.0)
		local devices = {}
		for _, d in { { "Touch", Vector2.new(844, 390) }, { "Touch", Vector2.new(1024, 768) }, { "Mouse", Vector2.new(2520, 1080) },
			{ "Gamepad", Vector2.new(1920, 1080) }, { "Mouse", Vector2.new(1920, 1080) } } do
			b:SetDevice(d[1])
			b:SetViewport(d[2])
			step(0.1)
			local ii = b:Inspect()
			table.insert(devices, d[1] .. "@" .. d[2].X .. "x" .. d[2].Y .. ": " .. ii.Mode .. " " .. ii.Canvas.W .. "x" .. ii.Canvas.H
				.. " grid " .. tostring(ii.Grid.Axis) .. " k" .. string.format("%.2f", ii.Cards[1].Box.W / 270) .. " board "
				.. string.format("%.2f", gui.Final.Board.Size.X.Scale) .. " cards " .. #ii.Cards)
		end
		out.Devices = devices
		b:SetDevice(nil)
		b:SetViewport(Vector2.new(1920, 1080))
		-- M13: BACK closes (the cards fold, then actions.Back)
		b:Reset()
		b:PlayEntrance()
		step(0.8)
		table.clear(calls)
		out.M13press = b:_press("Back")
		step(0.4)
		out.M13 = { Calls = table.concat(calls, ","), Moment = b:Inspect().Moment }
		b:Destroy()
		out.Destroyed = { Final = gui.Final.Visible, Screen = gui.Screen.Visible, Runtime = #(function()
			local list = {}
			for _, d in gui:GetDescendants() do
				if d:GetAttribute("InventoryRuntime") then
					table.insert(list, d)
				end
			end
			return list
		end)() }
	end)
	folder:Destroy()
	if not ok then
		out.Error = tostring(err)
	end
	out.Seconds = string.format("%.2f", os.clock() - t0)
	return out
end
return { Template = run(true), StandIn = run(false) }
