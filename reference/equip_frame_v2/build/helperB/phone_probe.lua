--!strict
--[[
	Equip frame v2: phone layout probe (helper B, 2026-10-14; reference/equip_frame_v2/PLAN.md §10.3, §11). Edit mode,
	no rendering needed, changes nothing in the place.

	Clones StarterGui.UI.Drafts.EquipScreen_V2 into ServerStorage, applies its phone layout the way the binder does
	(each Board child's TouchPosition / TouchSize / TouchHidden) and measures every part in design px (the 1920x1080
	board) from the Scale chain. Checks:
	  * off-board: a part's drawn extent (itself + visible descendants, clipped by ClipsDescendants) leaves the board;
	  * overlaps between the top-level parts' extents (the picking ring Outline may cover the slots, Tab and SkipTag;
	    SkipTag, hidden in the template, is measured where it shows);
	  * button hit areas: UiFx grows a button to MinTouchSize (44 px) per side on touch devices; a hit area must stay on
	    the board and off the other parts;
	  * respawn death card (x 600-1440, y from 690): nothing but the join-only SpawnBtn / BackBtn may reach into it,
	    with each part at its largest motion scale (PLAN §8: tiles 1.10, slots 1.18 land punch, Save 1.10, cards 1.07,
	    Back 1.05, ring 1.10). At respawn SaveBtn is centred (x 960) at 1 / 0.92 of its join size (PLAN C3);
	  * tile re-centring for 1-5 choices at Choices.TouchSpacing (no two tiles meet, the row stays in Choices);
	  * the smallest tile / slot / card / button on the iPhone SE (667x375: 1 design px = 375 / 1080 px).
	Information rows (not pass / fail): the same with Roblox's 58 px top bar (Common.fitScreenTopbar shrinks the
	frame's Screen to 317 px, the death screen keeps its size: the card then starts at board y ~619, x ~534-1527),
	and the desktop layout. The clone is destroyed at the end.
]]

local W, H = 1920, 1080
local MIN_TAP = 44 -- UiFx.MinTouchSize default (px)
local SE_X, SE_Y = 667, 375
local INSET = 58 -- Roblox's top bar on a phone (px)

type Box = { X0: number, Y0: number, X1: number, Y1: number }
type Zone = { X0: number, X1: number, Y: number }

local DEATH: Zone = { X0 = 600, X1 = 1440, Y = 690 }
local JOIN_ONLY = { SpawnBtn = true, BackBtn = true }
local RING_COVERS = { Slot1 = true, Slot2 = true, Slot3 = true, Slot4 = true, Tab = true, SkipTag = true }
local SHOWN_BY_BINDER = { SkipTag = true } -- hidden in the template, measured where it appears
local TEMPLATES = { Looks = true } -- hidden faces the binder clones: never shown

local function motionScale(name: string): number
	if string.match(name, "^Tile%d$") then
		return 1.10
	elseif string.match(name, "^Loadout%d$") then
		return 1.07
	elseif string.match(name, "^Slot%d$") then
		return 1.18
	elseif name == "SaveBtn" or name == "SpawnBtn" or name == "Outline" then
		return 1.10
	elseif name == "BackBtn" then
		return 1.05
	end
	return 1
end

local function box(x0: number, y0: number, x1: number, y1: number): Box
	return { X0 = x0, Y0 = y0, X1 = x1, Y1 = y1 }
end
local function union(a: Box, b: Box): Box
	return box(math.min(a.X0, b.X0), math.min(a.Y0, b.Y0), math.max(a.X1, b.X1), math.max(a.Y1, b.Y1))
end
local function intersect(a: Box, b: Box): Box?
	local x0, y0, x1, y1 = math.max(a.X0, b.X0), math.max(a.Y0, b.Y0), math.min(a.X1, b.X1), math.min(a.Y1, b.Y1)
	if x1 - x0 <= 0.5 or y1 - y0 <= 0.5 then
		return nil
	end
	return box(x0, y0, x1, y1)
end
local function scaleAbout(b: Box, k: number): Box
	local cx, cy = (b.X0 + b.X1) / 2, (b.Y0 + b.Y1) / 2
	return box(cx + (b.X0 - cx) * k, cy + (b.Y0 - cy) * k, cx + (b.X1 - cx) * k, cy + (b.Y1 - cy) * k)
end
local function grow(b: Box, minW: number, minH: number): Box
	local cx, cy = (b.X0 + b.X1) / 2, (b.Y0 + b.Y1) / 2
	local w, h = math.max(b.X1 - b.X0, minW), math.max(b.Y1 - b.Y0, minH)
	return box(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
end
local function fmt(b: Box): string
	return string.format("x %.0f-%.0f y %.0f-%.0f", b.X0, b.X1, b.Y0, b.Y1)
end

-- an object's box in design px from its parent's (Scale only: the probe counts any Offset as an error)
local offsets = 0
local function boxOf(object: GuiObject, parent: Box): Box
	if object.Position.X.Offset ~= 0 or object.Position.Y.Offset ~= 0 or object.Size.X.Offset ~= 0 or object.Size.Y.Offset ~= 0 then
		offsets += 1
	end
	local pw, ph = parent.X1 - parent.X0, parent.Y1 - parent.Y0
	local w, h = object.Size.X.Scale * pw, object.Size.Y.Scale * ph
	local cx = parent.X0 + object.Position.X.Scale * pw + (0.5 - object.AnchorPoint.X) * w
	local cy = parent.Y0 + object.Position.Y.Scale * ph + (0.5 - object.AnchorPoint.Y) * h
	return box(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
end

-- the drawn extent: the object and its visible descendants (clipped), each at its motion scale when `motion`
local function extent(object: GuiObject, own: Box, clip: Box?, motion: boolean): Box?
	local e: Box? = if clip ~= nil then intersect(own, clip) else own
	local childClip = clip
	if object.ClipsDescendants then
		childClip = if clip ~= nil then intersect(clip, own) else own
	end
	for _, child in object:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			local ce = extent(child, boxOf(child, own), childClip, motion)
			if ce ~= nil then
				e = if e ~= nil then union(e :: Box, ce) else ce
			end
		end
	end
	if motion and e ~= nil then
		local k = motionScale(object.Name)
		if k ~= 1 then
			e = scaleAbout(e :: Box, k)
		end
	end
	return e
end

-- the buttons under `object` (itself included) with their boxes
local function buttons(object: GuiObject, own: Box, list: { { Name: string, Box: Box, Top: string } }, top: string)
	if object:IsA("GuiButton") then
		table.insert(list, { Name = object.Name, Box = own, Top = top })
	end
	for _, child in object:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			buttons(child, boxOf(child, own), list, top)
		end
	end
end

type Part = { Name: string, Object: GuiObject, Box: Box, Rest: Box, Motion: Box }

local function measure(board: Frame, respawn: boolean): { Part }
	local boardBox = box(0, 0, W, H)
	local parts: { Part } = {}
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") and not TEMPLATES[child.Name] and (child.Visible or SHOWN_BY_BINDER[child.Name]) then
			if not (respawn and JOIN_ONLY[child.Name]) then
				local own = boxOf(child, boardBox)
				if respawn and child.Name == "SaveBtn" then
					local cy, w, h = (own.Y0 + own.Y1) / 2, (own.X1 - own.X0) / 0.92, (own.Y1 - own.Y0) / 0.92
					own = box(960 - w / 2, cy - h / 2, 960 + w / 2, cy + h / 2)
				end
				-- a respawn SaveBtn is measured from its centred box: its children follow the box
				local rest = extent(child, own, nil, false) :: Box
				local moving = extent(child, own, nil, true) :: Box
				table.insert(parts, { Name = child.Name, Object = child, Box = own, Rest = rest, Motion = moving })
			end
		end
	end
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	return parts
end

-- one layout's checks; `px` = screen px per design px, `zone` = the death card in board px, `phone`: the Touch* layout
local function check(board: Frame, px: number, zone: Zone, phone: boolean): ({ string }, { string }, { [string]: number })
	local issues: { string } = {}
	local notes: { string } = {}
	local smallest: { [string]: number } = {}
	local join = measure(board, false)
	local respawn = measure(board, true)
	local boardBox = box(0, 0, W, H)
	-- off-board and overlaps (join has every part; respawn only moves SaveBtn)
	for _, set in { { "join", join }, { "respawn", respawn } } do
		local label, parts = set[1] :: string, set[2] :: { Part }
		for i, a in parts do
			if a.Rest.X0 < -0.5 or a.Rest.Y0 < -0.5 or a.Rest.X1 > W + 0.5 or a.Rest.Y1 > H + 0.5 then
				table.insert(issues, label .. ": " .. a.Name .. " leaves the board (" .. fmt(a.Rest) .. ")")
			end
			for j = i + 1, #parts do
				local b = parts[j]
				local ring = (a.Name == "Outline" and RING_COVERS[b.Name]) or (b.Name == "Outline" and RING_COVERS[a.Name])
				local hit = intersect(a.Rest, b.Rest)
				if hit ~= nil and not ring then
					table.insert(issues, string.format("%s: %s and %s overlap (%s)", label, a.Name, b.Name, fmt(hit :: Box)))
				end
			end
		end
		-- hit areas
		local list: { { Name: string, Box: Box, Top: string } } = {}
		for _, part in parts do
			buttons(part.Object, part.Box, list, part.Name)
		end
		for _, button in list do
			local w, h = (button.Box.X1 - button.Box.X0) * px, (button.Box.Y1 - button.Box.Y0) * px
			local kind = if string.match(button.Name, "^Tile%d$") then "tile"
				elseif string.match(button.Name, "^Slot%d$") then "slot"
				elseif string.match(button.Name, "^Loadout%d$") then "card"
				else button.Name
			smallest[kind] = math.min(smallest[kind] or math.huge, w, h)
			local hitBox = grow(button.Box, MIN_TAP / px, MIN_TAP / px)
			if intersect(hitBox, boardBox) == nil or hitBox.X0 < -0.5 or hitBox.Y0 < -0.5 or hitBox.X1 > W + 0.5 or hitBox.Y1 > H + 0.5 then
				table.insert(issues, label .. ": " .. button.Name .. " hit area leaves the board (" .. fmt(hitBox) .. ")")
			end
			if w < MIN_TAP or h < MIN_TAP then
				for _, other in parts do
					local ring = other.Name == "Outline" and RING_COVERS[button.Top]
					if other.Name ~= button.Top and not ring then
						local hit = intersect(hitBox, other.Rest)
						if hit ~= nil then
							table.insert(issues, string.format("%s: %s hit area meets %s (%s)", label, button.Name, other.Name, fmt(hit :: Box)))
						end
					end
				end
				if label == "respawn" and hitBox.X1 > zone.X0 and hitBox.X0 < zone.X1 and hitBox.Y1 > zone.Y then
					table.insert(issues, string.format("respawn: %s hit area reaches the death card (bottom %.0f, limit %.0f)",
						button.Name, hitBox.Y1, zone.Y))
				end
			end
		end
	end
	-- the death card at respawn, every part at its largest motion scale
	local lowest, lowestName = 0, "-"
	for _, part in respawn do
		local m = part.Motion
		if m.X1 > zone.X0 and m.X0 < zone.X1 then
			if m.Y1 > lowest then
				lowest, lowestName = m.Y1, part.Name
			end
			if m.Y1 > zone.Y then
				table.insert(issues, string.format("respawn: %s reaches the death card (bottom %.0f in motion, limit %.0f)",
					part.Name, m.Y1, zone.Y))
			end
		end
	end
	table.insert(notes, string.format("respawn: lowest part over the death card %s at y %.0f in motion (limit %.0f, x %.0f-%.0f)",
		lowestName, lowest, zone.Y, zone.X0, zone.X1))
	-- tile re-centring
	local choices = board:FindFirstChild("Choices") :: Frame
	local row = boxOf(choices, boardBox)
	local tile = choices:FindFirstChild("Tile1") :: GuiObject
	local tileBox = boxOf(tile, row)
	local tileW = tileBox.X1 - tileBox.X0
	local spacing = choices:GetAttribute("TouchSpacing")
	local step = if phone and type(spacing) == "number" then spacing else 142 -- desktop: the Figma spacing
	local cx = (row.X0 + row.X1) / 2
	if step < tileW - 0.01 then
		table.insert(issues, string.format("tiles: spacing %.1f is under the tile width %.1f", step, tileW))
	end
	for n = 1, 5 do
		local left, right = cx + (1 - (n + 1) / 2) * step - tileW / 2, cx + (n - (n + 1) / 2) * step + tileW / 2
		if left < row.X0 - 0.5 or right > row.X1 + 0.5 then
			table.insert(issues, string.format("tiles: %d choices span x %.0f-%.0f, outside Choices", n, left, right))
		end
	end
	local drift = 0
	for k = 1, 5 do
		local t = choices:FindFirstChild("Tile" .. k) :: GuiObject
		local b = boxOf(t, row)
		drift = math.max(drift, math.abs((b.X0 + b.X1) / 2 - (cx + (k - 3) * step)))
	end
	table.insert(notes, string.format("tiles: %.1f px wide, %.1f apart; the 5 Figma tiles sit %.2f px off that spacing", tileW, step, drift))
	return issues, notes, smallest
end

local function applyTouch(board: Instance)
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") then
			local position, size = child:GetAttribute("TouchPosition"), child:GetAttribute("TouchSize")
			if typeof(position) == "UDim2" then
				child.Position = position
			end
			if typeof(size) == "UDim2" then
				child.Size = size
			end
			if child:GetAttribute("TouchHidden") == true then
				child.Visible = false
			end
		end
	end
end

local function sizes(smallest: { [string]: number }): string
	local list: { string } = {}
	for kind, value in smallest do
		table.insert(list, string.format("%s %.1f", kind, value))
	end
	table.sort(list)
	return table.concat(list, ", ")
end

local template = game:GetService("StarterGui").UI.Drafts:FindFirstChild("EquipScreen_V2")
assert(template ~= nil, "no StarterGui.UI.Drafts.EquipScreen_V2")
local out: { string } = {}
local passed = false
local copies: { Instance } = {}
local ok, err = pcall(function()
	-- phone (iPhone SE, no top bar): pass / fail
	local phone = template:Clone()
	phone.Name = "EquipProbe_Phone"
	phone.Archivable = false
	phone.Parent = game:GetService("ServerStorage")
	table.insert(copies, phone)
	local board = (phone :: any).Screen.Board
	applyTouch(board)
	local touched = {}
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") and (child:GetAttribute("TouchPosition") or child:GetAttribute("TouchSize") or child:GetAttribute("TouchHidden")) then
			table.insert(touched, child.Name)
		end
	end
	table.sort(touched)
	local issues, notes, smallest = check(board, SE_Y / H, DEATH, true)
	passed = #issues == 0 and offsets == 0
	table.insert(out, string.format("PHONE iPhone SE %dx%d (1 design px = %.4f px): %s", SE_X, SE_Y, SE_Y / H,
		if passed then "PASS" else #issues .. " issue(s)"))
	table.insert(out, "  Touch* parts (" .. #touched .. "): " .. table.concat(touched, ", "))
	for _, part in measure(board, false) do
		table.insert(out, string.format("  %-13s %s  drawn %s", part.Name, fmt(part.Box), fmt(part.Rest)))
	end
	for _, line in notes do
		table.insert(out, "  " .. line)
	end
	table.insert(out, "  smallest side, SE px (UiFx hit areas bring anything under 44 up to 44): " .. sizes(smallest))
	for _, line in issues do
		table.insert(out, "  ISSUE " .. line)
	end
	if offsets > 0 then
		table.insert(out, "  ISSUE " .. offsets .. " parts use Offset (the probe assumes Scale only)")
	end

	-- information: Roblox's 58 px top bar (fitScreenTopbar shrinks the board; the death screen keeps its size)
	local shrunkPx = (SE_Y - INSET) / H
	local left = (SE_X - W * shrunkPx) / 2
	local function boardX(x: number): number
		return (x * SE_Y / H - left) / shrunkPx
	end
	local zone: Zone = { X0 = boardX(DEATH.X0), X1 = boardX(DEATH.X1), Y = (DEATH.Y * SE_Y / H - INSET) / shrunkPx }
	local issuesTop, notesTop, smallestTop = check(board, shrunkPx, zone, true)
	table.insert(out, string.format("INFO top bar %d px (1 design px = %.4f px, death card from y %.0f, x %.0f-%.0f): %s",
		INSET, shrunkPx, zone.Y, zone.X0, zone.X1, if #issuesTop == 0 then "ok" else #issuesTop .. " issue(s)"))
	table.insert(out, "  " .. notesTop[1])
	table.insert(out, "  smallest side, px: " .. sizes(smallestTop))
	for _, line in issuesTop do
		table.insert(out, "  issue " .. line)
	end

	-- information: the desktop layout (no Touch*), 1920x1080
	local desk = template:Clone()
	desk.Name = "EquipProbe_Desktop"
	desk.Archivable = false
	desk.Parent = game:GetService("ServerStorage")
	table.insert(copies, desk)
	local issuesDesk, notesDesk = check((desk :: any).Screen.Board, 1, DEATH, false)
	table.insert(out, "INFO desktop 1920x1080 (no Touch*): " .. (if #issuesDesk == 0 then "ok" else #issuesDesk .. " issue(s)"))
	table.insert(out, "  " .. notesDesk[1])
	for _, line in issuesDesk do
		if not string.find(line, "hit area") then
			table.insert(out, "  issue " .. line)
		end
	end
end)
for _, copy in copies do
	copy:Destroy()
end
local left = 0
for _, child in game:GetService("ServerStorage"):GetChildren() do
	if string.match(child.Name, "^EquipProbe_") then
		left += 1
	end
end
table.insert(out, "clones left in ServerStorage: " .. left)
if not ok then
	return "PROBE ERROR: " .. tostring(err) .. "\n" .. table.concat(out, "\n")
end
return (if passed then "PASS" else "FAIL") .. "\n" .. table.concat(out, "\n")
