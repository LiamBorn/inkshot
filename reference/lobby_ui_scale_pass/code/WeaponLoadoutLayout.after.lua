--!strict
--[[
	WeaponLoadoutLayout — the WEAPONS (Weapon Loadout) screen's device layouts (2026-11-17; plan
	reference/weapon_loadout_plan/PLAN.md §6, the preview's layout(); record build/CHANGES.md). The board is the Figma frame
	(NewInkShot 2214:919) at 1920 × 1080: Screen.Board with a 16:9 UIAspectRatioConstraint, every part in Scale.
	  Desktop / Wide  the board as drawn (the blurred lobby fills the sides)
	  Console         the board × 0.92 (title-safe)
	  Tablet          as drawn; no description and no server line (both under 14 pt there)
	  Phone           re-flowed on the plan's 1097 × 507 canvas (an 844 × 390 pt phone): each group scaled and moved
	                  (Layout.Phone: scale, the group's anchor in board px, where it lands on the canvas), the list without
	                  its header and divider (pitch 85.4), the info panel shortened (the ring × 0.6 beside its kills, the
	                  stats up 130 px, the action button × 1.2), no server line, the toast at the top
	The rows window reaches Layout.RowsExtra px past the list's right edge on every device (the equipped check hangs over it).

	  Layout.mode(viewport, input) / Layout.input()      WeaponsFinalLayout's (a copy when that module is missing)
	  local L = Layout.new(board)                        records the authored geometry once (call it before anything moves)
	  L:apply(mode, viewport) -> spec                    idempotent; spec.Rows = the rows' numbers for the binder
	  L:box(inst) -> { x, y, w, h }                      an instance's design box in board px as now placed
	  L:restore()                                        the template as drawn
]]

local LobbyController = script.Parent

local FinalLayout: any = nil
do
	local module = LobbyController:FindFirstChild("WeaponsFinalLayout")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok and type(value) == "table" then
			FinalLayout = value
		end
	end
end

local Layout = {}
Layout.BoardSize = Vector2.new(1920, 1080)
Layout.ConsoleScale = 0.92
-- (2026-11-20, lobby UI scale pass W2; the user: "Make the console description bigger too") PLAN §6 "the description a
-- step bigger (+2 px)" on a TV: the description's box grows by this from its top-left (it is left-aligned, TextScaled),
-- so its lines draw 16 px at 1080p (14 before), 11 at 720p, 32 at 4K; it stays inside the title card
Layout.ConsoleDescription = Vector2.new(1.06, 1.15)
Layout.PhoneHeight = 500 -- pt: a touch screen shorter than this is a phone
Layout.WideAspect = 2
Layout.PhoneCanvas = Vector2.new(1097, 507)
Layout.RowsExtra = 36

-- PLAN §6 / the preview's layout("phone"): { scale, anchor x, anchor y (board px), canvas x, canvas y }
Layout.Phone = table.freeze({
	Heading = table.freeze({ 0.62, 962.5, 125, 548, 30 }),
	CloseBtn = table.freeze({ 0.72, 1794, 81, 994, 8 }),
	Tabs = table.freeze({ 1.04, 99.1, 143.8, 40, 74 }),
	Slots = table.freeze({ 0.72, 40, 202, 40, 138 }),
	List = table.freeze({ 0.773, 44, 335, 40, 230 }),
	Info = table.freeze({ 0.692, 1478.8, 211, 779, 74 }),
	Bar = table.freeze({ 0.66, 770, 946, 421, 423 }),
	Stage = table.freeze({ 0.5, 962, 548, 552, 240 }),
	PreviewBtn = table.freeze({ 1.0, 962, 772, 552, 382 }),
})
Layout.PhoneList = table.freeze({ PanelH = 356, TopPad = 22, BottomPad = 22, Pitch = 85.4 })
Layout.PhoneInfo = table.freeze({
	CardSY = 0.62,
	RingS = 0.6,
	RingCY = 370,
	KillsNowDelta = Vector2.new(12.3, -182.3),
	KillsGoalDelta = Vector2.new(-13.1, -182.1),
	DividerDY = -130.1,
	StatsDY = -130.1,
	ActionTop = 719.9,
	ActionS = 1.2,
	PanelTop = 296,
	PanelBottom = 832,
})
Layout.PhoneToast = table.freeze({ Scale = 0.62, Top = 118 })

------------------------------------------------------------------------------------------------
-- the mode (WeaponsFinalLayout's rule)
------------------------------------------------------------------------------------------------

function Layout.mode(viewport: Vector2, input: string?): string
	if FinalLayout ~= nil and type(FinalLayout.mode) == "function" then
		local ok, value = pcall(FinalLayout.mode, viewport, input)
		if ok and type(value) == "string" then
			return value
		end
	end
	local w, h = viewport.X, viewport.Y
	local i = if type(input) == "string" then string.lower(input) else ""
	if i == "touch" then
		return if h > 0 and h < Layout.PhoneHeight then "Phone" else "Tablet"
	elseif i == "gamepad" or i == "tenfoot" or i == "console" then
		return "Console"
	end
	if h > 0 and w / h > Layout.WideAspect then
		return "Wide"
	end
	return "Desktop"
end

function Layout.input(): string
	if FinalLayout ~= nil and type(FinalLayout.input) == "function" then
		local ok, value = pcall(FinalLayout.input)
		if ok and type(value) == "string" then
			return value
		end
	end
	local UserInputService = game:GetService("UserInputService")
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(last.Name, "Gamepad") ~= nil then
		return "Gamepad"
	end
	return "Keyboard"
end

------------------------------------------------------------------------------------------------
-- geometry
------------------------------------------------------------------------------------------------

export type Box = { x: number, y: number, w: number, h: number }
export type RowsSpec = {
	DesignW: number,
	DesignH: number,
	ParentH: number,
	TopPad: number,
	BottomPad: number,
	Pitch: number,
	RowLeft: number,
	RowW: number,
	RowH: number,
}

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, part in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

function Layout.new(board: GuiObject)
	local BOARD: Box = { x = 0, y = 0, w = Layout.BoardSize.X, h = Layout.BoardSize.Y }
	local auth: { [Instance]: { Pos: UDim2, Size: UDim2, Visible: boolean } } = {}
	for _, d in board:GetDescendants() do
		if d:IsA("GuiObject") then
			auth[d] = { Pos = d.Position, Size = d.Size, Visible = d.Visible }
		end
	end
	local aspect = board:FindFirstChildWhichIsA("UIAspectRatioConstraint")
	local authAspect = if aspect ~= nil then aspect.AspectRatio else 16 / 9
	local authBoard = { Pos = board.Position, Size = board.Size }
	local cur: { [Instance]: Box } = {} -- parents reshaped by a layout (the phone's list)
	local touched: { [Instance]: boolean } = {}

	local self: any = { Mode = "Desktop" }

	-- the authored box (board px), or the box a layout reshaped it to
	local function boxOf(inst: Instance, authored: boolean?): Box
		if inst == board then
			return BOARD
		end
		if not authored then
			local c = cur[inst]
			if c ~= nil then
				return c
			end
		end
		local parent = inst.Parent
		if parent == nil or not parent:IsA("GuiObject") then
			return BOARD
		end
		local p = boxOf(parent, authored)
		local a = auth[inst]
		local pos = if a ~= nil then a.Pos else (inst :: any).Position
		local size = if a ~= nil then a.Size else (inst :: any).Size
		local w, h = size.X.Scale * p.w, size.Y.Scale * p.h
		return { x = p.x + pos.X.Scale * p.w - w / 2, y = p.y + pos.Y.Scale * p.h - h / 2, w = w, h = h }
	end

	local function put(inst: Instance?, b: Box, parentBox: Box?)
		if inst == nil or not inst:IsA("GuiObject") then
			return
		end
		local p = parentBox or boxOf(inst.Parent :: Instance)
		if p.w <= 0 or p.h <= 0 then
			return
		end
		local g = inst :: GuiObject
		g.Position = UDim2.fromScale((b.x + b.w / 2 - p.x) / p.w, (b.y + b.h / 2 - p.y) / p.h)
		g.Size = UDim2.fromScale(b.w / p.w, b.h / p.h)
		touched[inst] = true
	end

	local function show(inst: Instance?, on: boolean)
		if inst ~= nil and inst:IsA("GuiObject") then
			inst.Visible = on
			touched[inst] = true
		end
	end

	local function shiftBox(b: Box, dx: number, dy: number): Box
		return { x = b.x + dx, y = b.y + dy, w = b.w, h = b.h }
	end

	local list = find(board, "List")
	local rows = find(board, "List.Rows")
	local info = find(board, "Info")

	local function rowsAttr(name: string, fallback: any): any
		local v = if rows ~= nil then rows:GetAttribute(name) else nil
		return if v ~= nil then v else fallback
	end

	local function baseRows(): RowsSpec
		local rb = if rows ~= nil then boxOf(rows, true) else { x = 44, y = 421, w = 420.8, h = 521.2 }
		local lb = if list ~= nil then boxOf(list, true) else { x = 44, y = 335, w = 420.8, h = 607 }
		local size = rowsAttr("RowSize", Vector2.new(332.1, 74.9))
		local top = rowsAttr("TopPad", 34.55)
		return {
			DesignW = rb.w + Layout.RowsExtra,
			DesignH = rb.h,
			ParentH = lb.h,
			TopPad = top,
			BottomPad = top,
			Pitch = rowsAttr("Pitch", 99.85),
			RowLeft = rowsAttr("RowLeft", 28.15),
			RowW = size.X,
			RowH = size.Y,
		}
	end

	function self.box(_self: any, inst: Instance): Box
		return boxOf(inst)
	end

	function self.authored(_self: any, inst: Instance): Box
		return boxOf(inst, true)
	end

	function self.restore(_self: any)
		for inst in touched do
			local a = auth[inst]
			if a ~= nil and inst.Parent ~= nil then
				local g = inst :: GuiObject
				g.Position = a.Pos
				g.Size = a.Size
				g.Visible = a.Visible
			end
		end
		table.clear(touched)
		table.clear(cur)
		board.Position = authBoard.Pos
		board.Size = authBoard.Size
		if aspect ~= nil then
			aspect.AspectRatio = authAspect
		end
		self.Mode = "Desktop"
	end

	-- phone: the canvas (1097 x 507 units) centred on the screen; a group's box -> the board's Scale
	local function phonePlace(inst: Instance?, b: Box, spec: { number }, viewport: Vector2)
		if inst == nil or not inst:IsA("GuiObject") then
			return
		end
		local cw, ch = Layout.PhoneCanvas.X, Layout.PhoneCanvas.Y
		local W, H = viewport.X, viewport.Y
		if W <= 1 or H <= 1 then
			W, H = cw, ch
		end
		local u = math.min(W / cw, H / ch)
		local ox, oy = (W - cw * u) / 2, (H - ch * u) / 2
		local s, ax, ay, x, y = spec[1], spec[2], spec[3], spec[4], spec[5]
		local cx, cy = x + (b.x - ax) * s, y + (b.y - ay) * s
		local w, h = b.w * s * u, b.h * s * u
		local px, py = ox + cx * u, oy + cy * u
		local g = inst :: GuiObject
		g.Position = UDim2.fromScale((px + w / 2) / W, (py + h / 2) / H)
		g.Size = UDim2.fromScale(w / W, h / H)
		touched[inst] = true
	end

	function self.apply(_self: any, mode: string, viewport: Vector2): { Mode: string, Rows: RowsSpec }
		self:restore()
		self.Mode = mode
		local spec = baseRows()
		local rb = if rows ~= nil then boxOf(rows, true) else nil
		if mode ~= "Phone" then
			if mode == "Console" then
				board.Size = UDim2.fromScale(Layout.ConsoleScale, Layout.ConsoleScale)
				local desc = find(board, "Info.TitleCard.Description")
				if desc ~= nil then
					local b = boxOf(desc, true)
					local g = Layout.ConsoleDescription
					put(desc, { x = b.x, y = b.y, w = b.w * g.X, h = b.h * g.Y }) -- restore() puts the authored box back
				end
			end
			if mode == "Tablet" then
				show(find(board, "Info.TitleCard.Description"), false)
				show(find(board, "Status"), false)
			end
			if rows ~= nil and rb ~= nil then
				put(rows, { x = rb.x, y = rb.y, w = rb.w + Layout.RowsExtra, h = rb.h })
			end
			return { Mode = mode, Rows = spec }
		end

		-- Phone (PLAN §6)
		local W, H = viewport.X, viewport.Y
		if aspect ~= nil and W > 1 and H > 1 then
			aspect.AspectRatio = W / H
		end
		board.Size = UDim2.fromScale(1, 1)
		show(find(board, "Status"), false)
		-- the list: no header / divider, the panel 356 px tall, rows at pitch 85.4
		local PL = Layout.PhoneList
		if list ~= nil then
			local lb = boxOf(list, true)
			local nb = { x = lb.x, y = lb.y, w = lb.w, h = PL.PanelH }
			for _, name in { "Panel", "Texture" } do
				local part = list:FindFirstChild(name)
				if part ~= nil then
					local pb = boxOf(part, true)
					put(part, { x = pb.x, y = nb.y + (pb.y - lb.y), w = pb.w, h = pb.h * PL.PanelH / lb.h }, nb)
				end
			end
			show(list:FindFirstChild("Header"), false)
			show(list:FindFirstChild("Divider"), false)
			if rows ~= nil and rb ~= nil then
				put(rows, { x = rb.x, y = nb.y, w = rb.w + Layout.RowsExtra, h = PL.PanelH }, nb)
			end
			cur[list] = nb
			spec.DesignH = PL.PanelH
			spec.ParentH = PL.PanelH
			spec.TopPad = PL.TopPad
			spec.BottomPad = PL.BottomPad
			spec.Pitch = PL.Pitch
		end
		-- the info panel (inside its own, unchanged frame)
		local PI = Layout.PhoneInfo
		if info ~= nil then
			local back = info:FindFirstChild("Back")
			if back ~= nil then
				local bb = boxOf(back, true)
				put(back, { x = bb.x, y = PI.PanelTop, w = bb.w, h = PI.PanelBottom - PI.PanelTop })
			end
			local card = find(info, "TitleCard.Card")
			if card ~= nil then
				local cb = boxOf(card, true)
				put(card, { x = cb.x, y = cb.y, w = cb.w, h = cb.h * PI.CardSY })
			end
			show(find(info, "TitleCard.Description"), false)
			local track = find(info, "Mastery.Track")
			if track ~= nil then
				local tb = boxOf(track, true)
				local rcx, rcy = tb.x + tb.w / 2, tb.y + tb.h / 2
				for _, name in { "Track", "Arc", "ArcHolder", "Tier" } do
					local part = find(info, "Mastery." .. name)
					if part ~= nil then
						local b = boxOf(part, true)
						local s = PI.RingS
						local bcx, bcy = b.x + b.w / 2, b.y + b.h / 2
						local ncx, ncy = rcx + (bcx - rcx) * s, PI.RingCY + (bcy - rcy) * s
						put(part, { x = ncx - b.w * s / 2, y = ncy - b.h * s / 2, w = b.w * s, h = b.h * s })
					end
				end
			end
			local now = find(info, "Mastery.KillsNow")
			if now ~= nil then
				put(now, shiftBox(boxOf(now, true), PI.KillsNowDelta.X, PI.KillsNowDelta.Y))
			end
			local goal = find(info, "Mastery.KillsGoal")
			if goal ~= nil then
				put(goal, shiftBox(boxOf(goal, true), PI.KillsGoalDelta.X, PI.KillsGoalDelta.Y))
			end
			local divider = find(info, "Mastery.Divider")
			if divider ~= nil then
				put(divider, shiftBox(boxOf(divider, true), 0, PI.DividerDY))
			end
			local stats = info:FindFirstChild("Stats")
			if stats ~= nil then
				put(stats, shiftBox(boxOf(stats, true), 0, PI.StatsDY))
			end
			local action = info:FindFirstChild("ActionBtn")
			if action ~= nil then
				local ab = boxOf(action, true)
				local s = PI.ActionS
				local cx, cy = ab.x + ab.w / 2, PI.ActionTop + ab.h / 2
				put(action, { x = cx - ab.w * s / 2, y = cy - ab.h * s / 2, w = ab.w * s, h = ab.h * s })
			end
		end
		-- the groups on the canvas
		for name, p in Layout.Phone do
			local group = board:FindFirstChild(name)
			if group ~= nil then
				phonePlace(group, boxOf(group), p, viewport)
			end
		end
		local toast = board:FindFirstChild("Toast")
		if toast ~= nil then
			local tb = boxOf(toast, true)
			local s = Layout.PhoneToast.Scale
			phonePlace(toast, tb, { s, tb.x, tb.y, Layout.PhoneCanvas.X / 2 - tb.w * s / 2, Layout.PhoneToast.Top }, viewport)
		end
		return { Mode = mode, Rows = spec }
	end

	return self
end

return table.freeze(Layout)
