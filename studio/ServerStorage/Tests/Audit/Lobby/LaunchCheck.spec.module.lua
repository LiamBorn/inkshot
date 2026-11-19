--!strict
--[[
	Audit/Lobby/LaunchCheck (2026-11-13, RULES_AND_SCALE.md "Team rules"; reference/audit_cleanup/audit-lobby-ui/
	CHANGES.md "Rules + scale"): ServerStorage.DevTools.LaunchCheck driven with fakes only. Every rule fires on its fake,
	a clean set passes, and outside Studio it refuses. The live place is NOT judged here: LaunchCheck reports today's
	real errors (product ids 0, TEST BUNDLE) by design, and those must not fail the normal suite.
]]

local ServerStorage = game:GetService("ServerStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local LaunchCheck = require(ServerStorage.DevTools.LaunchCheck) :: any

local FOLDER = "AuditLaunchCheckSpec"

local function inst(class: string, name: string, parent: Instance?, attrs: { [string]: any }?): Instance
	local i = Instance.new(class)
	i.Name = name
	for k, v in (attrs or {}) :: any do
		i:SetAttribute(k, v)
	end
	i.Parent = parent
	return i
end

-- a fake place: the catalogs / configs as tables, the folders as detached instances
local function fakes(clean: boolean): any
	local root = inst("Folder", FOLDER, nil)
	root.Archivable = false
	local maps = inst("Folder", "Maps", root)
	inst("Model", "Plaza", maps, { IsTestMap = false })
	inst("Model", "Arena", maps, { IsTestMap = true }) -- a test map a playlist uses: fine
	local storage = inst("Folder", "ServerStorage", root)
	inst("Folder", "Keep", storage)
	local drafts = inst("Folder", "Drafts", root)
	local scan = inst("Folder", "Scan", root)
	if not clean then
		inst("Model", "OldTest", maps, { IsTestMap = true })
		inst("Model", "SpecArena", maps, nil)
		inst("Folder", "Foo_Rollback", storage)
		inst("Folder", "AuditRollback", storage)
		local screen = inst("ScreenGui", "ShopScreen_Old", drafts)
		inst("Frame", "Board", screen)
		local image = Instance.new("ImageLabel")
		image.Name = "RemoveIcon"
		image.Image = "rbxassetid://106704634675254"
		image.Parent = scan
		inst("Frame", "Card", scan, { Icon = "rbxassetid://203785492" })
		local module = Instance.new("ModuleScript")
		module.Name = "Loader"
		module.Source = "return { Icon = \"rbxassetid://203785492\" }"
		module.Parent = scan
	end
	local zero = if clean then 101 else 0
	return {
		Root = root,
		Opts = {
			IsStudio = true,
			ShopCatalog = {
				DealPool = { DealA = { Name = "CACTUS GUN", ProductId = zero, GiftProductId = 7 } },
				DealGiftProducts = { Epic = zero, Rare = 5 },
			},
			BundleCatalog = { Bundles = { Koi = { DisplayName = if clean then "KOI BUNDLE" else "TEST BUNDLE", ProductId = 9, GiftProductId = 10 } } },
			ItemCatalog = {
				Items = { InkAK = { DisplayName = "Ink AK" }, Gun = { DisplayName = if clean then "Latest Gun" else "Latest Test Gun" } },
				Skins = { Paint = { DisplayName = "Testing Paint" } }, -- "Testing" is not the word "test"
			},
			RankedConfig = { Storage = { UseDataStores = clean } },
			QueueConfig = {
				Playlists = {
					Ranked4v4 = { Ranked = true, Queueable = true },
					DevRanked = { Ranked = true, Queueable = true, StudioOnly = true },
					Quick = { Queueable = true, MapPool = { "Arena" } },
				},
			},
			RotationConfig = { Maps = { { MapId = "Plaza" } } },
			Maps = maps,
			ServerStorage = storage,
			Drafts = drafts,
			ScanRoots = { scan },
		},
	}
end

local function has(list: { string }, part: string): boolean
	for _, line in list do
		if string.find(line, part, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("LaunchCheck rules (fakes)", function()
		t.it("a clean place is Ok with no errors or warnings", function()
			local f = fakes(true)
			local r = LaunchCheck.Run(f.Opts)
			t.expect(r.Ok).toBe(true)
			t.expect(#r.Errors).toBe(0)
			t.expect(#r.Warnings).toBe(0)
			f.Root:Destroy()
		end)

		t.it("errors: product ids of 0, a \"test\" name, ranked storage off while queueable, leftover test maps", function()
			local f = fakes(false)
			local r = LaunchCheck.Run(f.Opts)
			t.expect(r.Ok).toBe(false)
			t.expect(has(r.Errors, "ShopCatalog.DealPool.DealA.ProductId = 0")).toBe(true)
			t.expect(has(r.Errors, "ShopCatalog.DealGiftProducts.Epic = 0")).toBe(true)
			t.expect(has(r.Errors, "\"TEST BUNDLE\"")).toBe(true)
			t.expect(has(r.Errors, "\"Latest Test Gun\"")).toBe(true)
			t.expect(has(r.Errors, "Testing Paint")).toBe(false)
			t.expect(has(r.Errors, "ranked playlist Ranked4v4")).toBe(true)
			t.expect(has(r.Errors, "DevRanked")).toBe(false) -- Studio-only playlists don't count
			t.expect(has(r.Errors, "ServerStorage.Maps.OldTest")).toBe(true)
			t.expect(has(r.Errors, "ServerStorage.Maps.SpecArena")).toBe(true)
			t.expect(has(r.Errors, "Maps.Arena")).toBe(false) -- used by a playlist
			t.expect(has(r.Errors, "GiftProductId")).toBe(false) -- 7 is a real id
			f.Root:Destroy()
		end)

		t.it("warnings: rollback folders, the Drafts size, the known failing asset ids still referenced", function()
			local f = fakes(false)
			local r = LaunchCheck.Run(f.Opts)
			t.expect(has(r.Warnings, "ServerStorage.Foo_Rollback")).toBe(true)
			t.expect(has(r.Warnings, "ServerStorage.AuditRollback")).toBe(true)
			t.expect(has(r.Warnings, "ServerStorage.Keep")).toBe(false)
			t.expect(has(r.Warnings, "Drafts holds 1 parked screens (2 instances)")).toBe(true)
			t.expect(has(r.Warnings, "asset 106704634675254")).toBe(true)
			t.expect(has(r.Warnings, "asset 203785492")).toBe(true)
			t.expect(has(r.Warnings, "referenced 2 times")).toBe(true) -- 203785492: an attribute and a script
			f.Root:Destroy()
		end)

		t.it("SkipAssetScan leaves the asset warnings out", function()
			local f = fakes(false)
			f.Opts.SkipAssetScan = true
			local r = LaunchCheck.Run(f.Opts)
			t.expect(has(r.Warnings, "asset ")).toBe(false)
			f.Root:Destroy()
		end)

		-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false
		t.it("ranked removed (Enabled = false): no storage error; a ranked playlist still queueable is one", function()
			local f = fakes(true)
			f.Opts.RankedConfig = { Enabled = false, Storage = { UseDataStores = false } }
			f.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = false
			f.Opts.QueueConfig.Playlists.DevRanked.Queueable = false
			local r = LaunchCheck.Run(f.Opts)
			t.expect(r.Ok).toBe(true)
			t.expect(has(r.Errors, "UseDataStores")).toBe(false)
			f.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = true
			f.Opts.QueueConfig.Playlists.DevRanked.Queueable = nil -- not closed: still queueable
			r = LaunchCheck.Run(f.Opts)
			t.expect(r.Ok).toBe(false)
			t.expect(has(r.Errors, "RankedConfig.Enabled is false but ranked playlist Ranked4v4 is still queueable")).toBe(true)
			t.expect(has(r.Errors, "ranked playlist DevRanked is still queueable")).toBe(true) -- Studio-only ones too
			t.expect(has(r.Errors, "UseDataStores")).toBe(false) -- the storage rule passes while ranked is removed
			t.expect(has(r.Errors, "Quick")).toBe(false) -- not ranked
			f.Root:Destroy()
		end)

		t.it("refuses outside Studio, and Report() lists it all", function()
			local r = LaunchCheck.Run({ IsStudio = false })
			t.expect(r.Ok).toBe(false)
			t.expect(r.Errors[1]).toBe("LaunchCheck runs in Studio only")
			local f = fakes(false)
			local text = LaunchCheck.Report(f.Opts)
			t.expect(string.find(text, "LaunchCheck: NOT READY", 1, true) ~= nil).toBe(true)
			t.expect(string.find(text, "ERROR   ", 1, true) ~= nil).toBe(true)
			t.expect(string.find(text, "warning ", 1, true) ~= nil).toBe(true)
			f.Root:Destroy()
		end)
	end)
end
