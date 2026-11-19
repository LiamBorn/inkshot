-- shop2-import: 11-size probe + box-by-box check of Drafts.WeaponShopScreen_Page (task.spawn; report on an attribute)
local stage = game.ServerStorage.ShopV2ImportStage
local CHECK = assert(loadstring([====[-- Shop v2 import checks (shop2-import 2026-11-11), run inline in Studio Edit mode (no HTTP). Adapted from the 11-05
-- probe / inner functions: the design is DW x DH (the raw import's board is 1920 x 2160; the template's window 1920 x 1080
-- with a 1920 x 2160 page in Board.Page), top-level parts are looked up on the Board, in Board.Page and on Screen.
-- CHECK(src, PLAN, DW, DH, LW, LH, M0) -> report string. LW x LH = the layout box the inner check uses (the design size);
-- M0 = the plan's root frame { ccx, ccy, w, h } in that box.
return function(src, PLAN, DW, DH, LW, LH, M0)
	local SIZES = {
		{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
		{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
		{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
		{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
	}
	local probeGui = Instance.new("ScreenGui")
	probeGui.Name = "Probe" .. src.Name
	probeGui.Archivable = false
	probeGui.IgnoreGuiInset = true
	probeGui.Parent = game.StarterGui
	local out = {}
	local function layout(W, H)
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(W, H)
		box.Position = UDim2.fromOffset(6000, 0)
		box.BackgroundTransparency = 1
		box.Parent = probeGui
		local screen = src.Screen:Clone()
		screen.Parent = box
		task.wait()
		task.wait()
		return box, screen
	end
	local function sectionsOf(box, screen)
		local origin = box.AbsolutePosition
		local sections = {}
		local board = screen:FindFirstChild("Board") or screen
		for _, sec in board:GetChildren() do
			if sec:IsA("GuiObject") and sec.Visible then
				local leaves = {}
				for _, d in sec:GetDescendants() do
					if d:IsA("GuiObject") and d.Visible and (#d:GetChildren() == 0 or d:IsA("TextLabel") or (d:IsA("ImageLabel") and d.Image ~= "")) then
						local hidden = false
						local a = d.Parent
						while a and a ~= sec do
							if a:IsA("GuiObject") and not a.Visible then hidden = true break end
							a = a.Parent
						end
						if not hidden then
							table.insert(leaves, { d.AbsolutePosition - origin, d.AbsoluteSize, d })
						end
					end
				end
				sections[sec.Name] = { sec.AbsolutePosition - origin, sec.AbsoluteSize, leaves }
			end
		end
		return sections
	end
	local function overlapsOf(sections)
		local found = {}
		local names = {}
		for n in sections do table.insert(names, n) end
		table.sort(names)
		for a = 1, #names do
			for b = a + 1, #names do
				for _, la in sections[names[a]][3] do
					for _, lb in sections[names[b]][3] do
						local ax0, ay0, ax1, ay1 = la[1].X, la[1].Y, la[1].X + la[2].X, la[1].Y + la[2].Y
						local bx0, by0, bx1, by1 = lb[1].X, lb[1].Y, lb[1].X + lb[2].X, lb[1].Y + lb[2].Y
						if ax0 < bx1 - 0.5 and bx0 < ax1 - 0.5 and ay0 < by1 - 0.5 and by0 < ay1 - 0.5 then
							found[names[a] .. "/" .. la[3].Name .. " x " .. names[b] .. "/" .. lb[3].Name] = true
						end
					end
				end
			end
		end
		return found
	end
	local ok, err = pcall(function()
		local box, screen = layout(DW, DH)
		local base = overlapsOf(sectionsOf(box, screen))
		local nbase = 0
		for _ in base do nbase += 1 end
		table.insert(out, "design overlaps at " .. DW .. "x" .. DH .. ": " .. nbase)
		box:Destroy()
		for _, s in SIZES do
			local name, W, H = s[1], s[2], s[3]
			box, screen = layout(W, H)
			local sections = sectionsOf(box, screen)
			local offscreen = {}
			for n, sec in sections do
				local p, z = sec[1], sec[2]
				if p.X < -0.5 or p.Y < -0.5 or p.X + z.X > W + 0.5 or p.Y + z.Y > H + 0.5 then
					table.insert(offscreen, n)
				end
			end
			local fresh = {}
			for k in overlapsOf(sections) do
				if not base[k] then table.insert(fresh, k) end
			end
			table.insert(out, string.format("%-15s %4dx%-4d off=%s new=%s", name, W, H,
				#offscreen > 0 and table.concat(offscreen, ",") or "-", #fresh > 0 and table.concat(fresh, "; ", 1, math.min(#fresh, 4)) or "-"))
			box:Destroy()
		end
		-- inner: every planned part vs its Figma box at the design size (rotation-aware)
		box, screen = layout(LW, LH)
		local origin = box.AbsolutePosition
		local board = screen:FindFirstChild("Board") or screen
		local page = board:FindFirstChild("Page")
		local made = { [0] = { inst = board, ccx = M0[1], ccy = M0[2], w = M0[3], h = M0[4], rot = 0, names = {} } }
		local worst, bad, missing, checked = 0, {}, {}, 0
		for _, e in PLAN do
			local parent = made[e.p]
			local n = (parent.names[e.n] or 0) + 1
			parent.names[e.n] = n
			local name = if n == 1 then e.n else e.n .. n
			local inst = parent.inst:FindFirstChild(name)
			if not inst and e.p == 0 then
				inst = screen:FindFirstChild(name) or (page and page:FindFirstChild(name)) or nil
			end
			if not inst then
				table.insert(missing, e.i .. ":" .. name)
				made[e.i] = { inst = parent.inst, ccx = parent.ccx, ccy = parent.ccy, w = parent.w, h = parent.h, rot = parent.rot, names = {} }
				continue
			end
			local ox, oy = e.cx - parent.w / 2, e.cy - parent.h / 2
			local th = math.rad(parent.rot)
			local ccx, ccy = parent.ccx + ox * math.cos(th) - oy * math.sin(th), parent.ccy + ox * math.sin(th) + oy * math.cos(th)
			local x, y = ccx - e.w / 2, ccy - e.h / 2
			local p, z = inst.AbsolutePosition - origin, inst.AbsoluteSize
			local d = math.max(math.abs(p.X - x), math.abs(p.Y - y), math.abs(z.X - e.w), math.abs(z.Y - e.h))
			checked += 1
			worst = math.max(worst, d)
			if d > 0.5 then
				table.insert(bad, string.format("%s %.1f", (inst:GetFullName():gsub("^.-Screen%.", "")), d))
			end
			made[e.i] = { inst = inst, ccx = ccx, ccy = ccy, w = e.w, h = e.h, rot = parent.rot + (e.r or 0), names = {} }
		end
		local blank, squeezed, labels = {}, {}, 0
		for _, d in screen:GetDescendants() do
			if d:IsA("ImageLabel") and d.Image == "" then
				table.insert(blank, (d:GetFullName():gsub("^.-Screen%.", "")))
			elseif d:IsA("TextLabel") and d.Name ~= "Shadow" then
				labels += 1
				if d.Visible and d.TextBounds.Y < d.AbsoluteSize.Y * 0.85 and d.AbsoluteSize.Y <= 100 and d.Text ~= "" then
					table.insert(squeezed, string.format("%s %.0f/%.0f", (d:GetFullName():gsub("^.-Screen%.", "")), d.TextBounds.Y, d.AbsoluteSize.Y))
				end
			end
		end
		table.insert(out, string.format("inner: plan %d, checked %d, worst %.2f px, over 0.5: %s | not found: %s | ImageLabels without image: %s | labels %d, squeezed: %s",
			#PLAN, checked, worst, #bad > 0 and table.concat(bad, "; ", 1, math.min(#bad, 8)) or "none",
			#missing > 0 and table.concat(missing, ", ", 1, math.min(#missing, 8)) or "none", #blank > 0 and table.concat(blank, ", ") or "none",
			labels, #squeezed > 0 and table.concat(squeezed, "; ", 1, math.min(#squeezed, 8)) or "none"))
		box:Destroy()
	end)
	probeGui:Destroy()
	if not ok then
		return "checks failed: " .. tostring(err) .. "\n" .. table.concat(out, "\n")
	end
	return table.concat(out, "\n")
end
]====]))()
local PLAN = assert(loadstring("return " .. stage.PlanTemplate.Value))()
local draft = assert(game.StarterGui.UI.Drafts:FindFirstChild("WeaponShopScreen_Page"), "no draft WeaponShopScreen_Page")
local key = "Check_WeaponShopScreen_Page"
stage:SetAttribute(key, "running " .. os.clock())
task.spawn(function()
	local ok, res = pcall(CHECK, draft, PLAN, 1920, 1080, 1920, 1080, { 960, 1080, 1920, 2160 })
	stage:SetAttribute(key, string.sub(if ok then tostring(res) else "error: " .. tostring(res), 1, 15000))
end)
return "started " .. key .. " (" .. #PLAN .. " planned parts)"
