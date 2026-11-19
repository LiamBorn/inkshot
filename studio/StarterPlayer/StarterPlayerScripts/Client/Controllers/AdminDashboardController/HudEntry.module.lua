--!strict
--[[
	AdminDashboardController.HudEntry: the ways in from the HUD (admin dashboard, 2026-10-14; PLAN C7).
	* Lobby: the gold Admin badge (the dashboard template's AdminBadge) left of the lobby gear
	  (LobbyScreen ... LobbySettingsBtn), with "]" under it like the gear's "K" and a red count of the powers that
	  are on. It follows the gear's size, place and visibility, and steps aside while the dashboard is open.
	* Match: an "Admin ]" row cloned from the HUD's own "Lobby L" row (GameplayHUDScreen ... Controls.LobbyKey), in the
	  first free row slot next to it (below it on the GameplayNew HUD), with a lime "N ON" chip (the template's
	  OnChip). Touch: the row stays, without its keycap.
	Both are put in at runtime (the live HUD templates are untouched) and put back if a HUD is rebuilt.
	HudEntry.new(view, onToggle) -> hud; hud:Step(dt, open, count); hud:KeyPressed(); hud:Inspect(); hud:Destroy()
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudEntry = {}
HudEntry.__index = HudEntry

local function clamp(x: number, a: number, b: number): number
	return math.max(a, math.min(b, x))
end
local function punch(t: number, peak: number): number
	if t <= 0 or t >= 0.22 then
		return 1
	end
	if t < 0.06 then
		return 1 + (peak - 1) * (1 - (1 - t / 0.06) ^ 4)
	end
	return peak + (1 - peak) * (1 - (1 - (t - 0.06) / 0.16) ^ 3)
end
local function press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return 1 - 0.07 * (t / 0.05)
	elseif t < 0.12 then
		return 0.93 + 0.13 * ((t - 0.05) / 0.07)
	end
	return 1.06 - 0.06 * ((t - 0.12) / 0.14)
end
local function ease(v: number, target: number, dt: number, tau: number): number
	return v + (target - v) * (1 - math.exp(-dt / (tau / 3)))
end

function HudEntry.new(view: any, onToggle: () -> ()): any
	local self = setmetatable({}, HudEntry) :: any
	self.View = view
	self.OnToggle = onToggle
	self.T = 0
	self.Check = 0
	self.Hover = 0
	self.HoverTarget = 0
	self.RowHover = 0
	self.RowHoverTarget = 0
	self.Count = 0
	self.CountAt = -99
	self.PressAt = -99
	self.KeyAt = -99
	self.Open = 0
	self.Connections = { Lobby = {}, Match = {} } -- (review fix 2026-10-14) per injection, cleared when it is redone
	self.BadgeTemplate = view.Board:FindFirstChild("AdminBadge")
	self.ChipTemplate = view.Board:FindFirstChild("OnChip")
	return self
end

function HudEntry:_track(group: string, c: RBXScriptConnection)
	table.insert(self.Connections[group], c)
end

function HudEntry:_drop(group: string)
	for _, c in self.Connections[group] do
		c:Disconnect()
	end
	table.clear(self.Connections[group])
end

function HudEntry:_injectLobby(playerGui: Instance)
	-- (2026-11-12, audit client_ui_meta#28) a direct child first: the recursive search walked all of PlayerGui each time
	local lobby = playerGui:FindFirstChild("LobbyScreen") or playerGui:FindFirstChild("LobbyScreen", true)
	local gear = lobby and lobby:FindFirstChild("LobbySettingsBtn", true)
	if not gear or not self.BadgeTemplate then
		return
	end
	if self.Badge and self.Badge.Parent == gear.Parent then
		return
	end
	if self.Badge then
		self.Badge:Destroy()
	end
	self:_drop("Lobby")
	local badge = self.BadgeTemplate:Clone()
	badge.Name = "AdminDashBtn"
	badge.Visible = true
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.ZIndex = gear.ZIndex
	local scale = Instance.new("UIScale")
	scale.Parent = badge
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.41)
	hit.Size = UDim2.fromScale(1, 0.72)
	hit.ZIndex = 10
	hit.Parent = badge
	self:_track("Lobby", hit.Activated:Connect(function()
		self.PressAt = self.T
		self.OnToggle()
	end))
	self:_track("Lobby", hit.MouseEnter:Connect(function()
		self.HoverTarget = 1
	end))
	self:_track("Lobby", hit.MouseLeave:Connect(function()
		self.HoverTarget = 0
	end))
	badge.Parent = gear.Parent
	self.Badge, self.BadgeScale, self.Gear = badge, scale, gear
end

function HudEntry:_injectMatch(playerGui: Instance)
	local hud = playerGui:FindFirstChild("GameplayHUDScreen") or playerGui:FindFirstChild("GameplayHUDScreen", true) -- (meta#28)
	local lobbyRow = hud and hud:FindFirstChild("LobbyKey", true)
	if not lobbyRow then
		return
	end
	if self.Row and self.Row.Parent == lobbyRow.Parent then
		return
	end
	if self.Row then
		self.Row:Destroy()
	end
	self:_drop("Match")
	-- (live check 2026-10-14) a free slot in the Lobby row's column: the GameplayNew HUD put "Inspect V" right above
	-- "Lobby L", where this row used to go. Tried in order: below Lobby, above Lobby, below the lowest row, above the
	-- highest; the step is the gap to Lobby's nearest neighbour (0.2655 in both HUDs).
	local ly = lobbyRow.Position.Y.Scale
	local ys: { number } = {}
	for _, sib in lobbyRow.Parent:GetChildren() do
		if sib ~= lobbyRow and sib.Name ~= "AdminKey" and sib:IsA("GuiObject")
			and math.abs(sib.Position.X.Scale - lobbyRow.Position.X.Scale) < 0.25 then
			table.insert(ys, sib.Position.Y.Scale)
		end
	end
	local stepY = 0.2655
	local nearest = math.huge
	for _, y in ys do
		local d = math.abs(y - ly)
		if d > 0.02 and d < nearest then
			nearest = d
		end
	end
	if nearest < math.huge then
		stepY = nearest
	end
	local function free(y: number): boolean
		for _, o in ys do
			if math.abs(o - y) < stepY * 0.5 then
				return false
			end
		end
		return true
	end
	local low, high = ly, ly
	for _, y in ys do
		low, high = math.max(low, y), math.min(high, y)
	end
	local slotY = low + stepY
	for _, y in { ly + stepY, ly - stepY, low + stepY, high - stepY } do
		if free(y) then
			slotY = y
			break
		end
	end
	local row = lobbyRow:Clone()
	row.Name = "AdminKey"
	row.Position = UDim2.new(lobbyRow.Position.X.Scale, lobbyRow.Position.X.Offset, slotY, lobbyRow.Position.Y.Offset)
	for _, d in row:GetDescendants() do
		if d:IsA("TextLabel") then
			if d.Text == "Lobby" then
				d.Text = "Admin"
			elseif d.Parent and d.Parent.Name == "Keycap" then
				d.Text = "]"
			end
		end
	end
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local hit = row:FindFirstChild("Hit")
	if hit and hit:IsA("GuiButton") then
		self:_track("Match", hit.Activated:Connect(function()
			self.PressAt = self.T
			self.OnToggle()
		end))
		self:_track("Match", hit.MouseEnter:Connect(function()
			self.RowHoverTarget = 1
		end))
		self:_track("Match", hit.MouseLeave:Connect(function()
			self.RowHoverTarget = 0
		end))
	end
	local chip = self.ChipTemplate and self.ChipTemplate:Clone()
	if chip then
		chip.Name = "OnChip"
		chip.Visible = false
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		local cs = Instance.new("UIScale")
		cs.Parent = chip
		chip.Parent = row
		self.ChipScale = cs
	end
	row.Parent = lobbyRow.Parent
	self.Row, self.RowScale, self.LobbyRow, self.Chip = row, scale, lobbyRow, chip
end

function HudEntry:KeyPressed()
	self.KeyAt = self.T
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#28) the badge's and the row's parts, found once instead of every frame:
-- a cached part that left its parent (or was never found) is looked up again, so a rebuilt badge is picked up as before
local KIDS: { [Instance]: { [string]: Instance } } = setmetatable({}, { __mode = "k" }) :: any
local function kid(parent: Instance, name: string): Instance?
	local byName = KIDS[parent]
	if byName == nil then
		byName = {}
		KIDS[parent] = byName
	end
	local found = byName[name]
	if found == nil or found.Parent ~= parent then
		found = parent:FindFirstChild(name)
		byName[name] = found
	end
	return found
end
local KID_CLASSES: { [Instance]: { [string]: Instance } } = setmetatable({}, { __mode = "k" }) :: any
local function kidOfClass(parent: Instance, class: string): Instance?
	local byClass = KID_CLASSES[parent]
	if byClass == nil then
		byClass = {}
		KID_CLASSES[parent] = byClass
	end
	local found = byClass[class]
	if found == nil or found.Parent ~= parent then
		found = parent:FindFirstChildOfClass(class)
		byClass[class] = found
	end
	return found
end

function HudEntry:Step(dt: number, open: boolean, count: number)
	self.T += dt
	local t = self.T
	self.Check -= dt
	if self.Check <= 0 then
		self.Check = 1
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			self:_injectLobby(pg)
			self:_injectMatch(pg)
		end
	end
	if count ~= self.Count then
		self.Count = count
		self.CountAt = t
	end
	self.Open = ease(self.Open, if open then 1 else 0, dt, 0.25)
	local keyboard = UserInputService.KeyboardEnabled
	-- lobby badge
	local badge, gear = self.Badge, self.Gear
	if badge and gear and badge.Parent then
		self.Hover = ease(self.Hover, self.HoverTarget, dt, if self.HoverTarget > self.Hover then 0.1 else 0.14)
		local h = self.Hover
		local gw = gear.AbsoluteSize.X
		local bw = 1.27 * gw
		local bh = bw * 146 / 108
		local bob = math.sin(t * 2.2) * 1.5 * (gw / 85)
		badge.Size = UDim2.fromOffset(bw, bh)
		badge.Position = UDim2.new(gear.Position.X.Scale, gear.Position.X.Offset - 1.54 * gw,
			gear.Position.Y.Scale, gear.Position.Y.Offset + (13 / 146) * bh + bob - 4 * h * (gw / 85))
		badge.Rotation = -6 * h
		local face = kid(gear, "Face")
		local gearAlpha = if face and face:IsA("ImageLabel") then 1 - face.ImageTransparency else 1
		local alpha = clamp(gearAlpha * (1 - self.Open), 0, 1)
		badge.Visible = gear.Visible and alpha > 0.01
		self.BadgeScale.Scale = (1 + 0.07 * h) * press(t - self.PressAt) * (1 - 0.3 * self.Open)
		local art = kid(badge, "Art")
		if art then
			art.ImageTransparency = 1 - alpha
		end
		local key = kid(badge, "KeyHint")
		if key then
			key.Visible = keyboard
			key.TextTransparency = 1 - alpha
			local st = kidOfClass(key, "UIStroke")
			if st then
				st.Transparency = 1 - alpha
			end
		end
		local c = kid(badge, "Count")
		if c then
			c.Visible = count > 0
			c.BackgroundTransparency = 1 - alpha
			local st = kidOfClass(c, "UIStroke")
			if st then
				st.Transparency = 1 - alpha
			end
			local num = kid(c, "Number")
			if num then
				-- (2026-11-13, round 4 perf) the text only when the count (or the label: a rebuilt badge) changed; HudEntry is its only writer
				if self.NumShown ~= count or self.NumLabel ~= num then
					self.NumShown, self.NumLabel = count, num
					num.Text = tostring(count)
				end
				num.TextTransparency = 1 - alpha
			end
			local us = kidOfClass(c, "UIScale")
			if us == nil then
				us = Instance.new("UIScale")
				us.Parent = c
			end
			us.Scale = punch(t - self.CountAt, 1.35)
		end
	end
	-- match row
	local row, lobbyRow = self.Row, self.LobbyRow
	if row and lobbyRow and row.Parent then
		self.RowHover = ease(self.RowHover, self.RowHoverTarget, dt, 0.12)
		local touch = UserInputService.TouchEnabled and not keyboard
		row.Visible = lobbyRow.Visible or touch
		self.RowScale.Scale = (1 + 0.04 * self.RowHover) * press(t - self.PressAt)
		local cap = kid(row, "Keycap")
		if cap then
			cap.Visible = not touch
			local sink = clamp(1 - (t - self.KeyAt) / 0.18, 0, 1)
			cap.Position = UDim2.new(cap.Position.X.Scale, 0, cap.Position.Y.Scale, 3 * sink)
		end
		local chip = self.Chip
		if chip then
			chip.Visible = count > 0
			if count > 0 then
				local label = kid(chip, "Label")
				if label then
					label.Text = string.format("%d ON", count)
				end
				-- left of the "Admin" text, the row's height
				local text = row:FindFirstChild("Text", true)
				local rh = row.AbsoluteSize.Y
				local ch = rh * 0.62
				local cw = ch * 80 / 30
				local left = row.AbsolutePosition.X
				if text and text:IsA("TextLabel") then
					local x0 = text.AbsolutePosition.X
					if text.TextXAlignment == Enum.TextXAlignment.Right then
						x0 = text.AbsolutePosition.X + text.AbsoluteSize.X - text.TextBounds.X
					elseif text.TextXAlignment == Enum.TextXAlignment.Center then
						x0 = text.AbsolutePosition.X + (text.AbsoluteSize.X - text.TextBounds.X) / 2
					end
					left = x0
				end
				chip.Size = UDim2.fromOffset(cw, ch)
				chip.Position = UDim2.fromOffset(left - row.AbsolutePosition.X - 10 - cw / 2, rh / 2)
				self.ChipScale.Scale = punch(t - self.CountAt, 1.3)
			end
		end
	end
end

function HudEntry:Inspect(): { [string]: any }
	return {
		Badge = self.Badge ~= nil and self.Badge.Parent ~= nil,
		BadgeVisible = self.Badge ~= nil and self.Badge.Visible,
		Row = self.Row ~= nil and self.Row.Parent ~= nil,
		RowVisible = self.Row ~= nil and self.Row.Visible,
		Count = self.Count,
	}
end

function HudEntry:Destroy()
	self:_drop("Lobby")
	self:_drop("Match")
	if self.Badge then
		self.Badge:Destroy()
	end
	if self.Row then
		self.Row:Destroy()
	end
end

return HudEntry
