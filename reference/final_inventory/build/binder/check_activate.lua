-- inv-binder Edit check (2026-11-04/05, the lead's playtest need): InventoryController's DevBridge "Press" activates a
-- button with UiFx.Activate (the UiFx handle's Activated path, not GuiButton.Activated). Binds IC.InventoryScreenFinal
-- (FreshRequire; the same loader hands this script and the binder ONE UiFx) to a gui parked in ServerStorage and
-- activates every wired button once, reporting what each did. Runs the stand-in and the real template
-- (StarterGui.UI.Drafts.InventoryScreen_Final). Leaves nothing behind. Paste into execute_luau (Edit).
-- 2026-11-05 result (both guis): Card -> KoiCrate, Contents -> list on / again off, Open1 -> Open:KoiCrate:1,
-- OpenRefused -> notice + spinner off, Close -> shut, CardAgain -> NeonArcade, Outside (Catcher) -> shut,
-- CoinsPlus / GemsPlus -> "Soon!", Back -> actions.Back, Shop (empty state) -> "Soon!".
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local IC = Client.Controllers.InventoryController
local Final = F:Require(IC.InventoryScreenFinal)
local UiFx = F:Require(Client.UI.UiFx)
local function run(USE_TEMPLATE)
	local old = game.ServerStorage:FindFirstChild("BinderActivate")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BinderActivate"
	folder.Archivable = false
	folder.Parent = game.ServerStorage
	local gui
	if USE_TEMPLATE then
		gui = game.StarterGui.UI.Drafts.InventoryScreen_Final:Clone()
		gui.Name = "InventoryScreen"
		gui:SetAttribute("Look", "Final")
	else
		gui = F:Require(IC.InventoryFinalStandIn).build()
	end
	gui.Parent = folder
	local calls = {}
	local actions = {
		Back = function()
			table.insert(calls, "Back")
		end,
		Open = function(id, n)
			table.insert(calls, "Open:" .. id .. ":" .. n)
		end,
		Use = function(id)
			table.insert(calls, "Use:" .. id)
		end,
		Seen = function(id)
			table.insert(calls, "Seen:" .. id)
		end,
	}
	local state = {
		Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
		Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
		Coins = 143879,
		Gems = 0,
		Now = os.time(),
		OwnedSkins = {},
		New = {},
	}
	local out = {}
	local ok, err = pcall(function()
		local b = Final.bind(gui, actions)
		b:SetViewport(Vector2.new(1920, 1080)) -- a parked gui measures the Studio window in Edit: pin the PC canvas
		local function step(total)
			local t = 0
			while t < total - 1e-9 do
				b:Step(1 / 60)
				t += 1 / 60
			end
		end
		b:SetState(state)
		b:PlayEntrance()
		step(0.8)
		local board = gui.Final.Board
		local pop = board.Popup
		local function act(name, obj, check)
			if obj == nil then
				out[name] = "missing"
				return
			end
			local okA, res = pcall(UiFx.Activate, obj)
			task.wait() -- UiFx signals may be deferred
			b:Step(0)
			step(0.5)
			out[name] = { Activated = if okA then res else "error: " .. tostring(res), Effect = check() }
		end
		act("Card", board.Grid:FindFirstChild("Card_KoiCrate"), function()
			return b:IsCardOpen() and b:CardItem()
		end)
		act("Contents", pop.ContentsBtn, function()
			return b:Inspect().Popup.Contents
		end)
		act("ContentsAgain", pop.ContentsBtn, function()
			return b:Inspect().Popup.Contents
		end)
		table.clear(calls)
		act("Open1", pop.Open1, function()
			return calls[1]
		end)
		b:Feedback("OpenRefused", "KoiCrate", "Refused in the check")
		step(0.3)
		out.Refused = { Notice = b:Inspect().Popup.Notice, Sending = b:Inspect().Sending, Waiting = b:Inspect().Popup.Amounts[1].Waiting }
		act("Close", pop.CloseBtn, function()
			return b:IsCardOpen()
		end)
		step(0.4)
		act("CardAgain", board.Grid:FindFirstChild("Card_NeonArcade"), function()
			return b:IsCardOpen() and b:CardItem()
		end)
		act("Outside", board:FindFirstChild("Catcher"), function()
			return b:IsCardOpen()
		end)
		step(0.4)
		act("CoinsPlus", board.Right.Coins.PlusBtn, function()
			return "ok"
		end)
		act("GemsPlus", board.Right.Gems.PlusBtn, function()
			return "ok"
		end)
		table.clear(calls)
		act("Back", board.Left.BackBtn, function()
			return calls[1] or b:Inspect().Moment
		end)
		-- the empty state's SHOP
		b:Reset()
		b:SetState({ Crates = {}, Consumables = {}, Coins = 143879, Now = os.time() })
		b:PlayEntrance()
		step(0.8)
		act("Shop", board.Empty:FindFirstChild("ShopBtn"), function()
			return b:Inspect().Empty ~= nil
		end)
		b:Destroy()
	end)
	folder:Destroy()
	if not ok then
		out.Error = tostring(err)
	end
	return out
end
return { StandIn = run(false), Template = run(true) }
