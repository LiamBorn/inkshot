--!strict
--[[
	Crates/CrateController (skin crates build, helper C2, 2026-10-12; build/CONTRACT.md §3, §4 "CrateController"):
	payload routing (lobby vs deployed, Pedestal only for its opener, duplicates, finished and late shows), the one
	step loop, the LOD choice (CrateLod), the opener overlay (CrateOverlay: slam, burst, results strip, builds and
	cleans), results sorting, the feed (CrateFeed: lobby pill vs HUD pill, timed to the open) and the preview payload.
	A stand-in CrateShow and environment (CrateController:UseShow / :UseEnv): Edit mode, no Workspace writes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CrateController = require(Controllers.CrateController) :: any
local CrateLod = require(Controllers.CrateController.CrateLod) :: any
local CrateFeed = require(Controllers.CrateController.CrateFeed) :: any
local CrateOverlay = require(Controllers.CrateController.CrateOverlay) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath) :: any

local ME = 4242
local GUEST = 777

-- A stand-in for Client.Crates.CrateShow: records every play, step and stop.
local function fakeShow(): any
	local show = { Plays = {} :: { any } }
	function show.play(data: any, opts: any): any
		local handle = { Data = data, Opts = opts, Steps = 0, Stopped = false, LastNow = nil :: number?, Lods = {} :: { string } }
		function handle.Step(self: any, now: number)
			self.Steps += 1
			self.LastNow = now
		end
		function handle.Stop(self: any)
			self.Stopped = true
		end
		function handle.IsDone(_self: any): boolean
			return false
		end
		function handle.GetState(self: any): any
			return { Steps = self.Steps }
		end
		function handle.SetLod(self: any, lod: string)
			table.insert(self.Lods, lod)
		end
		table.insert(show.Plays, handle)
		return handle
	end
	return show
end

local function world(): (any, any, Folder)
	local state = {
		Now = 1000,
		InLobby = true,
		Camera = Vector3.new(0, 10, 20) :: Vector3?,
		Pedestal = CFrame.new(0, 5, 0) :: CFrame?,
		Hud = {} :: { string },
		Walkers = {} :: { [number]: BasePart },
	}
	local holder = Instance.new("Folder")
	holder.Name = "CrateSpecGui"
	local env = {
		UserId = function(): number
			return ME
		end,
		DisplayName = function(): string
			return "Me"
		end,
		InLobby = function(): boolean
			return state.InLobby
		end,
		Clock = function(): number
			return state.Now
		end,
		Camera = function(): Vector3?
			return state.Camera
		end,
		Pedestal = function(): CFrame?
			return state.Pedestal
		end,
		Walker = function(userId: number): BasePart?
			return state.Walkers[userId]
		end,
		Gui = function(): Instance
			return holder
		end,
		Hud = function(text: string, _seconds: number)
			table.insert(state.Hud, text)
		end,
		Reduced = function(): boolean
			return false
		end,
		CameraObject = function(): Camera?
			return nil -- never the Studio edit camera
		end,
	}
	return state, env, holder
end

-- A CONTRACT §3 payload (StreetPaint): opts { Count, Rarities, UserId, Place, StartAt, Origin, Dupe = k }
local function payload(id: string, opts: any?): any
	local o = opts or {}
	local count = o.Count or 1
	local rarities = o.Rarities or {}
	local items = {}
	local best = 1
	for k = 1, count do
		local tier = rarities[k] or "Common"
		local pool = CrateConfig.skinsOf("StreetPaint", tier)
		if #pool == 0 then
			pool = CrateConfig.skinsOf("StreetPaint", "Legendary")
		end
		local skin = pool[1 + (k % #pool)]
		items[k] = {
			Slot = k,
			SkinId = skin.SkinId,
			ItemId = skin.ItemId,
			Rarity = tier,
			Pos = if o.Place == "Pedestal" then nil else Vector3.new(k * 3, 0, -20),
			Seed = k,
			Dupe = o.Dupe == k,
			Refund = if o.Dupe == k then 750 else 0,
		}
		best = math.max(best, CrateConfig.tierOrder(tier))
	end
	local place = o.Place or "Plate"
	return {
		SessionId = id,
		UserId = o.UserId or ME,
		DisplayName = "Opener",
		CrateId = "StreetPaint",
		StartAt = o.StartAt or 1000,
		Place = place,
		Origin = if place == "Pedestal" then nil else (o.Origin or Vector3.new(0, 0, -20)),
		Yaw = 0,
		Best = best,
		Refund = 0,
		Items = items,
	}
end

local function shows(): { any }
	return CrateController:Inspect().Shows
end

return function(t: TestKit.Context)
	t.describe("CrateController", function()
		local state: any, env: any, holder: Folder
		local show: any

		t.beforeEach(function()
			state, env, holder = world()
			show = fakeShow()
			CrateController:UseEnv(env)
			CrateController:UseShow(show)
		end)

		t.afterEach(function()
			CrateController:Stop()
			holder:Destroy()
		end)

		t.it("is a client Loader unit after UIController that never yields on require", function()
			t.expect(CrateController.Name).toBe("CrateController")
			t.expect(table.find(CrateController.Dependencies, "UIController")).never.toBeNil()
			t.expect(type(CrateController.Init)).toBe("function")
			t.expect(type(CrateController.Start)).toBe("function")
			t.expect(type(CrateController.HandleShow)).toBe("function")
			t.expect(type(CrateController.HandleFeed)).toBe("function")
			t.expect(type(CrateController.Step)).toBe("function")
		end)

		t.it("plays every lobby opening through CrateShow: the opener's own Full, the others' flagged as guests", function()
			local played, reason = CrateController:HandleShow(payload("A"))
			t.expect(played).toBe(true)
			t.expect(reason).toBe("Playing")
			local own = show.Plays[1]
			t.expect(own.Opts.IsOpener).toBe(true)
			t.expect(own.Opts.Lod).toBe("Full")
			t.expect(own.Opts.OriginCFrame).toBeNil()
			t.expect(type(own.Opts.Clock)).toBe("function")
			t.expect(own.Opts.Clock()).toBe(1000)
			-- no walker: the collect flight aims above the payload's Origin
			t.expect(own.Opts.OpenerPosition()).toEqual(Vector3.new(0, 3.6, -20))
			local root = Instance.new("Part")
			root.CFrame = CFrame.new(5, 3, 5)
			state.Walkers[ME] = root
			t.expect(own.Opts.OpenerPosition()).toEqual(Vector3.new(5, 3 + CrateController.ChestHeight, 5))
			root:Destroy()
			t.expect((CrateController:HandleShow(payload("B", { UserId = GUEST })))).toBe(true)
			t.expect(show.Plays[2].Opts.IsOpener).toBe(false)
			t.expect(#shows()).toBe(2)
		end)

		t.it("ignores openings while deployed and ends every show when the player deploys", function()
			state.InLobby = false
			local played, reason = CrateController:HandleShow(payload("A"))
			t.expect(played).toBe(false)
			t.expect(reason).toBe("Deployed")
			t.expect(#show.Plays).toBe(0)
			state.InLobby = true
			CrateController:HandleShow(payload("B", { Count = 3, Rarities = { "Legendary" } }))
			CrateController:HandleShow(payload("C", { UserId = GUEST }))
			t.expect(#shows()).toBe(2)
			t.expect(CrateController:GetOverlay():Inspect().Opening).never.toBeNil()
			state.InLobby = false
			CrateController:Step(1001)
			t.expect(#shows()).toBe(0)
			t.expect(show.Plays[1].Stopped).toBe(true)
			t.expect(show.Plays[2].Stopped).toBe(true)
			t.expect(CrateController:GetOverlay():Inspect().Opening).toBeNil()
		end)

		t.it("plays a Pedestal opening only for its opener, on PedestalTop facing the camera", function()
			local played, reason = CrateController:HandleShow(payload("G", { UserId = GUEST, Place = "Pedestal" }))
			t.expect(played).toBe(false)
			t.expect(reason).toBe("NotOpener")
			t.expect((CrateController:HandleShow(payload("P", { Place = "Pedestal" })))).toBe(true)
			local origin = show.Plays[1].Opts.OriginCFrame :: CFrame
			t.expect(origin.Position).toEqual(Vector3.new(0, 5, 0))
			t.expect((origin.LookVector - Vector3.new(0, 0, 1)).Magnitude < 1e-4).toBe(true) -- toward the camera
			-- a camera far away (another shot): the part's own look
			local frame = CrateController.pedestalFrame(CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0)), Vector3.new(0, 0, 500))
			t.expect((frame.LookVector - Vector3.new(1, 0, 0)).Magnitude < 1e-4).toBe(true)
			state.Pedestal = nil
			local _, missing = CrateController:HandleShow(payload("Q", { Place = "Pedestal" }))
			t.expect(missing).toBe("NoPedestal")
		end)

		t.it("skips duplicates, bad payloads and finished shows, and starts a late one mid-show", function()
			CrateController:HandleShow(payload("A"))
			local _, again = CrateController:HandleShow(payload("A"))
			t.expect(again).toBe("Duplicate")
			t.expect((select(2, CrateController:HandleShow({ SessionId = "X" })))).toBe("Invalid")
			t.expect((select(2, CrateController:HandleShow(nil)))).toBe("Invalid")
			local old = payload("Old", { StartAt = 1000 - 100 })
			t.expect((select(2, CrateController:HandleShow(old)))).toBe("Over")
			local late = payload("Late", { StartAt = 1000 - 3 })
			t.expect((CrateController:HandleShow(late))).toBe(true)
			CrateController:Step(1000)
			t.expect(show.Plays[2].LastNow).toBe(1000)
			t.expect(#show.Plays).toBe(2)
		end)

		t.it("steps every show from one loop and drops it after its End", function()
			CrateController:HandleShow(payload("A", { Count = 2 }))
			CrateController:HandleShow(payload("B", { UserId = GUEST }))
			CrateController:Step(1000.5)
			CrateController:Step(1000.6)
			t.expect(show.Plays[1].Steps).toBe(2)
			t.expect(show.Plays[2].Steps).toBe(2)
			t.expect(show.Plays[1].LastNow).toBe(1000.6)
			local finish = 1000 + CrateMath.duration(2, 1)
			CrateController:Step(finish + CrateController.EndGrace + 0.01)
			t.expect(show.Plays[1].Stopped).toBe(true)
			t.expect(#shows()).toBe(0)
		end)

		t.it("chooses the LOD: the own show Full, then the nearest Full (3 at most), Lite to 220, none beyond", function()
			local camera = Vector3.zero
			local function at(distance: number): Vector3
				return Vector3.new(distance, 0, 0)
			end
			local chosen = CrateLod.choose({
				{ Id = "own", Position = at(500), IsOpener = true },
				{ Id = "a", Position = at(30), IsOpener = false },
				{ Id = "b", Position = at(60), IsOpener = false },
				{ Id = "c", Position = at(90), IsOpener = false },
				{ Id = "d", Position = at(150), IsOpener = false },
				{ Id = "e", Position = at(250), IsOpener = false },
			}, camera)
			t.expect(chosen.own).toBe("Full")
			t.expect(chosen.a).toBe("Full")
			t.expect(chosen.b).toBe("Full")
			t.expect(chosen.c).toBe("Lite") -- 3 Full already (the own one counts)
			t.expect(chosen.d).toBe("Lite")
			t.expect(chosen.e).toBeNil()
			-- a show keeps its LOD a little past the edge
			local kept = CrateLod.choose({
				{ Id = "x", Position = at(CrateLod.FullRadius + 5), IsOpener = false, Current = "Full" },
				{ Id = "y", Position = at(CrateLod.FullRadius + 5), IsOpener = false },
				{ Id = "z", Position = at(CrateLod.LiteRadius + 5), IsOpener = false, Current = "Lite" },
			}, camera)
			t.expect(kept.x).toBe("Full")
			t.expect(kept.y).toBe("Lite")
			t.expect(kept.z).toBe("Lite")
			t.expect(CrateLod.Interval <= 0.3).toBe(true)
		end)

		t.it("waits for a far show, starts it mid-show in range, and stops it when out of range", function()
			state.Camera = Vector3.new(0, 0, 0)
			local far = payload("Far", { UserId = GUEST, Origin = Vector3.new(400, 0, 0) })
			local played, reason = CrateController:HandleShow(far)
			t.expect(played).toBe(true)
			t.expect(reason).toBe("Waiting")
			t.expect(#show.Plays).toBe(0)
			state.Camera = Vector3.new(300, 0, 0) -- 100 studs: Full
			CrateController:Step(1001)
			t.expect(#show.Plays).toBe(1)
			t.expect(show.Plays[1].Opts.Lod).toBe("Full")
			state.Camera = Vector3.new(220, 0, 0) -- 180 studs: Lite (applied through SetLod)
			CrateController:Step(1001 + CrateLod.Interval)
			t.expect(show.Plays[1].Lods[1]).toBe("Lite")
			state.Camera = Vector3.new(-200, 0, 0) -- 600 studs: none
			CrateController:Step(1001 + 2 * CrateLod.Interval)
			t.expect(show.Plays[1].Stopped).toBe(true)
			t.expect(shows()[1].Playing).toBe(false)
		end)

		t.it("knows the slam and burst tiers and sorts the results best first (ties in drop order)", function()
			t.expect((CrateOverlay.slamFor(3))).toBeNil()
			t.expect((CrateOverlay.slamFor(4))).toBe("EPIC!")
			t.expect((CrateOverlay.slamFor(5))).toBe("LEGENDARY!")
			t.expect((CrateOverlay.slamFor(6))).toBe("MYTHIC!")
			t.expect(CrateOverlay.burstFor(4)).toBeNil()
			t.expect(CrateOverlay.burstFor(5)).toBe(1.1)
			t.expect(CrateOverlay.tierColor("Mythic")).toEqual(Color3.fromHex("#FFC93D"))
			t.expect(CrateOverlay.tierColor("Legendary")).toEqual(Color3.fromRGB(232, 96, 104))
			t.expect(CrateOverlay.tierLabel("Mythic")).toBe("MYTHIC")
			t.expect(CrateOverlay.tierLabel("Nope")).toBe("COMMON")
			local data = payload("S", { Count = 5, Rarities = { "Common", "Rare", "Common", "Legendary", "Rare" }, Dupe = 3 })
			local sorted = CrateOverlay.sortResults(data.Items)
			t.expect(#sorted).toBe(5)
			t.expect(sorted[1].Rarity).toBe("Legendary")
			t.expect(sorted[2].Index).toBe(2)
			t.expect(sorted[3].Index).toBe(5)
			t.expect(sorted[4].Index).toBe(1)
			t.expect(sorted[5].Index).toBe(3)
			t.expect(sorted[5].Dupe).toBe(true)
			t.expect(sorted[5].Refund).toBe(750)
			t.expect(sorted[1].Gun).toBe(CrateFeed.shortGun(sorted[1].ItemId))
			t.expect(CrateFeed.gunName("InkBurstRifle")).toBe("Ink Burst Rifle")
			t.expect(CrateFeed.shortGun("InkRPG")).toBe("RPG")
		end)

		t.it("builds the opener overlay, plays slam / burst / strip on the show's clock, and cleans up", function()
			local overlay = CrateOverlay.new(holder)
			local gui = overlay.Gui
			t.expect(gui.Name).toBe("CrateOverlay")
			t.expect(gui.DisplayOrder).toBe(45)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ResetOnSpawn).toBe(false)
			local data = payload("O", { Count = 3, Rarities = { "Common", "Legendary", "Epic" }, Dupe = 1 })
			local times = CrateMath.times(3, 5)
			overlay:Begin(data, times)
			local open = data.StartAt + times.Open
			local info = overlay:Inspect()
			t.expect(info.Strip.Exists).toBe(true)
			t.expect(info.Strip.Title).toBe("UNBOXED ×3")
			t.expect(info.Strip.Cards[1].Rarity).toBe("Legendary")
			t.expect(info.Strip.Cards[2].Rarity).toBe("Epic")
			t.expect(info.Strip.Cards[3].Dupe).toBe("+750")
			overlay:Step(open - 0.5)
			info = overlay:Inspect()
			t.expect(info.Slam.Visible).toBe(false)
			t.expect(info.Strip.Visible).toBe(false)
			overlay:Step(open + 0.3)
			info = overlay:Inspect()
			t.expect(info.Slam.Visible).toBe(true)
			t.expect(info.Slam.Text).toBe("LEGENDARY!")
			t.expect(info.Burst.Visible).toBe(true)
			t.expect(info.Strip.Visible).toBe(false)
			overlay:Step(open + 2.5)
			info = overlay:Inspect()
			t.expect(info.Slam.Visible).toBe(false)
			t.expect(info.Burst.Visible).toBe(false)
			t.expect(info.Strip.Visible).toBe(true)
			t.expect(info.Strip.Cards[1].Visible).toBe(true)
			overlay:Step(data.StartAt + times.End + 1.9)
			t.expect(overlay:Inspect().Strip.Visible).toBe(true) -- stays to End + 2 s
			overlay:Step(data.StartAt + times.End + 2 + CrateOverlay.StripOut + 0.01)
			info = overlay:Inspect()
			t.expect(info.Opening).toBeNil()
			t.expect(gui:FindFirstChild("Results")).toBeNil()
			-- Epic best: slam, no burst; one crate: no strip
			local single = payload("E", { Count = 1, Rarities = { "Epic" } })
			local oneTimes = CrateMath.times(1, 4)
			overlay:Begin(single, oneTimes)
			overlay:Step(single.StartAt + oneTimes.Open + 0.3)
			info = overlay:Inspect()
			t.expect(info.Slam.Text).toBe("EPIC!")
			t.expect(info.Slam.Visible).toBe(true)
			t.expect(info.Burst.Visible).toBe(false)
			t.expect(info.Strip.Exists).toBe(false)
			overlay:Destroy()
			overlay:Destroy() -- idempotent
			t.expect(gui.Parent).toBeNil()
		end)

		t.it("routes a CrateFeed line: lobby pill after the reveal, HUD pill when deployed, none for the opener", function()
			local feed = CrateFeed.parse({
				Kind = "CrateFeed",
				Text = "Nightly unboxed Ink AK | Wildstyle",
				Data = { UserId = GUEST, SkinId = "InkAK_Wildstyle", Rarity = "Legendary", CrateId = "StreetPaint" },
			})
			t.expect(feed.Name).toBe("Nightly")
			t.expect(feed.Item).toBe("Ink AK | Wildstyle")
			t.expect(CrateFeed.plan(feed, { InLobby = true, LocalUserId = ME, OpenAt = 1005, Now = 1000 }).At).toBe(1005 + CrateFeed.RevealDelay)
			t.expect(CrateFeed.plan(feed, { InLobby = true, LocalUserId = ME, Now = 1000 }).Target).toBe("Lobby")
			t.expect(CrateFeed.plan(feed, { InLobby = false, LocalUserId = ME, Now = 1000 }).Target).toBe("Hud")
			t.expect(CrateFeed.plan(feed, { InLobby = true, LocalUserId = GUEST, Now = 1000 }).Target).toBe("Skip")
			local built = CrateFeed.parse({ Kind = "CrateFeed", Data = { SkinId = "InkSniper_Masterpiece", Rarity = "Legendary" } })
			t.expect(built.Item).toBe("Ink Sniper | Masterpiece")

			-- in the lobby: held until the guest's crates open, then the overlay's pill
			local guest = payload("G", { UserId = GUEST, Count = 1, Rarities = { "Legendary" } })
			CrateController:HandleShow(guest)
			local ok, target = CrateController:HandleFeed({ Kind = "CrateFeed", Text = "Nightly unboxed Ink AK | Wildstyle", Data = { UserId = GUEST, SkinId = "InkAK_Wildstyle", Rarity = "Legendary" } })
			t.expect(ok).toBe(true)
			t.expect(target).toBe("Lobby")
			local open = guest.StartAt + CrateMath.times(1, 5).Open
			CrateController:Step(open - 0.2)
			t.expect(CrateController:Inspect().PendingFeeds).toBe(1)
			CrateController:Step(open + 0.5)
			local info = CrateController:Inspect()
			t.expect(info.PendingFeeds).toBe(0)
			t.expect(info.LastFeed.Target).toBe("Lobby")
			t.expect(info.Overlay.Feed.Visible).toBe(true)
			t.expect(info.Overlay.Feed.Text).toBe("Nightly unboxed Ink AK | Wildstyle")
			t.expect(#state.Hud).toBe(0)

			-- deployed: the match HUD's pill (UIController:ShowCallout through env.Hud)
			state.InLobby = false
			state.Now = open + 1
			CrateController:HandleFeed({ Kind = "CrateFeed", Text = "Nightly unboxed Ink Sniper | Masterpiece", Data = { UserId = 9, Rarity = "Legendary" } })
			CrateController:Step(open + 1)
			t.expect(state.Hud[1]).toBe("Nightly unboxed Ink Sniper | Masterpiece")
			-- the opener's own line in the lobby: nothing (slam + strip say it)
			state.InLobby = true
			CrateController:HandleFeed({ Kind = "CrateFeed", Text = "Me unboxed Ink AK | Wildstyle", Data = { UserId = ME, Rarity = "Legendary" } })
			CrateController:Step(open + 2)
			t.expect(CrateController:Inspect().LastFeed.Target).toBe("Skip")
			t.expect(#state.Hud).toBe(1)
		end)

		t.it("shakes only the opener's camera, on top of the lobby camera's frame, without piling up", function()
			local camera = Instance.new("Camera")
			camera.CFrame = CFrame.new(0, 10, 0)
			env.CameraObject = function(): Camera
				return camera
			end
			CrateController:UseEnv(env)
			local offsets = { Vector3.new(0.2, 0, 0), Vector3.new(-0.1, 0.1, 0), Vector3.zero }
			local calls = 0
			local shaky = fakeShow()
			local play = shaky.play
			shaky.play = function(data: any, opts: any): any
				local handle = play(data, opts)
				function handle.Shake(_self: any, _now: number): Vector3
					if not opts.IsOpener then
						return Vector3.new(9, 9, 9) -- never used: guests do not shake
					end
					calls += 1
					return offsets[math.min(calls, #offsets)]
				end
				return handle
			end
			CrateController:UseShow(shaky)
			CrateController:HandleShow(payload("Own"))
			CrateController:HandleShow(payload("Guest", { UserId = GUEST }))
			CrateController:Step(1000.1)
			t.expect(camera.CFrame.Position).toEqual(Vector3.new(0.2, 10, 0))
			CrateController:Step(1000.2) -- nobody moved the camera: the old offset comes out, the new one goes in
			t.expect((camera.CFrame.Position - Vector3.new(-0.1, 10.1, 0)).Magnitude < 1e-5).toBe(true)
			camera.CFrame = CFrame.new(5, 10, 0) -- the lobby camera wrote its shot
			CrateController:Step(1000.3) -- no shake now: the fresh frame stays as written
			t.expect(camera.CFrame.Position).toEqual(Vector3.new(5, 10, 0))
			camera:Destroy()
		end)

		t.it("drives the real Client.Crates.CrateShow end to end when it is there (parts in a spec folder)", function()
			local crates = StarterPlayer.StarterPlayerScripts.Client:FindFirstChild("Crates")
			if crates == nil or crates:FindFirstChild("CrateShow") == nil then
				return -- helper C1's renderer not installed yet: nothing to drive
			end
			local parts = Instance.new("Folder")
			parts.Name = "CrateSpecParts"
			env.Folder = function(): Instance
				return parts
			end
			CrateController:UseEnv(env)
			CrateController:UseShow(nil)
			local data = payload("Real", { Count = 3, Rarities = { "Common", "Rare", "Legendary" }, Dupe = 1 })
			local times = CrateMath.times(3, 5)
			state.Now = data.StartAt
			local played, reason = CrateController:HandleShow(data)
			t.expect(played).toBe(true)
			t.expect(reason).toBe("Playing")
			t.expect(CrateController:Inspect().ShowModule).toBe(true)
			for _, at in { 0.05, times.Lands[3] + 0.1, times.Thumps[3] + 0.05, times.Open + 0.3, times.Collect + 0.2 } do
				CrateController:Step(data.StartAt + at)
			end
			local info = CrateController:Inspect()
			t.expect(info.Shows[1].Playing).toBe(true)
			t.expect(info.Shows[1].Lod).toBe("Full")
			t.expect(type(info.Shows[1].State)).toBe("table")
			t.expect(#parts:GetChildren() > 0).toBe(true)
			CrateController:Step(data.StartAt + times.End + CrateController.EndGrace + 0.1)
			t.expect(#CrateController:Inspect().Shows).toBe(0)
			task.wait()
			t.expect(#parts:GetDescendants()).toBe(0)
			parts:Destroy()
		end)

		t.it("builds a preview payload in front of the local walker, else on the pedestal", function()
			local root = Instance.new("Part")
			root.CFrame = CFrame.new(10, 3, 10) -- facing -Z
			state.Walkers[ME] = root
			local data = CrateController.previewPayload({ CrateId = "NeonArcade", Count = 5, Rarities = { "Legendary", "Mythic" } })
			t.expect(data.Place).toBe("Plate")
			t.expect(data.UserId).toBe(ME)
			t.expect(data.Origin).toEqual(Vector3.new(10, 0, 10))
			t.expect(#data.Items).toBe(5)
			t.expect(data.Items[1].Rarity).toBe("Legendary")
			t.expect(data.Items[2].Rarity).toBe("Mythic")
			t.expect(data.Best).toBe(6)
			local slot = data.Items[1].Slot
			local offset = CrateMath.layout(5)[slot]
			t.expect((data.Items[1].Pos - Vector3.new(10 + offset.X, 0, 10 - offset.Z)).Magnitude < 1e-3).toBe(true)
			t.expect(data.StartAt).toBe(1000 + CrateConfig.Timing.StartDelay)
			local guest = CrateController.previewPayload({ CrateId = "StreetPaint", AsGuest = true })
			t.expect(guest.UserId ~= ME).toBe(true)
			root:Destroy()
			state.Walkers[ME] = nil
			local pedestal = CrateController.previewPayload({ CrateId = "CosmicVault", Count = 2 })
			t.expect(pedestal.Place).toBe("Pedestal")
			t.expect(pedestal.Origin).toBeNil()
			t.expect(pedestal.Items[1].Pos).toBeNil()
			t.expect((CrateController.previewPayload({ CrateId = "Nope" }))).toBeNil()
			-- it plays through the same path
			t.expect((CrateController:HandleShow(pedestal))).toBe(true)
			t.expect(show.Plays[1].Opts.OriginCFrame).never.toBeNil()
		end)
	end)
end
