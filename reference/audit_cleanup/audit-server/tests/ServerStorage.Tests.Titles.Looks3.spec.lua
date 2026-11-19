--!strict
-- Titles wave-2 looks, set C3 (titles build, helper C3, 2026-10-12; CONTRACT §3 look module): Eclipse, Hexfire,
-- VoidShards, AcidSplat, SwampGas, StormVortex and ShadowAura load, build on a Preview and a Row surface, step 300
-- times over 0..10 s without a Draw error inside the Showcase object budget, and clean up on Destroy; ShadowAura's
-- Rig makes its 3-D aura beams on fake HeadTop / Root parts (a non-Archivable, unparented test folder), only at Full
-- LOD on an Overhead surface, and removes every instance it made.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Titles = StarterPlayer.StarterPlayerScripts.Client.UI.Titles
local TitleRender = require(Titles.TitleRender)

local IDS = { "Eclipse", "Hexfire", "VoidShards", "AcidSplat", "SwampGas", "StormVortex", "ShadowAura" }
local BUDGET = 110 -- GuiObjects per Showcase title at Size 32 (wave-2 brief)
local STEPS = 300

local function waitReady(r: any): boolean
	local deadline = os.clock() + 6
	while not r.Ready and os.clock() < deadline do
		task.wait(0.03)
	end
	return r.Ready
end

-- Steps t = 0..10 s in STEPS steps; returns the most GuiObjects seen and whether the look fell back after an error.
local function sweep(r: any, lod: string): (number, boolean)
	local most = 0
	for i = 0, STEPS - 1 do
		r:Step(i * 10 / (STEPS - 1), 10 / (STEPS - 1), lod)
		local gui = r:Stats().GuiObjects
		if gui > most then
			most = gui
		end
	end
	return most, (r :: any)._errored == true
end

local function countClass(root: Instance, className: string): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d.ClassName == className then
			n += 1
		end
	end
	return n
end

-- A fake puppet: a head part with a HeadTop attachment over a root part, in a non-Archivable folder.
local function fakeWorld(): (Folder, Attachment, BasePart, BasePart)
	local folder = Instance.new("Folder")
	folder.Name = "TitlesLooks3Spec"
	folder.Archivable = false
	local headPart = Instance.new("Part")
	headPart.Name = "Head"
	headPart.Anchored = true
	headPart.Size = Vector3.new(1.2, 1.2, 1.2)
	headPart.CFrame = CFrame.new(0, 4.5, 0)
	headPart.Parent = folder
	local head = Instance.new("Attachment")
	head.Name = "HeadTop"
	head.Position = Vector3.new(0, 0.8, 0)
	head.Parent = headPart
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 3, 0)
	root.Parent = folder
	return folder, head, headPart, root
end

return function(t: TestKit.Context)
	local holder: Frame

	t.beforeEach(function()
		holder = Instance.new("Frame")
	end)

	t.afterEach(function()
		holder:Destroy()
	end)

	t.it("loads the seven looks as Showcase looks", function()
		for _, id in IDS do
			local look = TitleRender.Look(id)
			t.expect(look.Id).toBe(id)
			t.expect(look.SizeClass).toBe("Showcase")
			t.expect(typeof(look.Font)).toBe("Font")
			t.expect(type(look.Draw)).toBe("function")
		end
		t.expect(type(TitleRender.Look("ShadowAura").Rig)).toBe("function")
	end)

	for _, id in IDS do
		t.it(id .. ": Preview steps 0..10 s without errors inside the budget, Row builds, Destroy cleans up", function()
			local r = TitleRender.new(holder, id, "Liam", { Size = 32, Surface = "Preview" })
			t.expect(r.LookId).toBe(id)
			t.expect(waitReady(r)).toBe(true)
			local most, errored = sweep(r, "Full")
			t.expect(errored).toBe(false)
			t.expect(most).toBeGreaterThan(3)
			t.expect(most <= BUDGET).toBe(true)
			t.expect(r.Root.Visible).toBe(true)
			-- a replayed sweep creates nothing new (pooled steady state)
			local total = r:Stats().Total
			sweep(r, "Full")
			t.expect(r:Stats().Total).toBe(total)

			local rowHolder = Instance.new("Frame")
			rowHolder.Parent = holder
			local row = TitleRender.new(rowHolder, id, "Liam", { Size = 27, Surface = "Row" })
			t.expect(waitReady(row)).toBe(true)
			local rowMost, rowErrored = sweep(row, "Full")
			t.expect(rowErrored).toBe(false)
			t.expect(rowMost <= BUDGET).toBe(true)
			t.expect(rowMost <= most).toBe(true)

			r:Destroy()
			row:Destroy()
			t.expect(#rowHolder:GetChildren()).toBe(0)
			t.expect(#holder:GetChildren()).toBe(1) -- only rowHolder is left
			r:Step(5, 1 / 30, "Full") -- no error after Destroy
		end)
	end

	t.it("ShadowAura: the Rig makes 3 aura beams on HeadTop / Root at Full LOD and removes them", function()
		local folder, head, headPart, root = fakeWorld()
		local before = #folder:GetDescendants()

		local r = TitleRender.new(holder, "ShadowAura", "Liam", { Size = 32, Surface = "Overhead" })
		t.expect(waitReady(r)).toBe(true)
		r:Step(0.1, 1 / 30, "Full")
		t.expect(countClass(folder, "Beam")).toBe(0) -- no world yet
		r:SetWorld({ HeadTop = head, Root = root })
		for i = 0, 60 do
			r:Step(i / 30, 1 / 30, "Full")
		end
		t.expect(countClass(folder, "Beam")).toBe(3)
		for _, d in folder:GetDescendants() do
			if d:IsA("Beam") then
				t.expect(d.Archivable).toBe(false)
				t.expect(d.LightEmission).toBe(1)
				t.expect(d.FaceCamera).toBe(true)
				local a0, a1 = d.Attachment0, d.Attachment1
				t.expect(a0 ~= nil and a1 ~= nil).toBe(true)
				t.expect((a0 :: Attachment).Parent).toBe(headPart)
				t.expect((a1 :: Attachment).Parent).toBe(root)
				-- from over the head down towards the feet, faded in by t = 2 s
				t.expect((a0 :: Attachment).WorldPosition.Y > head.WorldPosition.Y).toBe(true)
				t.expect((a1 :: Attachment).WorldPosition.Y < root.Position.Y).toBe(true)
				t.expect(d.Transparency.Keypoints[2].Value < 0.75).toBe(true)
			end
		end

		-- Lite drops the rig, Full builds it again
		r:Step(2.1, 1 / 30, "Lite")
		t.expect(#folder:GetDescendants()).toBe(before)
		r:Step(2.2, 1 / 30, "Full")
		t.expect(countClass(folder, "Beam")).toBe(3)
		r:Destroy()
		t.expect(#folder:GetDescendants()).toBe(before)

		-- a Row never runs the rig
		local row = TitleRender.new(holder, "ShadowAura", "Liam", { Size = 27, Surface = "Row" })
		t.expect(waitReady(row)).toBe(true)
		row:SetWorld({ HeadTop = head, Root = root })
		row:Step(2, 1 / 30, "Full")
		t.expect(#folder:GetDescendants()).toBe(before)
		row:Destroy()

		-- the Rig hook on its own: cleanup removes everything it made; no HeadTop = no rig
		local look = TitleRender.Look("ShadowAura")
		local ctx = { State = {} }
		local cleanup = (look.Rig :: any)(ctx, { HeadTop = head, Root = root })
		t.expect(type(cleanup)).toBe("function")
		t.expect(countClass(folder, "Attachment")).toBe(1 + 6)
		t.expect(ctx.State.aura ~= nil).toBe(true)
		cleanup()
		t.expect(#folder:GetDescendants()).toBe(before)
		t.expect(ctx.State.aura).toBeNil()
		t.expect((look.Rig :: any)({ State = {} }, {})).toBeNil()

		folder:Destroy()
	end)
end
