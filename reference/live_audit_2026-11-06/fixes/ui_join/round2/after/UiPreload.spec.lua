--!strict
-- UIKit/UiPreload (2026-10-10, user request: the UI must be preloaded for gameplay): Client/UI/UiPreload collects
-- every picture under the designer screens (hidden parts too), the HUD's headshot urls, and preloads them in
-- background batches, each once, with the combatants' headshots as records appear or change. Specs drive it with a
-- fake Preload (no network).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UiPreload = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiPreload)

local function image(parent: Instance, class: string, props: { [string]: any }): Instance
	local object = Instance.new(class)
	for key, value in props do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end

-- `root.A.B.C` by names (nil when a step is missing).
local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

-- Waits (yielding) until the handle has nothing left to do, at most `limit` seconds.
local function settle(handle: UiPreload.Handle, limit: number)
	local began = os.clock()
	while not handle:Inspect().Done and os.clock() - began < limit do
		task.wait()
	end
end

return function(t: TestKit.Context)
	t.describe("UiPreload", function()
		t.it("collects every picture under the roots once, hidden parts included, skipping empty / built-in ones", function()
			local root = Instance.new("Frame")
			local hidden = image(root, "Frame", { Visible = false })
			image(root, "ImageLabel", { Image = "rbxassetid://1" })
			image(hidden, "ImageButton", { Image = "rbxassetid://2", HoverImage = "rbxassetid://3", PressedImage = "rbxassetid://1" })
			image(hidden, "ImageLabel", { Image = "" })
			image(hidden, "ImageLabel", { Image = "rbxasset://textures/ui/GuiImagePlaceholder.png" })
			local part = Instance.new("Part")
			image(part, "Decal", { Texture = "rbxassetid://4" })
			image(part, "SpecialMesh", { MeshId = "rbxassetid://5", TextureId = "rbxassetid://4" })
			local ids = UiPreload.collect({ root, part })
			table.sort(ids)
			t.expect(ids).toEqual({
				"rbxassetid://1",
				"rbxassetid://2",
				"rbxassetid://3",
				"rbxassetid://4",
				"rbxassetid://5",
			})
			-- what gets preloaded: the first instance holding each id (an image's type comes from its holder)
			local holders = UiPreload.targets({ root, part })
			local classes: { string } = {}
			for _, holder in holders do
				table.insert(classes, holder.ClassName)
			end
			t.expect(classes).toEqual({ "ImageButton", "Decal", "SpecialMesh" })
			root:Destroy()
			part:Destroy()
		end)

		t.it("builds the HUD's headshot url (the kill bar's, the death screen's, the map's)", function()
			t.expect(UiPreload.headshot(156)).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect(UiPreload.headshot(156.0)).toBe(UiPreload.headshot(156))
			t.expect(UiPreload.headshot(0)).toBeNil()
			t.expect(UiPreload.headshot(-3)).toBeNil()
			t.expect(UiPreload.headshot(nil)).toBeNil()
			t.expect(UiPreload.headshot("156")).toBeNil()
		end)

		t.it("preloads the screens' pictures and the combatants' headshots in batches, each once", function()
			local root = Instance.new("Frame")
			for index = 1, 7 do
				image(root, "ImageLabel", { Image = "rbxassetid://" .. (100 + index) })
			end
			local records = Instance.new("Folder")
			local first = Instance.new("Configuration")
			first.Name = "1"
			first:SetAttribute("UserId", 68666864)
			first.Parent = records
			local bot = Instance.new("Configuration")
			bot.Name = "2"
			bot:SetAttribute("UserId", 0)
			bot:SetAttribute("AvatarUserId", 156) -- a bot wears an avatar: its AvatarUserId wins
			bot.Parent = records
			local batches: { { string } } = {}
			local loaded: { string } = {}
			local saveBatch = UiPreload.BatchSize
			UiPreload.BatchSize = 3
			local handle = UiPreload.Start({
				Screens = { root },
				Records = records,
				Preload = function(items: { any }, report: (string, boolean) -> ())
					table.insert(batches, table.clone(items))
					for _, item in items do
						local id = if typeof(item) == "Instance" then (item :: any).Image else item
						table.insert(loaded, id)
						report(id, true)
					end
				end,
			})
			settle(handle, 2)
			UiPreload.BatchSize = saveBatch
			local seen = handle:Inspect()
			t.expect(seen.Done).toBe(true)
			t.expect(seen.Headshots).toBe(2)
			t.expect(seen.Loaded).toBe(9)
			t.expect(seen.Failed).toBe(0)
			local instances, strings = 0, 0
			for _, batch in batches do
				t.expect(#batch <= 3).toBe(true)
				for _, item in batch do
					if typeof(item) == "Instance" then
						instances += 1
					else
						strings += 1
					end
				end
			end
			t.expect(instances).toBe(7) -- the pictures go through their ImageLabels
			t.expect(strings).toBe(2) -- the headshot urls as strings
			t.expect(table.find(loaded, UiPreload.headshot(68666864) :: string) ~= nil).toBe(true)
			t.expect(table.find(loaded, UiPreload.headshot(156) :: string) ~= nil).toBe(true)
			-- a new combatant, and one changing avatar: their headshots follow; the same id again is not reloaded
			local late = Instance.new("Configuration")
			late.Name = "3"
			late:SetAttribute("AvatarUserId", 1)
			late.Parent = records
			bot:SetAttribute("AvatarUserId", 261)
			first:SetAttribute("UserId", 68666864)
			handle:Push({ "rbxassetid://101", "rbxassetid://999" })
			settle(handle, 2)
			seen = handle:Inspect()
			t.expect(seen.Headshots).toBe(4)
			t.expect(seen.Loaded).toBe(12)
			t.expect(table.find(loaded, UiPreload.headshot(261) :: string) ~= nil).toBe(true)
			local count = 0
			for _, id in loaded do
				if id == "rbxassetid://101" then
					count += 1
				end
			end
			t.expect(count).toBe(1)
			-- stopped: nothing more
			handle:Stop()
			handle:Push({ "rbxassetid://1000" })
			late:SetAttribute("AvatarUserId", 7)
			task.wait()
			t.expect(handle:Inspect().Queued).toBe(seen.Queued)
			root:Destroy()
			records:Destroy()
		end)

		t.it("counts a failed batch as failed, carries on and tries it once more", function()
			local root = Instance.new("Frame")
			for index = 1, 4 do
				image(root, "ImageLabel", { Image = "rbxassetid://" .. (200 + index) })
			end
			local calls = 0
			local saveBatch = UiPreload.BatchSize
			local saveDelay = UiPreload.RetryDelay
			UiPreload.BatchSize = 2
			UiPreload.RetryDelay = 0
			local handle = UiPreload.Start({
				Screens = { root },
				Preload = function(items: { any }, report: (string, boolean) -> ())
					calls += 1
					if calls == 1 then
						error("network")
					end
					for _, item in items do
						report(if typeof(item) == "Instance" then (item :: any).Image else item, true)
					end
				end,
			})
			settle(handle, 2)
			UiPreload.BatchSize = saveBatch
			UiPreload.RetryDelay = saveDelay
			local seen = handle:Inspect()
			t.expect(seen.Failed).toBe(2)
			t.expect(seen.Retried).toBe(2) -- the failed batch was tried once more and loaded
			t.expect(seen.Loaded).toBe(4)
			t.expect(seen.Done).toBe(true)
			handle:Stop()
			root:Destroy()
		end)

		t.it("tries a failed one once more after RetryDelay (a slow boot's timeouts), then gives up", function()
			local root = Instance.new("Frame")
			image(root, "ImageLabel", { Image = "rbxassetid://301" })
			image(root, "ImageLabel", { Image = "rbxassetid://302" })
			local tries: { [string]: number } = {}
			local saveDelay = UiPreload.RetryDelay
			UiPreload.RetryDelay = 0
			local handle = UiPreload.Start({
				Screens = { root },
				Preload = function(items: { any }, report: (string, boolean) -> ())
					for _, item in items do
						local id = if typeof(item) == "Instance" then (item :: any).Image else item
						tries[id] = (tries[id] or 0) + 1
						-- 301 times out the first time; 302 never loads
						report(id, (id == "rbxassetid://301" and tries[id] > 1))
					end
				end,
			})
			settle(handle, 2)
			UiPreload.RetryDelay = saveDelay
			local seen = handle:Inspect()
			t.expect(seen.Done).toBe(true)
			t.expect(tries["rbxassetid://301"]).toBe(2)
			t.expect(tries["rbxassetid://302"]).toBe(2) -- once more, then given up
			t.expect(seen.Retried).toBe(2)
			t.expect(seen.Loaded).toBe(1)
			t.expect(seen.Failed).toBe(3)
			handle:Stop()
			root:Destroy()
		end)

		-- (2026-11-06, live audit S3: reference/live_audit_2026-11-06/fixes/ui_join) the lobby's "(2 failed)" kept no ids
		t.it("(2026-11-06) names the failed ids: Inspect's FailedIds and one log line per drain", function()
			local root = Instance.new("Frame")
			local avatar = image(root, "ImageLabel", { Name = "Avatar", Image = "rbxassetid://401" })
			image(root, "ImageLabel", { Image = "rbxassetid://402" })
			image(root, "ImageLabel", { Image = "rbxassetid://403" })
			local tries: { [string]: number } = {}
			local lines: { string } = {}
			local saveDelay = UiPreload.RetryDelay
			UiPreload.RetryDelay = 0
			local handle = UiPreload.Start({
				Screens = { root },
				Log = function(message: string)
					table.insert(lines, message)
				end,
				Preload = function(items: { any }, report: (string, boolean) -> ())
					for _, item in items do
						local id = if typeof(item) == "Instance" then (item :: any).Image else item
						tries[id] = (tries[id] or 0) + 1
						-- 401 and the headshot never load; 402 times out once; 403 loads
						report(id, id == "rbxassetid://403" or (id == "rbxassetid://402" and tries[id] > 1))
					end
				end,
			})
			settle(handle, 2)
			local seen = handle:Inspect()
			t.expect(seen.Done).toBe(true)
			t.expect(seen.Failed).toBe(3)
			t.expect(seen.FailedIds).toEqual({ "rbxassetid://401", "rbxassetid://402" })
			t.expect(#lines).toBe(1)
			local line = lines[1] or ""
			t.expect(string.find(line, "(3 failure report(s) so far)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(line, "rbxassetid://401 x2 @ " .. avatar:GetFullName(), 1, true) ~= nil).toBe(true)
			t.expect(string.find(line, "rbxassetid://402 x1 loaded on retry", 1, true) ~= nil).toBe(true)
			t.expect(string.find(line, "rbxassetid://403", 1, true)).toBeNil()
			-- a later drain (a bot's headshot that fails) names only what is new
			local url = UiPreload.headshot(156) :: string
			handle:Push({ url })
			settle(handle, 2)
			UiPreload.RetryDelay = saveDelay
			t.expect(#lines).toBe(2)
			local later = lines[2] or ""
			t.expect(string.find(later, url .. " x2", 1, true) ~= nil).toBe(true)
			t.expect(string.find(later, "rbxassetid://401", 1, true)).toBeNil()
			t.expect(handle:Inspect().FailedIds).toEqual({ "rbxassetid://401", "rbxassetid://402", url })
			handle:Stop()
			root:Destroy()
		end)

		t.it("(2026-11-06) keeps the first FailedKeep ids, counts the rest, and names a whole failed batch's ids", function()
			local root = Instance.new("Frame")
			for index = 1, 5 do
				image(root, "ImageLabel", { Image = "rbxassetid://" .. (500 + index) })
			end
			local lines: { string } = {}
			local saveKeep, saveDelay = UiPreload.FailedKeep, UiPreload.RetryDelay
			UiPreload.FailedKeep = 3
			UiPreload.RetryDelay = 0
			local handle = UiPreload.Start({
				Screens = { root },
				Log = function(message: string)
					table.insert(lines, message)
				end,
				Preload = function(_items: { any }, _report: (string, boolean) -> ())
					error("network") -- every batch fails whole (no per-id report)
				end,
			})
			settle(handle, 2)
			UiPreload.FailedKeep = saveKeep
			UiPreload.RetryDelay = saveDelay
			local seen = handle:Inspect()
			t.expect(seen.Failed).toBe(10) -- 5 pictures, each tried twice
			t.expect(seen.FailedIds).toEqual({ "rbxassetid://501", "rbxassetid://502", "rbxassetid://503" })
			t.expect(#lines).toBe(1)
			t.expect(string.find(lines[1] or "", "rbxassetid://501 x2", 1, true) ~= nil).toBe(true)
			t.expect(string.find(lines[1] or "", "+2 more id(s)", 1, true) ~= nil).toBe(true)
			handle:Stop()
			root:Destroy()
		end)

		-- (2026-11-07, live audit C2: reference/live_audit_2026-11-06/fixes/ui_join, Round 2) the loading screen waits
		-- for what it reveals only: those roots go first and report their own progress
		t.it("(2026-11-07) preloads the priority roots first and reports their own progress (Priority)", function()
			local rest = Instance.new("Frame")
			for index = 1, 6 do
				image(rest, "ImageLabel", { Image = "rbxassetid://" .. (600 + index) })
			end
			local lobby = Instance.new("Frame")
			for index = 1, 3 do
				image(lobby, "ImageLabel", { Image = "rbxassetid://" .. (700 + index) })
			end
			image(lobby, "ImageLabel", { Image = "rbxassetid://601" }) -- shared with the rest: the lobby needs it too
			local order: { string } = {}
			local saveBatch = UiPreload.BatchSize
			UiPreload.BatchSize = 2
			local handle = UiPreload.Start({
				Screens = { rest, lobby },
				Priority = { lobby },
				Preload = function(items: { any }, report: (string, boolean) -> ())
					for _, item in items do
						local id = if typeof(item) == "Instance" then (item :: any).Image else item
						table.insert(order, id)
						report(id, true)
					end
					task.wait()
				end,
			})
			t.expect((handle:Inspect().Priority :: any).Queued).toBe(4)
			settle(handle, 2)
			UiPreload.BatchSize = saveBatch
			local seen = handle:Inspect()
			t.expect(seen.Done).toBe(true)
			t.expect(seen.Loaded).toBe(9)
			local p = seen.Priority :: any
			t.expect(p.Done).toBe(true)
			t.expect(p.Settled).toBe(4)
			t.expect(p.Failed).toBe(0)
			t.expect(p.Seconds >= 0).toBe(true)
			local head = { order[1], order[2], order[3], order[4] }
			table.sort(head)
			t.expect(head).toEqual({ "rbxassetid://601", "rbxassetid://701", "rbxassetid://702", "rbxassetid://703" })
			handle:Stop()
			rest:Destroy()
			lobby:Destroy()
		end)

		t.it("(2026-11-07) Prioritize mid-run: waiting holders jump the queue, tried ids count as settled", function()
			local rest = Instance.new("Frame")
			for index = 1, 8 do
				image(rest, "ImageLabel", { Image = "rbxassetid://" .. (800 + index) })
			end
			local hud = Instance.new("Frame")
			image(hud, "ImageLabel", { Image = "rbxassetid://801" }) -- in the batch in flight
			image(hud, "ImageLabel", { Image = "rbxassetid://808" }) -- waiting at the back of the queue
			image(hud, "ImageLabel", { Image = "rbxassetid://900" }) -- new
			local order: { string } = {}
			local held = true
			local saveBatch = UiPreload.BatchSize
			UiPreload.BatchSize = 2
			local handle = UiPreload.Start({
				Screens = { rest },
				Preload = function(items: { any }, report: (string, boolean) -> ())
					local began = os.clock()
					while held and os.clock() - began < 2 do
						task.wait() -- the first batch stays in flight until Prioritize ran
					end
					for _, item in items do
						local id = if typeof(item) == "Instance" then (item :: any).Image else item
						table.insert(order, id)
						report(id, true)
					end
				end,
			})
			t.expect(handle:Inspect().Priority).toBeNil() -- none asked yet
			handle:Prioritize({ hud })
			local asked = handle:Inspect().Priority :: any
			t.expect(asked.Queued).toBe(3)
			t.expect(asked.Done).toBe(false)
			held = false
			settle(handle, 3)
			UiPreload.BatchSize = saveBatch
			t.expect(order[1]).toBe("rbxassetid://801")
			t.expect(order[2]).toBe("rbxassetid://802")
			local next2 = { order[3], order[4] }
			table.sort(next2)
			t.expect(next2).toEqual({ "rbxassetid://808", "rbxassetid://900" })
			local seen = handle:Inspect()
			t.expect(seen.Loaded).toBe(9)
			t.expect((seen.Priority :: any).Done).toBe(true)
			t.expect((seen.Priority :: any).Settled).toBe(3)
			-- asked again later (the Studio trip's next screen): all tried already, done at once; an empty set too
			handle:Prioritize({ hud })
			t.expect((handle:Inspect().Priority :: any).Done).toBe(true)
			handle:Prioritize({})
			local empty = handle:Inspect().Priority :: any
			t.expect(empty.Queued).toBe(0)
			t.expect(empty.Done).toBe(true)
			t.expect(handle:Inspect().Queued).toBe(9)
			handle:Stop()
			rest:Destroy()
			hud:Destroy()
		end)

		t.it("covers the live designer screens: the death screen's border, the damage arrow, the respawn wipe", function()
			local folder = StarterGui:FindFirstChild(Keys.Instances.StarterUi)
				or ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
			if folder == nil then
				t.fail("no designer screens")
				return
			end
			local screens: { Instance } = {}
			for _, child in folder:GetChildren() do
				if child:IsA("ScreenGui") then
					table.insert(screens, child)
				end
			end
			local ids = UiPreload.collect(screens)
			t.expect(#ids > 40).toBe(true)
			for _, path in { "SplattedScreen.Screen.Border.TileR0C0", "GameplayHUDScreen.Screen.IncomingShot.Indicator", "InkSplatterScreen.Screen.GooWipe.Hole" } do
				local part = node(folder, path)
				if part ~= nil and part:IsA("ImageLabel") and part.Image ~= "" then
					t.expect(if table.find(ids, part.Image) ~= nil then path else "missing " .. path).toBe(path)
				end
			end
			-- the HUD's gun models too
			local models = ReplicatedStorage:FindFirstChild("WeaponModels")
			if models ~= nil and #UiPreload.collect({ models }) > 0 then
				t.expect(#UiPreload.collect({ models, table.unpack(screens) }) > #ids).toBe(true)
			end
		end)
	end)
end
