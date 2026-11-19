--!strict
--[[
	InventoryController.InventoryTabsLayout — where the INVENTORY "Tabs" look's groups sit on each device (INVENTORY tabs
	build, 2026-11-17; reference/inventory_v3/PLAN.md §6 = the preview engine's layout(): preview/inventoryv3.js). Pure.

	  InventoryTabsLayout.mode(viewport, device?) -> "PC" | "Wide" | "Console" | "Tablet" | "Phone"
	      the live InventoryLayout.mode when it is there (the same device rules as every Inventory look)
	  InventoryTabsLayout.of(mode, viewport) -> Geo
	      Geo = { Mode, Canvas: Vector2 (the Board's size), Fit (the Board's UIScale), Groups = { [group] = { S, X, Y } }
	      (each board-sized group's UIScale and centre in canvas px), ClipH (the grid window's height, board px),
	      TrackH, DescSize, WalletRow, Glyphs (console pad glyphs), Touch (44 pt hit frames), ToastY (canvas px) }
	The board is the user's frame at 1920 x 1080, centred, scaled min(W / 1920, H / 1080) (x 0.92 on a TV, title-safe); the
	ultrawide keeps the board at full height (the blurred lobby fills the sides). The phone re-flows the same groups on a
	1097 x 507 canvas (the live phone canvas): title 50 %, X 62 %, tabs 72 %, the grid left at 80 %, the avatar centre
	at 50 %, the item right at 62 % with the wallet in a row under it, the amounts over the button.
	Owner: INVENTORY tabs build (2026-11-17).
]]

local IC = script.Parent

local InventoryTabsLayout = {}

InventoryTabsLayout.Groups = table.freeze({ "Stage", "Header", "Close", "TabBar", "Grid", "Info", "Action", "Amounts", "Wallet", "Fx" })
InventoryTabsLayout.Board = Vector2.new(1920, 1080)
InventoryTabsLayout.PhoneCanvas = Vector2.new(1097, 507)
InventoryTabsLayout.ConsoleSafe = 0.92
InventoryTabsLayout.ClipH = 436
InventoryTabsLayout.PhoneClipH = 478
InventoryTabsLayout.TrackH = 367.7

local live: any = nil
do
	local module = IC:FindFirstChild("InventoryLayout")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			live = result
		end
	end
end

local function validSize(v: any): Vector2
	if typeof(v) == "Vector2" and v.X > 1 and v.Y > 1 then
		return v
	end
	return Vector2.new(1920, 1080)
end

function InventoryTabsLayout.mode(viewport: Vector2?, device: string?): string
	if live ~= nil and type(live.mode) == "function" then
		local ok, m = pcall(live.mode, viewport, device)
		if ok and (m == "PC" or m == "Wide" or m == "Console" or m == "Tablet" or m == "Phone") then
			return m
		end
	end
	local v = validSize(viewport)
	if device == "Gamepad" then
		return "Console"
	end
	if device == "Touch" then
		return if math.min(v.X, v.Y) < 500 then "Phone" else "Tablet"
	end
	return if v.X / v.Y > 16 / 9 + 0.01 then "Wide" else "PC"
end

-- the preview's P(s, ax, ay, x, y): canvas = s * board + (x - ax * s, y - ay * s); as a board-sized group centred at
-- (960, 540) with a UIScale s: its centre goes to (x - ax * s + 960 * s, y - ay * s + 540 * s)
local function P(s: number, ax: number, ay: number, x: number, y: number): { S: number, X: number, Y: number }
	return { S = s, X = x - ax * s + 960 * s, Y = y - ay * s + 540 * s }
end

local IDENTITY = table.freeze({ S = 1, X = 960, Y = 540 })

function InventoryTabsLayout.of(mode: string, viewport: Vector2?): any
	local v = validSize(viewport)
	if mode == "Phone" then
		local c = InventoryTabsLayout.PhoneCanvas
		return {
			Mode = mode,
			Canvas = c,
			Fit = math.min(v.X / c.X, v.Y / c.Y),
			Groups = {
				Header = P(0.5, 963.9, 65.9, 548, 10),
				Close = P(0.62, 1829.5, 42.2, 1052, 10),
				TabBar = P(0.72, 961.4, 165.1, 560, 74),
				Grid = P(0.8, 14.4, 316, 20, 118),
				Stage = P(0.5, 985, 1012, 645, 492),
				Info = P(0.62, 1377.6, 749.3, 772, 150),
				Action = P(0.7, 1838.8, 1032.5, 1082, 497),
				Amounts = P(0.7, 1505, 959, 1082, 384),
				Wallet = P(0.55, 18, 948, 790, 296),
				Fx = P(0.62, 960, 846, 548, 118),
			},
			ClipH = InventoryTabsLayout.PhoneClipH,
			TrackH = InventoryTabsLayout.PhoneClipH - 60,
			DescSize = 30,
			WalletRow = true,
			Glyphs = false,
			Touch = true,
		}
	end
	local safe = if mode == "Console" then InventoryTabsLayout.ConsoleSafe else 1
	local groups = {}
	for _, name in InventoryTabsLayout.Groups do
		groups[name] = IDENTITY
	end
	return {
		Mode = mode,
		Canvas = InventoryTabsLayout.Board,
		Fit = math.min(v.X / 1920, v.Y / 1080) * safe,
		Groups = groups,
		ClipH = InventoryTabsLayout.ClipH,
		TrackH = InventoryTabsLayout.TrackH,
		DescSize = if mode == "Tablet" then 27 else 23,
		WalletRow = false,
		Glyphs = mode == "Console",
		Touch = mode == "Tablet",
	}
end

return table.freeze(InventoryTabsLayout)
