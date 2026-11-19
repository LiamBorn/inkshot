-- Checks the three EquipView fixes folded into the phone push (Edit mode, manual clock, no capture):
--  1. Close from READY never shows the Outline again;  2. Close drops pending timers (no re-landed row / sounds);
--  3. the quick-loadout flip squeezes each slot's WIDTH (its height stays) and gives the size back.
-- Also: a phone-sized holder switches to the phone layout and back on a resize.
return function(candidateUrl: string?, touchUrl: string?)
	local HttpService = game:GetService("HttpService")
	local StarterGui = game:GetService("StarterGui")
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
	local Ctl = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
	local EquipView
	if candidateUrl then
		local chunk = assert(loadstring(HttpService:GetAsync(candidateUrl .. "?t=" .. os.clock(), true), "=EquipViewCandidate"))
		setfenv(chunk, setmetatable({ script = Ctl.EquipView, require = function(t)
			if typeof(t) == "Instance" and t:IsA("ModuleScript") then
				return F:Require(t)
			end
			return require(t)
		end }, { __index = getfenv(1) }))
		EquipView = chunk()
	else
		EquipView = F:Require(Ctl.EquipView)
	end
	local EquipModel = F:Require(Ctl.EquipModel)
	local template = StarterGui.UI:FindFirstChild("EquipScreen") or StarterGui.UI.Drafts.EquipScreen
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
	local host = Instance.new("ScreenGui")
	host.Name = "EquipProbe"
	host.Archivable = false
	host.DisplayOrder = -10
	host.IgnoreGuiInset = true
	host.Parent = StarterGui
	local results = {}
	local function check(name, ok, detail)
		table.insert(results, (if ok then "PASS " else "FAIL ") .. name .. (detail and (" (" .. detail .. ")") or ""))
	end
	local ok, err = pcall(function()
		local function world(w, h)
			local fake = Instance.new("Frame")
			fake.Archivable = false
			fake.AnchorPoint = Vector2.zero
			fake.Position = UDim2.fromOffset(6000, 0)
			fake.Size = UDim2.fromOffset(w, h)
			fake.BackgroundTransparency = 1
			fake.Parent = host
			template.Screen:Clone().Parent = fake
			task.wait()
			local view = EquipView.new(fake :: any, { Ink = Color3.new(1, 0.5, 0) })
			local state = EquipModel.new({ Loadouts = LOADOUTS, Selected = 1, Choices = CHOICES })
			return { Fake = fake, View = view, State = state, T = 0 }
		end
		local function run(wd, seconds, each)
			for _ = 1, math.ceil(seconds * 60) do
				wd.T += 1 / 60
				wd.View:Step(wd.T, 1 / 60)
				if each then
					each(wd.T)
				end
			end
		end
		local function pick(wd, itemId)
			local step = wd.State.Step
			local k = table.find(EquipModel.choices(wd.State, step), itemId)
			local result = EquipModel.pick(wd.State, step, itemId)
			wd.View:Picked(wd.State, step, k, result, wd.T)
			return result
		end
		local function tiles(wd)
			local n = 0
			for _, c in wd.Fake.Screen.Board.Choices:GetChildren() do
				if string.match(c.Name, "^Tile%d+$") then
					n += 1
				end
			end
			return n
		end

		-- 1. READY, then Close: the outline must stay hidden every frame
		local a = world(1920, 1080)
		a.View:Open(a.State, { Mode = "Respawn", Header = "X" }, a.T)
		run(a, 2)
		pick(a, "InkSniper")
		run(a, 2)
		pick(a, "InkRPG")
		run(a, 2)
		pick(a, "InkTempest")
		run(a, 2)
		local outline = a.Fake.Screen.Board.Outline
		check("READY hides the outline", outline.Visible == false)
		a.View:Close(a.T)
		local shown = 0
		run(a, 2, function()
			if outline.Visible then
				shown += 1
			end
		end)
		check("Close from READY keeps the outline hidden", shown == 0, shown .. " frames shown")
		a.View:Destroy()
		a.Fake:Destroy()

		-- 2. a pick, then Close right away: nothing lands afterwards
		local b = world(1920, 1080)
		b.View:Open(b.State, { Mode = "Respawn", Header = "X" }, b.T)
		run(b, 2)
		pick(b, "InkSniper")
		run(b, 0.1)
		b.View:Close(b.T)
		check("Close drops pending timers", b.View:Inspect().Timers == 0, tostring(b.View:Inspect().Timers))
		local maxTiles, categoryShown = 0, 0
		run(b, 3, function()
			maxTiles = math.max(maxTiles, tiles(b))
			if b.Fake.Screen.Board.Category.Visible then
				categoryShown += 1
			end
		end)
		check("no row of tiles lands after Close", tiles(b) == 0 and b.View:Inspect().Dying == 0, "now " .. tiles(b))
		check("Category stays down after Close", not b.Fake.Screen.Board.Category.Visible)
		b.View:Destroy()
		b.Fake:Destroy()

		-- 3. the quick flip squeezes the width only, and gives the size back
		local c = world(1920, 1080)
		c.View:Open(c.State, { Mode = "Respawn", Header = "X" }, c.T)
		run(c, 2)
		local slot = c.Fake.Screen.Board.Slot1
		local base = slot.Size
		EquipModel.quick(c.State, 3)
		c.View:Quick(c.State, 3, c.T)
		local minX, minY, minScale = math.huge, math.huge, math.huge
		run(c, 1.5, function()
			minX = math.min(minX, slot.Size.X.Scale / base.X.Scale)
			minY = math.min(minY, slot.Size.Y.Scale / base.Y.Scale)
			minScale = math.min(minScale, (slot:FindFirstChild("EquipMotion") :: UIScale).Scale)
		end)
		check("flip squeezes the width", minX < 0.2, string.format("min width x%.3f", minX))
		check("flip keeps the height", math.abs(minY - 1) < 1e-6, string.format("min height x%.3f", minY))
		check("flip keeps the uniform scale (no dot)", minScale > 0.8, string.format("min UIScale %.3f", minScale))
		check("flip gives the size back", slot.Size == base, tostring(slot.Size))
		c.View:Destroy()
		c.Fake:Destroy()

		-- 4. resize desktop -> phone -> desktop while open (Pick), with the phone attributes on the copy
		local d = world(1920, 1080)
		if touchUrl then
			loadstring(HttpService:GetAsync(touchUrl .. "?t=" .. os.clock(), true))()(false, d.Fake)
			d.View:Destroy()
			d.View = EquipView.new(d.Fake :: any, { Ink = Color3.new(1, 0.5, 0) })
		end
		d.View:Open(d.State, { Mode = "Respawn", Header = "X" }, d.T)
		run(d, 2)
		local board = d.Fake.Screen.Board
		local deskSlot = board.Slot1.Size
		local deskTile = board.Choices.Tile1.Size
		local deskTilePos = board.Choices.Tile1.Position
		local function settle()
			for _ = 1, 6 do
				task.wait()
				run(d, 1 / 60)
			end
			run(d, 0.5)
		end
		d.Fake.Size = UDim2.fromOffset(844, 390)
		settle()
		local phoneTile = board.Choices.Tile1.Face.AbsoluteSize
		local phoneOutline = board.Outline.AbsolutePosition + board.Outline.AbsoluteSize / 2
		local phoneSlot = board.Slot1.AbsolutePosition + board.Slot1.AbsoluteSize / 2
		check("phone after resize", d.View:Inspect().Phone == true, string.format("abs %s tile %dx%d outline-slot1 %.1f", tostring(d.Fake.AbsoluteSize), phoneTile.X, phoneTile.Y, (phoneOutline - phoneSlot).Magnitude))
		check("description hidden on the phone", board.Description.Visible == false)
		d.Fake.Size = UDim2.fromOffset(1920, 1080)
		settle()
		check("desktop again", d.View:Inspect().Phone == false and board.Slot1.Size == deskSlot and board.Choices.Tile1.Size == deskTile and board.Choices.Tile1.Position == deskTilePos and board.Description.Visible)
		d.View:Destroy()
		d.Fake:Destroy()
	end)
	host:Destroy()
	if not ok then
		table.insert(results, "ERROR " .. tostring(err))
	end
	return table.concat(results, "\n")
end
