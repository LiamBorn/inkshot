local M = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController:FindFirstChild("GamemodesSelector")
if M == nil then return "NO MODULE" end
local function sum(s) local h = 0 for i = 1, #s, 4096 do local t = { string.byte(s, i, math.min(i + 4095, #s)) } for _, b in ipairs(t) do h = (h * 31 + b) % 4294967296 end end return h end
local src = M.Source
if #src ~= 74761 or sum(src) ~= 2010699967 then return "LIVE CHANGED " .. #src .. " / " .. sum(src) end
local n = 0
local function rep(a, b) n += 1 local i, j = string.find(src, a, 1, true) if i == nil then error("miss " .. n) end if string.find(src, a, j + 1, true) then error("dup " .. n) end src = string.sub(src, 1, i - 1) .. b .. string.sub(src, j + 1) end
rep([=====[local PLAYER_LAYERS = { "Player1", "Player2", "Player3", "Player4" }
local DEDUPE = 0.6 -- s: an Activated right after a pointer press is the same press
]=====], [=====[local PLAYER_LAYERS = { "Player1", "Player2", "Player3", "Player4" }
local DEDUPE = 0.6 -- s: a second press of the same card / square this soon is the same press (a held or double click)
local SWITCH_DEFAULTS: { [string]: any } = { Backdrop = "Purple", HoverStyle = "Outline", OpenShine = true, ClickSplat = true,
	FlyIn = true, SearchChip = true, CloseX = "Touch", Copy = "Fixed", Matchmaking = true }
local POINTERS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.MouseButton2] = true, [Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true, [Enum.UserInputType.Touch] = true,
}
]=====])
rep([=====[	local function switch(name: string): any
		local defaults = { Backdrop = "Purple", HoverStyle = "Outline", OpenShine = true, ClickSplat = true, FlyIn = true,
			SearchChip = true, CloseX = "Touch", Copy = "Fixed", Matchmaking = true }
		return attr(gui, name, defaults[name])
	end]=====], [=====[	local function switch(name: string): any
		return attr(gui, name, SWITCH_DEFAULTS[name])
	end
	-- (review #2) an Activated that a mouse or touch press made: that press already ran on InputBegan (touch-down / mouse
	-- down, the plan's press); only pads, keys and UiFx.Activate press through Activated
	local function pointerInput(): boolean
		return running and POINTERS[UserInputService:GetLastInputType()] == true
	end]=====])
rep([=====[		if backdrop ~= nil then
			backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) else bdColor
		end]=====], [=====[		if backdrop ~= nil then
			-- (the UIGradient's colours multiply BackgroundColor3: white under the purple ramp; the template's #251A4B is
			-- the flat colour for "Figma")
			backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) elseif mode == "Purple" then Color3.new(1, 1, 1) else bdColor
		end]=====])
rep([=====[	local pressSquare: (sq: any, via: string) -> boolean
	local hoverSet: (name: string?, on: boolean) -> ()

	local function wireSquare(sq: any)
		local function enter()
			hoverSet(sq.Name, true)
		end
		local function leave()
			hoverSet(sq.Name, false)
		end]=====], [=====[	local pressSquare: (sq: any, via: string) -> boolean
	local hoverSet: (target: any, on: boolean) -> ()

	-- (review #7) a square is known by its object (PartyRow's PartyMember<n> names repeat after a leave and a join)
	local function wireSquare(sq: any)
		local function enter()
			hoverSet(sq.Inst, true)
		end
		local function leave()
			hoverSet(sq.Inst, false)
		end]=====])
rep([=====[			table.insert(sq.Conns, signal:Connect(function()
				pressSquare(sq, "activate")
			end))]=====], [=====[			table.insert(sq.Conns, signal:Connect(function()
				if not pointerInput() then
					pressSquare(sq, "activate")
				end
			end))]=====])
rep([=====[	local function rebuildSquares()
		if party == nil then
			return]=====], [=====[	local function rebuildSquares()
		if party == nil or self.Destroyed then
			return]=====])
rep([=====[				sqByInst[inst] = nil
				if self.HoverName == sq.Name then
					self.HoverName = nil
				end
				if self.FocusName == sq.Name then
					self.FocusName = nil
				end]=====], [=====[				sqByInst[inst] = nil
				if self.HoverName == inst then
					self.HoverName = nil
				end
				if self.FocusName == inst then
					self.FocusName = nil
				end
				if self.Lit == inst then
					self.Lit = nil
				end]=====])
rep([=====[		squares = list
		-- D12: keep the row centred (0.20 s Cubic Out) as heads come and go]=====], [=====[		squares = list
		-- (review #3) a square that shows while the screen is up (the "+" back at 3 / 4) pops in rather than staying at the
		-- first pose; before the reveal PlayEntrance brings it in with the rest
		if self.Phase == "Open" or (self.Phase == "Opening" and self.Revealed) then
			for _, sq in list do
				if sq.A:target() < 1 then
					sq.A:to(1, T.Open.SquareFade)
					sq.Dy:to(0, T.Open.SquareRise)
				end
			end
		end
		-- D12: keep the row centred (0.20 s Cubic Out) as heads come and go]=====])
rep([=====[	local function setRow(members: any)
		if type(members) == "table" then]=====], [=====[	local function setRow(members: any)
		if self.Destroyed then
			return
		end
		if type(members) == "table" then]=====])
rep([=====[	end
	local function squareNamed(name: string?): any
		for _, sq in sqByInst do]=====], [=====[	end
	-- a square by name (specs, Key / Press): the one in the row first (a leaving head can share the name a moment)
	local function squareNamed(name: string?): any
		for _, sq in squares do
			if sq.Name == name then
				return sq
			end
		end
		for _, sq in sqByInst do]=====])
rep([=====[	end
	local function light(name: string?, on: boolean)
		if name == nil then
			return
		end
		local c = cards[name]
		if c ~= nil then
			lightCard(c, on)
			return
		end
		local sq = squareNamed(name)
		if sq ~= nil then]=====], [=====[	end
	-- a lit / hovered / focused target is a card's name or a square's object
	local function sqOf(target: any): any
		if typeof(target) == "Instance" then
			return sqByInst[target]
		elseif type(target) == "string" and cards[target] == nil then
			return squareNamed(target)
		end
		return nil
	end
	local function targetOf(name: string?): any
		if name == nil or cards[name] ~= nil then
			return name
		end
		local sq = squareNamed(name)
		return if sq ~= nil then sq.Inst else nil
	end
	local function nameOf(target: any): string?
		return if typeof(target) == "Instance" then target.Name else target
	end
	local function light(target: any, on: boolean)
		if target == nil then
			return
		end
		local c = if type(target) == "string" then cards[target] else nil
		if c ~= nil then
			lightCard(c, on)
			return
		end
		local sq = sqOf(target)
		if sq ~= nil then]=====])
rep([=====[		light(want, true)
		if want ~= nil and cards[want] ~= nil then
			self.LastCard = want
			relink()
		end
	end
	hoverSet = function(name: string?, on: boolean)
		if on then]=====], [=====[		light(want, true)
		if type(want) == "string" and cards[want] ~= nil then
			self.LastCard = want
			relink()
		end
	end
	hoverSet = function(target: any, on: boolean)
		if on then]=====])
rep([=====[			end
			self.HoverName = name
		elseif self.HoverName == name then
			self.HoverName = nil
		end
		relight()
	end
	local function selectable(name: string?): GuiObject?
		if name == nil then
			return nil
		end
		local c = cards[name]
		if c ~= nil then
			return c.Inst
		end
		local sq = squareNamed(name)
		return if sq ~= nil then sq.Hit else nil
	end
	local function setFocus(name: string?, select: boolean)
		self.FocusName = name
		if select and running then
			local target = selectable(name)
			if target ~= nil and GuiService.SelectedObject ~= target then
				pcall(function()
					GuiService.SelectedObject = target
				end)]=====], [=====[			end
			self.HoverName = target
		elseif self.HoverName == target then
			self.HoverName = nil
		end
		relight()
	end
	local function selectable(target: any): GuiObject?
		if target == nil then
			return nil
		end
		local c = if type(target) == "string" then cards[target] else nil
		if c ~= nil then
			return c.Inst
		end
		local sq = sqOf(target)
		return if sq ~= nil then sq.Hit else nil
	end
	local function setFocus(target: any, select: boolean)
		self.FocusName = target
		if select and running then
			local object = selectable(target)
			if object ~= nil and GuiService.SelectedObject ~= object then
				pcall(function()
					GuiService.SelectedObject = object
				end)]=====])
rep([=====[			if sq ~= nil then
				setFocus(sq.Name, false)
			end]=====], [=====[			if sq ~= nil then
				setFocus(sq.Inst, false)
			end]=====])
rep([=====[		end
		local now = os.clock()
		if via == "activate" and now - (c.PointerAt or -math.huge) < DEDUPE then
			return false
		end
		if via == "pointer" then
			c.PointerAt = now
		end
		log(self.Pressed, name .. ":" .. via)]=====], [=====[		end
		-- (review #2) one press per DEDUPE s from real input (a held click's late Activated, a double click): a second
		-- press of the searched card would stop the search it just started. Press() (specs, DevBridge) is never folded.
		local now = os.clock()
		if via ~= "press" and now - (c.PressAt or -math.huge) < DEDUPE then
			return false
		end
		c.PressAt = now
		log(self.Pressed, name .. ":" .. via)]=====])
rep([=====[		if sq == nil then
			-- PartyRow's own PartyHit (a head): the press already ran from its pointer / A; else play it on the lit square
			if now - (self.SquarePressAt or -math.huge) < DEDUPE then
				return
			end
			local target = squareNamed(self.Lit) or squareNamed(self.FocusName) or squares[1]
			if target ~= nil then]=====], [=====[		if sq == nil then
			-- PartyRow's own PartyHit (a head): a mouse / touch press already ran from its InputBegan; a pad's A plays it on
			-- the lit square
			if pointerInput() or now - (self.SquarePressAt or -math.huge) < DEDUPE then
				return
			end
			local target = sqOf(self.Lit) or sqOf(self.FocusName) or squares[1]
			if target ~= nil then]=====])
rep([=====[		local now = os.clock()
		if via == "activate" and now - (sq.PointerAt or -math.huge) < DEDUPE then
			return false
		end
		if via == "pointer" then
			sq.PointerAt = now
		end
		self.SquarePressAt = now]=====], [=====[		local now = os.clock()
		if via ~= "press" and now - (sq.PressAt or -math.huge) < DEDUPE then
			return false
		end
		sq.PressAt = now
		self.SquarePressAt = now]=====])
rep([=====[			local size = Layout.SQUARES.Size
			splat(party, Vector2.new(x, y), T.Ink.SquareSizeOfSize * size, T.Ink.SquareColor, 3, sq.Inst.ZIndex - 1)
		end]=====], [=====[			local size = Layout.SQUARES.Size
			-- (review #8) under every square, not only the pressed one
			local zMin = sq.Inst.ZIndex
			for _, other in sqByInst do
				zMin = math.min(zMin, other.Inst.ZIndex)
			end
			splat(party, Vector2.new(x, y), T.Ink.SquareSizeOfSize * size, T.Ink.SquareColor, 3, zMin - 1)
		end]=====])
rep([=====[		searchAtRest()
		W.Force = true]=====], [=====[		searchAtRest()
		-- (review #5) the Dim blur goes now: a hidden screen renders nothing more
		if blur ~= nil then
			W:put(blur, "Size", 0)
		end
		W.Force = true]=====])
rep([=====[		clock:after(backAt, function()
			if self.Phase == "Closing" and type(actions.Back) == "function" then
				pcall(actions.Back)]=====], [=====[		clock:after(backAt, function()
			-- (review #4) not when something else already hid the screen (it would pop that screen instead)
			if self.Phase == "Closing" and not self.ResetPending and type(actions.Back) == "function" then
				pcall(actions.Back)]=====])
rep([=====[		local now = self.ServerNow
		local text = if type(started) == "number" and type(now) == "number" then Kit.elapsed(now - started) else "0:00"
		W:put(chip.Clock, "Text", text)
	end]=====], [=====[		local now = self.ServerNow
		local secs = if type(started) == "number" and type(now) == "number" then math.max(0, math.floor(now - started + 1e-6)) else 0
		-- (the text is formatted only when the whole second or the card changes)
		if secs ~= self.ClockSecs or chip ~= self.ClockChip then
			self.ClockSecs, self.ClockChip = secs, chip
			W:put(chip.Clock, "Text", Kit.elapsed(secs))
		end
	end]=====])
rep([=====[		local wasBusy = clock:busy()
		clock:step(math.max(0, dt))]=====], [=====[		local wasBusy = clock:busy()
		local hiddenClose = self.Phase == "Closing" and self.ResetPending
		clock:step(math.max(0, dt))]=====])
rep([=====[		transWas = trans
		if wasBusy or clock:busy() or W.Force or self.Dirty then
			render()
		end
		W.Force = false
		self.Dirty = false
		tickClock()
	end]=====], [=====[		transWas = trans
		-- (review #1) a close that just finished on a hidden screen: its values went to rest, but UiScreens' Pop out may
		-- still show the gui for a frame or two, so nothing is drawn (the next Prepare writes everything)
		local quiet = hiddenClose and self.Phase == "Hidden"
		if not quiet and (wasBusy or clock:busy() or W.Force or self.Dirty) then
			render()
		end
		W.Force = false
		self.Dirty = false
		if not quiet then
			tickClock()
		end
	end]=====])
rep([=====[		table.insert(conns, signal:Connect(function()
			pressCard(c.Name, "activate")
		end))]=====], [=====[		table.insert(conns, signal:Connect(function()
			if not pointerInput() then
				pressCard(c.Name, "activate")
			end
		end))]=====])
rep([=====[			self.LastRefused = nil
		end
		self.Dirty = true
	end
	function self.SetSearching(_: any, queueId: string?, _text: string?)]=====], [=====[			self.LastRefused = nil
		end
		-- (no forced redraw on the 4 Hz feed: a change of search moves its chips, which redraws; the clock ticks itself)
	end
	function self.SetSearching(_: any, queueId: string?, _text: string?)]=====])
rep([=====[			end
			if cards[target] ~= nil then
				return pressCard(target, "key")
			end
			return pressSquare(squareNamed(target), "key")
		elseif name == "Cancel" then]=====], [=====[			end
			if type(target) == "string" and cards[target] ~= nil then
				return pressCard(target, "key")
			end
			return pressSquare(sqOf(target), "key")
		elseif name == "Cancel" then]=====])
rep([=====[	function self.Hover(_: any, name: string?)
		if name == nil then
			self.HoverName = nil
			relight()
			return
		end
		self.HoverName = name
		relight()
	end

	function self.Focus(_: any, name: string?): boolean
		if name ~= nil and cards[name] == nil and squareNamed(name) == nil then
			return false
		end
		setFocus(name, true)
		return true]=====], [=====[	function self.Hover(_: any, name: string?)
		self.HoverName = targetOf(name)
		relight()
	end

	function self.Focus(_: any, name: string?): boolean
		local target = targetOf(name)
		if name ~= nil and target == nil then
			return false
		end
		setFocus(target, true)
		return true]=====])
rep([=====[			Revealed = self.Revealed,
			Focus = self.FocusName,
			Hover = self.HoverName,
			Lit = self.Lit,
			Searching = if self.SearchCard ~= nil then cards[self.SearchCard].QueueId else nil,]=====], [=====[			Revealed = self.Revealed,
			Focus = nameOf(self.FocusName),
			Hover = nameOf(self.HoverName),
			Lit = nameOf(self.Lit),
			Searching = if self.SearchCard ~= nil then cards[self.SearchCard].QueueId else nil,]=====])
if #src ~= 78496 or sum(src) ~= 1667361710 then return "RESULT " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src) if not f then return "COMPILE " .. tostring(err) end
M.Source = src
return "OK " .. n .. " hunks; " .. #M.Source .. " / " .. sum(M.Source)
