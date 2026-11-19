-- Equip frame layout probe (Edit mode, no capture). Loaded with loadstring(HttpService:GetAsync(...))().
-- For each screen size: a non-Archivable ScreenGui "EquipProbe" in StarterGui (Enabled, DisplayOrder -10) holds an
-- offset-sized Frame at x 6000 (the "screen"), a copy of Drafts.EquipScreen.Screen bound by EquipView (live module, or a
-- candidate source served by the bridge), and a copy of SplattedScreen.Screen (the death card, at rest). The view is
-- opened (Respawn, then Join), stepped 3 s on a manual clock, laid out (task.wait), measured, then everything is destroyed.
-- opts = { Candidate = url?, Sizes = { {w, h} }?, Inset = number? (emulates Roblox's top bar via Common.fitTopbar) }
return function(opts)
	opts = opts or {}
	local HttpService = game:GetService("HttpService")
	local StarterGui = game:GetService("StarterGui")
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
	local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
	local Ctl = Controllers.EquipController
	local EquipView
	if opts.Candidate then
		local src = HttpService:GetAsync(opts.Candidate .. "?t=" .. tostring(os.clock()), true)
		local chunk = assert(loadstring(src, "=EquipViewCandidate"))
		setfenv(chunk, setmetatable({
			script = Ctl.EquipView,
			require = function(t)
				if typeof(t) == "Instance" and t:IsA("ModuleScript") then
					return F:Require(t)
				end
				return require(t)
			end,
		}, { __index = getfenv(1) }))
		EquipView = chunk()
	else
		EquipView = F:Require(Ctl.EquipView)
	end
	local EquipModel = F:Require(Ctl.EquipModel)
	local Common = F:Require(Controllers.LobbyController.Common)
	local template = StarterGui.UI:FindFirstChild("EquipScreen") or StarterGui.UI.Drafts.EquipScreen
	-- opts.Touch: the phone-layout attribute script, applied to each COPY (the template stays as it is)
	local touch = if opts.Touch then loadstring(HttpService:GetAsync(opts.Touch .. "?t=" .. tostring(os.clock()), true))() else nil
	local deathTemplate = StarterGui.UI.SplattedScreen

	local LOADOUTS = {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		{ Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
		{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} },
		{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	}
	local CHOICES = {
		Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
		Secondary = { "InkPistol" },
		Utility = { "InkGrenade", "InkRPG" },
		Special = { "TidalSlam", "InkTempest" },
	}
	local sizes = opts.Sizes or { { 667, 375 }, { 844, 390 }, { 1024, 768 }, { 1280, 720 }, { 1920, 1080 }, { 2560, 1080 }, { 3840, 2160 } }
	local inset = opts.Inset or 0

	local old = StarterGui:FindFirstChild("EquipProbe")
	if old then
		old:Destroy()
	end
	local host = Instance.new("ScreenGui")
	host.Name = "EquipProbe"
	host.Archivable = false
	host.Enabled = true
	host.DisplayOrder = -10
	host.IgnoreGuiInset = true
	host.ScreenInsets = Enum.ScreenInsets.None
	host.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	host.Parent = StarterGui

	local function rnd(v)
		return math.floor(v + 0.5)
	end
	local lines = {}
	local raw = {}
	local ok, err = pcall(function()
		for _, wh in sizes do
			for _, mode in { "Respawn", "Join" } do
				local W, H = wh[1], wh[2]
				local fake = Instance.new("Frame")
				fake.Name = "Fake"
				fake.Archivable = false
				fake.AnchorPoint = Vector2.new(0, 0)
				fake.Position = UDim2.fromOffset(6000, -inset)
				fake.Size = UDim2.fromOffset(W, H)
				fake.BackgroundTransparency = 1
				fake.Parent = host
				local screen = template.Screen:Clone()
				screen.Parent = fake
				if touch then
					touch(false, fake)
				end
				local deathHolder = Instance.new("Frame")
				deathHolder.Name = "FakeDeath"
				deathHolder.Archivable = false
				deathHolder.AnchorPoint = Vector2.new(0, 0)
				deathHolder.Position = UDim2.fromOffset(6000, -inset)
				deathHolder.Size = UDim2.fromOffset(W, H)
				deathHolder.BackgroundTransparency = 1
				deathHolder.Parent = host
				local death = deathTemplate.Screen:Clone()
				death.Parent = deathHolder
				task.wait()
				local view = EquipView.new(fake :: any, { Ink = Color3.fromRGB(255, 138, 20) })
				local stopTop
				if inset > 0 then
					stopTop = Common.fitTopbar(fake :: any, screen, {}, function()
						return inset
					end)
				end
				local state = EquipModel.new({ Loadouts = LOADOUTS, Selected = 1, Choices = CHOICES })
				view:Open(state, { Mode = mode, Header = "TIDEWATER  •  TEAM DEATHMATCH" }, 0)
				local t = 0
				for _ = 1, 90 do
					t += 1 / 30
					view:Step(t, 1 / 30)
				end
				task.wait()
				task.wait()
				local origin = fake.AbsolutePosition
				local function rect(o)
					local p = o.AbsolutePosition - origin
					return { X = p.X, Y = p.Y, W = o.AbsoluteSize.X, H = o.AbsoluteSize.Y, R = p.X + o.AbsoluteSize.X, B = p.Y + o.AbsoluteSize.Y }
				end
				local function textPx(holder)
					local text = holder and (holder:IsA("TextLabel") and holder or holder:FindFirstChild("Text"))
					if text == nil or not text:IsA("TextLabel") then
						return -1
					end
					return text.TextBounds.Y
				end
				local function visibleChain(o)
					while o ~= nil and o ~= fake do
						if o:IsA("GuiObject") and not o.Visible then
							return false
						end
						o = o.Parent
					end
					return true
				end
				local board = screen.Board
				local b = rect(board)
				local s = b.H / 1080
				local items = {}
				local function add(kind, o, extra)
					if o == nil or not visibleChain(o) then
						return
					end
					local r = rect(o)
					r.Kind = kind
					r.Name = o:GetFullName():gsub("^.-Fake%.", "")
					if extra then
						for k, v in extra do
							r[k] = v
						end
					end
					table.insert(items, r)
					return r
				end
				add("header", board.Header, { Text = textPx(board.Header.Label) })
				for i = 1, 4 do
					local slot = board["Slot" .. i]
					add("slot", slot.Face, { Text = textPx(slot.ItemName), Cap = textPx(slot.Caption) })
					add("slotname", slot.ItemName)
					add("caption", slot.Caption)
				end
				add("outline", board.Outline)
				add("category", board.Category, { Text = textPx(board.Category.Title) })
				add("description", board.Description, { Text = textPx(board.Description) })
				local tiles = {}
				for _, child in board.Choices:GetChildren() do
					if string.match(child.Name, "^Tile%d+$") then
						table.insert(tiles, child)
					end
				end
				table.sort(tiles, function(a, b2)
					return a.Name < b2.Name
				end)
				for _, tile in tiles do
					local r = add("tile", tile.Face, { Text = textPx(tile.Face.ItemName) })
					if r then
						-- hovered: x1.1 + 6 design px lift
						r.HB = r.Y + r.H / 2 + r.H * 0.55
						r.HT = r.Y + r.H / 2 - r.H * 0.55 - 6 * s
					end
				end
				add("quick", board.QuickLoadouts)
				for i = 1, 4 do
					local face = board.QuickLoadouts["Loadout" .. i].Face
					add("card", face, { Text = textPx(face.ItemName), Num = textPx(face.Number) })
				end
				add("quicktitle", board.QuickLoadouts.Title, { Text = textPx(board.QuickLoadouts.Title) })
				add("hint", board.QuickLoadouts.Hint, { Text = textPx(board.QuickLoadouts.Hint) })
				add("spawn", board.SpawnBtn)
				add("back", board.BackBtn)
				local card = death.SplatCard
				local deathTop = math.huge
				local deathRect = rect(card)
				-- the highest DRAWN part of the card (a filled frame, a picture or a text), not the boxes holding them
				for _, d in card:GetDescendants() do
					if d:IsA("GuiObject") and visibleChain(d) then
						local draws = d.BackgroundTransparency < 1
							or ((d:IsA("ImageLabel") or d:IsA("ImageButton")) and (d :: any).Image ~= "" and (d :: any).ImageTransparency < 1)
							or (d:IsA("TextLabel") and d.Text ~= "")
						if draws then
							local r = rect(d)
							deathTop = math.min(deathTop, r.Y)
						end
					end
				end
				-- checks
				local problems = {}
				local function overlap(a, c)
					return a.X < c.R - 0.5 and a.R > c.X + 0.5 and a.Y < c.B - 0.5 and a.B > c.Y + 0.5
				end
				local frameBottom = 0
				local minTile, minSlot, minCard, minTap = math.huge, math.huge, math.huge, math.huge
				local minTileName, minSlotName, minCardName = math.huge, math.huge, math.huge
				for _, r in items do
					if r.X < -0.5 or r.Y < -0.5 or r.R > W + 0.5 or r.B > H + 0.5 then
						table.insert(problems, "OFF " .. r.Name .. string.format(" (%d,%d %dx%d)", rnd(r.X), rnd(r.Y), rnd(r.W), rnd(r.H)))
					end
					if r.Kind ~= "spawn" and r.Kind ~= "back" and r.Kind ~= "quick" and r.Kind ~= "card" and r.Kind ~= "hint" and r.Kind ~= "quicktitle" then
						frameBottom = math.max(frameBottom, r.HB or r.B)
					end
					if r.Kind == "tile" then
						minTile = math.min(minTile, r.W, r.H)
						minTileName = math.min(minTileName, r.Text)
					elseif r.Kind == "slot" then
						minSlot = math.min(minSlot, r.W, r.H)
						minSlotName = math.min(minSlotName, r.Text)
					elseif r.Kind == "card" then
						minCard = math.min(minCard, r.W, r.H)
						minCardName = math.min(minCardName, r.Text)
					end
					if r.Kind == "tile" or r.Kind == "slot" or r.Kind == "card" or r.Kind == "spawn" or r.Kind == "back" then
						minTap = math.min(minTap, r.W, r.H)
					end
				end
				-- tiles (hovered) vs quick loadouts / slot names / category / each other
				for _, a in items do
					if a.Kind == "tile" then
						local hov = { X = a.X - a.W * 0.05, R = a.R + a.W * 0.05, Y = a.HT, B = a.HB }
						for _, c in items do
							if (c.Kind == "card" or c.Kind == "quick" or c.Kind == "hint" or c.Kind == "slotname" or c.Kind == "category" or c.Kind == "slot") and overlap(hov, c) then
								table.insert(problems, "TILE/" .. c.Kind .. " " .. a.Name:match("Tile%d+") .. " x " .. c.Name:match("[^%.]+$"))
							end
						end
					end
					if a.Kind == "slot" or a.Kind == "slotname" or a.Kind == "caption" or a.Kind == "category" or a.Kind == "header" then
						for _, c in items do
							if (c.Kind == "card" or c.Kind == "quick" or c.Kind == "quicktitle") and overlap(a, c) then
								table.insert(problems, "OVL " .. a.Name:match("[^%.]+%.?[^%.]*$") .. " x " .. c.Name:match("[^%.]+$"))
							end
						end
					end
				end
				-- the other pairs that must stay apart (top row, the slot row, the join buttons)
				local apart = {
					header = { category = true, caption = true, outline = true, slot = true },
					category = { caption = true, outline = true, slot = true, slotname = true },
					spawn = { tile = true, card = true, quick = true, back = true, slotname = true },
					back = { card = true, quick = true, hint = true, tile = true },
				}
				for i, a in items do
					for j, c in items do
						if i ~= j and apart[a.Kind] and apart[a.Kind][c.Kind] and overlap(a, c) and not (a.Kind == c.Kind and j < i) then
							table.insert(problems, "OVL " .. a.Kind .. "/" .. c.Kind .. " " .. a.Name:match("[^%.]+%.?[^%.]*$") .. " x " .. c.Name:match("[^%.]+%.?[^%.]*$"))
						end
					end
				end
				if mode == "Respawn" and frameBottom > deathTop then
					table.insert(problems, string.format("DEATH frame bottom %d > card top %d", rnd(frameBottom), rnd(deathTop)))
				end
				if mode == "Join" then
					local sp = nil
					for _, r in items do
						if r.Kind == "spawn" then
							sp = r
						end
					end
					if sp and frameBottom > sp.Y then
						table.insert(problems, string.format("SPAWN frame bottom %d > spawn top %d", rnd(frameBottom), rnd(sp.Y)))
					end
				end
				local phone = H < 500
				if phone and minTileName < 14 then
					table.insert(problems, string.format("TILENAME %.1f px", minTileName))
				end
				if phone and minSlotName < 14 then
					table.insert(problems, string.format("SLOTNAME %.1f px", minSlotName))
				end
				if minTap < 44 then
					table.insert(problems, string.format("TAP %.1f px", minTap))
				end
				local desc = board.Description.Visible
				table.insert(lines, string.format(
					"%dx%d %s inset%d | board %dx%d s=%.3f | tile %.1f name %.1f | slot %.1f name %.1f | card %.1f name %.1f | tap %.1f | bottom %d death %d | desc %s | %s",
					W, H, mode, inset, rnd(b.W), rnd(b.H), s, minTile, minTileName, minSlot, minSlotName, minCard, minCardName, minTap,
					rnd(frameBottom), rnd(deathTop), tostring(desc), #problems == 0 and "OK" or table.concat(problems, "; ")))
				if opts.Raw and mode == "Respawn" then
					local rs = {}
					for _, r in items do
						table.insert(rs, string.format("  %s %s (%d,%d %dx%d) txt=%s", r.Kind, r.Name, rnd(r.X), rnd(r.Y), rnd(r.W), rnd(r.H), tostring(r.Text and string.format("%.1f", r.Text) or "")))
					end
					table.insert(raw, W .. "x" .. H .. "\n" .. table.concat(rs, "\n"))
				end
				pcall(function()
					view:Destroy()
				end)
				if stopTop then
					stopTop()
				end
				fake:Destroy()
				deathHolder:Destroy()
			end
		end
	end)
	host:Destroy()
	if not ok then
		return "PROBE ERROR: " .. tostring(err) .. "\n" .. table.concat(lines, "\n")
	end
	return table.concat(lines, "\n") .. (opts.Raw and ("\n" .. table.concat(raw, "\n")) or "")
end
