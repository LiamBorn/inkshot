--!strict
--[[
	Missions/MissionsController (Missions build, ms-systems, 2026-11-04; reference/missions/build/CONTRACT.md §5): the client
	controller on a fake environment (UseEnv: Fire / On / Clock / Deployed / Banner), no remotes:
	  * Init listens to PlayerDataSync and Notify; GetView / Changed / GetBalances follow every sync;
	  * Claim / Reset send the requests only when the view allows them, one per row until its answer;
	  * the Notify answers come back as ClaimResult / ResetResult (with their Text);
	  * MissionComplete shows the Quest Completed banner with Claim = true (nothing paid) and fires Completed;
	  * ClaimableCount (the PASS badge), Stop;
	  * QuestToast shows "Claim it in Missions" for such a banner (the real QuestCompletedScreen template, when present).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.MissionsController)
local QuestToast = require(Controllers.QuestController.QuestToast)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC
local DAY = 20761

type Fake = {
	Sent: { { Name: string, Payload: any } },
	Handlers: { [string]: (any) -> () },
	Banners: { any },
	Views: { any },
	Clock: number,
	Deployed: boolean,
	Open: boolean, -- (2026-11-05) the Missions screen shows (MissionsOpen)
	Connections: { any },
}

local function fake(): Fake
	local env: Fake = { Sent = {}, Handlers = {}, Banners = {}, Views = {}, Clock = 100, Deployed = false, Open = false, Connections = {} }
	Controller:Stop()
	Controller:UseEnv({
		Fire = function(name: string, payload: any)
			table.insert(env.Sent, { Name = name, Payload = payload })
		end,
		On = function(name: string, handler: (any) -> ()): any
			env.Handlers[name] = handler
			return {
				Disconnect = function()
					env.Handlers[name] = nil
				end,
			}
		end,
		Now = function(): number
			return DAY0 + 3600
		end,
		Clock = function(): number
			return env.Clock
		end,
		Deployed = function(): boolean
			return env.Deployed
		end,
		Banner = function(info: any)
			table.insert(env.Banners, info)
		end,
		MissionsOpen = function(): boolean
			return env.Open
		end,
	})
	table.insert(env.Connections, Controller.Changed:Connect(function(view: any)
		table.insert(env.Views, if view == nil then false else view) -- false marks a nil view (inserting nil adds nothing)
	end))
	Controller:Init()
	return env
end

local function done(env: Fake)
	for _, connection in env.Connections do
		connection:Disconnect()
	end
	Controller:Stop()
	Controller:UseEnv(nil)
end

local function sync(env: Fake, view: any, currency: number?, gems: number?)
	env.Handlers.PlayerDataSync({ Currency = currency or 1234, Gems = gems or 7, Missions = view })
end

return function(t: TestKit.Context)
	t.it("listens in Init; GetView, Changed and GetBalances follow every sync", function()
		local env = fake()
		t.expect(env.Handlers.PlayerDataSync).never.toBeNil()
		t.expect(env.Handlers.Notify).never.toBeNil()
		t.expect(Controller:GetView()).toBeNil()
		local view = MissionsView.sample(DAY0 + 3600)
		sync(env, view, 143879, 0)
		t.expect(Controller:GetView()).toBe(view)
		t.expect(env.Views[#env.Views]).toBe(view)
		local coins, gems = Controller:GetBalances()
		t.expect(coins).toBe(143879)
		t.expect(gems).toBe(0)
		sync(env, nil)
		t.expect(Controller:GetView()).toBeNil()
		t.expect(#env.Views).toBe(2)
		done(env)
	end)

	t.it("Claim sends RequestClaimMission for a done row, once until its answer (or PendingSeconds)", function()
		local env = fake()
		sync(env, MissionsView.sample(DAY0 + 3600))
		local sent, reason = Controller:Claim("Daily", 1)
		t.expect(sent).toBe(true)
		t.expect(reason).toBeNil()
		t.expect(env.Sent[1]).toEqual({ Name = "RequestClaimMission", Payload = { Kind = "Daily", Slot = 1 } })
		t.expect(select(2, Controller:Claim("Daily", 1))).toBe("Pending")
		env.Handlers.Notify({ Kind = "MissionClaimResult", Text = "", Data = { Ok = true, Kind = "Daily", Slot = 1, Coins = 250, Gems = 10, Xp = 50 } })
		t.expect((Controller:Claim("Daily", 1))).toBe(true) -- the answer cleared it (the next sync marks it claimed)
		env.Clock += Controller.PendingSeconds + 1
		t.expect((Controller:Claim("Daily", 1))).toBe(true) -- a lost answer: sendable again after PendingSeconds
		t.expect((Controller:Claim("Tier", 17))).toBe(true)
		t.expect(#env.Sent).toBe(4)
		done(env)
	end)

	t.it("Claim refuses locally: NoView, BadSlot, NotDone, AlreadyClaimed", function()
		local env = fake()
		t.expect(select(2, Controller:Claim("Daily", 1))).toBe("NoView")
		local view = MissionsView.sample(DAY0 + 3600)
		sync(env, view)
		t.expect(select(2, Controller:Claim("Weekly", 1))).toBe("BadSlot")
		t.expect(select(2, Controller:Claim("Daily", 9))).toBe("BadSlot")
		t.expect(select(2, Controller:Claim("Daily", 1.5))).toBe("BadSlot")
		t.expect(select(2, Controller:Claim("Daily", 2))).toBe("NotDone")
		t.expect(select(2, Controller:Claim("Tier", 19))).toBe("NotDone")
		t.expect(select(2, Controller:Claim("Tier", 3))).toBe("AlreadyClaimed")
		t.expect(#env.Sent).toBe(0)
		done(env)
	end)

	t.it("ClaimResult / ResetResult hand the Notify answers on, with their Text", function()
		local env = fake()
		local claims, resets = {}, {}
		local a = Controller.ClaimResult:Connect(function(result: any)
			table.insert(claims, result)
		end)
		local b = Controller.ResetResult:Connect(function(result: any)
			table.insert(resets, result)
		end)
		env.Handlers.Notify({ Kind = "MissionClaimResult", Text = "Finish it first", Data = { Ok = false, Reason = "NotDone", Kind = "Daily", Slot = 2, Coins = 0, Gems = 0, Xp = 0 } })
		env.Handlers.Notify({ Kind = "MissionsResetResult", Text = "", Data = { Ok = true, Slots = { 3, 4 } } })
		env.Handlers.Notify({ Kind = "UseItemResult", Text = "", Data = { Ok = true } })
		t.expect(#claims).toBe(1)
		t.expect(claims[1].Reason).toBe("NotDone")
		t.expect(claims[1].Text).toBe("Finish it first")
		t.expect(#resets).toBe(1)
		t.expect(resets[1].Slots).toEqual({ 3, 4 })
		t.expect(resets[1].Text).toBe("")
		a:Disconnect()
		b:Disconnect()
		done(env)
	end)

	t.it("Reset sends the view's Day after the local checks (AlreadyUsed, NothingToReset, Pending)", function()
		local env = fake()
		local view = MissionsView.sample(DAY0 + 3600) :: any
		sync(env, view)
		t.expect((Controller:Reset())).toBe(true)
		t.expect(env.Sent[1]).toEqual({ Name = "RequestMissionsReset", Payload = { Day = DAY } })
		t.expect(select(2, Controller:Reset())).toBe("Pending")
		env.Handlers.Notify({ Kind = "MissionsResetResult", Text = "", Data = { Ok = true, Slots = { 2, 3, 4, 5, 6 } } })
		local used = table.clone(view)
		used.ResetUsed = true
		sync(env, used)
		t.expect(select(2, Controller:Reset())).toBe("AlreadyUsed")
		local finished = table.clone(view)
		finished.Daily = {}
		for _, row in view.Daily do
			local copy = table.clone(row)
			copy.Done = true
			table.insert(finished.Daily, copy)
		end
		sync(env, finished)
		t.expect(select(2, Controller:Reset())).toBe("NothingToReset")
		t.expect(#env.Sent).toBe(1)
		done(env)
	end)

	t.it("MissionComplete: the Quest Completed banner with Claim = true (nothing paid) and Completed", function()
		local env = fake()
		local completed = {}
		local c = Controller.Completed:Connect(function(data: any)
			table.insert(completed, data)
		end)
		env.Deployed = true
		env.Handlers.Notify({
			Kind = "MissionComplete",
			Text = "Splat 15 enemies",
			Data = { Kind = "Daily", Slot = 1, Day = DAY, Title = "SPLAT 15 ENEMIES", Coins = 250, Gems = 10 },
		})
		t.expect(#completed).toBe(1)
		t.expect(completed[1].Slot).toBe(1)
		t.expect(env.Banners[1]).toEqual({
			Key = "Mission:20761:1",
			Text = "Splat 15 enemies",
			Amount = 250,
			Kind = "Coins",
			Lobby = false,
			Claim = true,
		})
		c:Disconnect()
		done(env)
	end)

	t.it("MissionComplete while the Missions screen shows: no banner (the CLAIM pop-up says it), Completed still fires", function()
		local env = fake()
		local completed = {}
		local c = Controller.Completed:Connect(function(data: any)
			table.insert(completed, data)
		end)
		env.Open = true
		env.Handlers.Notify({
			Kind = "MissionComplete",
			Text = "Splat 15 enemies",
			Data = { Kind = "Daily", Slot = 1, Day = DAY, Title = "SPLAT 15 ENEMIES", Coins = 250, Gems = 10 },
		})
		t.expect(#completed).toBe(1)
		t.expect(#env.Banners).toBe(0)
		t.expect(Controller:Inspect().Stats.BannersHidden).toBe(1)
		env.Open = false
		env.Handlers.Notify({
			Kind = "MissionComplete",
			Text = "Ink 1,000p of turf",
			Data = { Kind = "Daily", Slot = 2, Day = DAY, Title = "INK 1,000P OF TURF", Coins = 250, Gems = 10 },
		})
		t.expect(#completed).toBe(2)
		t.expect(#env.Banners).toBe(1)
		t.expect(env.Banners[1].Key).toBe("Mission:20761:2")
		c:Disconnect()
		done(env)
	end)

	t.it("ClaimableCount = done and unclaimed daily + special rows + claimable tiers (the PASS badge)", function()
		local env = fake()
		t.expect(Controller:ClaimableCount()).toBe(0)
		sync(env, MissionsView.sample(DAY0 + 3600))
		t.expect(Controller:ClaimableCount()).toBe(3)
		t.expect(Controller:Inspect().Claimable).toBe(3)
		done(env)
	end)

	t.it("Stop drops the connections, the view and pending requests", function()
		local env = fake()
		sync(env, MissionsView.sample(DAY0 + 3600))
		Controller:Claim("Daily", 1)
		Controller:Stop()
		t.expect(env.Handlers.PlayerDataSync).toBeNil()
		t.expect(env.Handlers.Notify).toBeNil()
		t.expect(Controller:GetView()).toBeNil()
		t.expect(Controller:Inspect().Pending).toEqual({})
		done(env)
	end)

	t.it("QuestToast writes \"Claim it in Missions\" for a Claim banner, the paid line otherwise", function()
		local template = StarterGui:FindFirstChild("UI")
		template = if template ~= nil then template:FindFirstChild("QuestCompletedScreen") else nil
		if template == nil then
			return -- an older place without the banner screen: nothing to check
		end
		local holder = Instance.new("Folder")
		holder.Name = "MissionsBannerSpec"
		holder.Archivable = false
		local gui = template:Clone() :: ScreenGui
		gui.Parent = holder
		holder.Parent = StarterGui
		local toast = QuestToast.bind(gui, { Reduced = function(): boolean
			return true
		end })
		if toast == nil then
			holder:Destroy()
			t.fail("QuestToast did not bind the QuestCompletedScreen copy")
			return
		end
		toast:Queue({ Key = "m1", Text = "Splat 15 enemies", Amount = 250, Kind = "Coins", Lobby = true, Claim = true }, 0)
		toast:Done("m1", 0)
		toast:Step(0)
		local state = toast:Inspect()
		t.expect(state.Showing).toBe("m1")
		t.expect(state.Claim).toBe(true)
		t.expect(state.Subtitle).toBe(gui:GetAttribute("ClaimFormat") or "Claim it in Missions")
		toast:Clear()
		toast:Queue({ Key = "q1", Text = "Win 3 rounds", Amount = 500, Kind = "Coins", Lobby = true }, 10)
		toast:Done("q1", 10)
		toast:Step(10)
		t.expect(toast:Inspect().Claim).toBe(false)
		t.expect(toast:Inspect().Subtitle == (gui:GetAttribute("ClaimFormat") or "Claim it in Missions")).toBe(false)
		toast:Destroy()
		holder:Destroy()
	end)
end
