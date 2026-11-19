--!strict
-- Hud/Emote (2026-10-14, GameplayNew HUD build, emote session; reference/gameplay_new/PLAN.md D9 ★A: a 6-emote wheel on
-- B) — EmoteConfig's data and rules, the wheel's layout (EmoteController/EmoteWheel: the preview's hub, 6 options on a
-- 205 × 175 ellipse, key caps 1-6, the white picked ring, the ×0.7 -> 1 back-ease pop), the pick / cancel rules the
-- client and server share, the server's validation (EmoteService/EmoteCore with a fake clock and fake players), the
-- RequestEmote remote, the six poses (EmotePoser through KidPoser) and the third-person camera key.
-- Records: reference/gameplay_new_live/emote/CHANGES.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local EmotePoser = require(ReplicatedStorage.Shared.Characters.EmotePoser)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local EmoteWheel = require(Controllers.EmoteController.EmoteWheel)
local FirstPerson = require(Controllers.CameraController.FirstPerson)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local EmoteService = require(ServerScriptService.Server.Services.EmoteService)
local EmoteCore = require(ServerScriptService.Server.Services.EmoteService.EmoteCore)

local ID = CharacterState.Id
local W = EmoteConfig.Wheel
local NAMES = { "Wave", "Cheer", "Dance", "Point", "Laugh", "Salute" }

-- A fake server for EmoteCore: a clock, each fake player's live state, the attributes written, the scheduled ends.
type Fake = {
	Now: number,
	States: { [any]: EmoteCore.Snapshot },
	Scheduled: { { At: number, Callback: () -> () } },
	Ended: { string },
	Core: EmoteCore.EmoteCore,
}

local function fakeServer(): Fake
	local fake: Fake = { Now = 1000, States = {}, Scheduled = {}, Ended = {}, Core = nil :: any }
	fake.Core = EmoteCore.new({
		Now = function(): number
			return fake.Now
		end,
		Read = function(player: any): EmoteCore.Snapshot
			return fake.States[player]
		end,
		Write = function(player: any, name: string?, at: number?)
			player:SetAttribute(EmoteConfig.Attributes.Emote, name)
			player:SetAttribute(EmoteConfig.Attributes.EmoteAt, at)
		end,
		Schedule = function(seconds: number, callback: () -> ())
			table.insert(fake.Scheduled, { At = fake.Now + seconds, Callback = callback })
		end,
		Ended = function(_: any, reason: string)
			table.insert(fake.Ended, reason)
		end,
	})
	return fake
end

-- Runs every scheduled end due by `time`.
local function advance(fake: Fake, time: number)
	fake.Now = time
	local due = {}
	for i = #fake.Scheduled, 1, -1 do
		if fake.Scheduled[i].At <= time then
			table.insert(due, table.remove(fake.Scheduled, i))
		end
	end
	for _, item in due do
		item.Callback()
	end
end

local function fakePlayer(fake: Fake, state: { [string]: any }?): Folder
	local player = Instance.new("Folder")
	player.Name = "QaEmotePlayer"
	local s: { [string]: any } = state or {}
	fake.States[player] = {
		Deployed = if s.Deployed == nil then true else s.Deployed,
		Alive = if s.Alive == nil then true else s.Alive,
		State = if s.State == nil then ID.KidGround else s.State,
		Phase = if s.Phase == nil then "Playing" else s.Phase,
		Hp = if s.Hp == nil then 100 else s.Hp,
	}
	return player
end

local function attrs(player: Instance): { any }
	return { player:GetAttribute("Emote"), player:GetAttribute("EmoteAt") }
end

local function newPose(): RigSolver.Pose
	return RigSolver.newPose(KidRig.BoneCount)
end

local function assertFinite(value: number)
	if value ~= value or value == math.huge or value == -math.huge then
		error("pose channel is not finite: " .. tostring(value))
	end
end

-- The summed absolute difference of every bone channel of two poses (and every channel of `a` must be finite).
local function channelDelta(a: RigSolver.Pose, b: RigSolver.Pose): number
	local total = 0
	for _, key in { "P", "Y", "R", "TX", "TY", "TZ" } do
		local ca, cb = (a :: any)[key], (b :: any)[key]
		for index, value in ca do
			assertFinite(value)
			total += math.abs(value - cb[index])
		end
	end
	return total
end

local function buildWheel(): (EmoteWheel.Wheel, Folder)
	local holder = Instance.new("Folder")
	holder.Name = "QaEmoteWheel"
	holder.Archivable = false
	return EmoteWheel.build(holder), holder
end

return function(t: TestKit.Context)
	t.describe("EmoteConfig", function()
		t.it("has the six wheel emotes in the preview's order, each a few seconds long", function()
			t.expect(#EmoteConfig.Emotes).toBe(6)
			for index, name in NAMES do
				local emote = EmoteConfig.Emotes[index]
				t.expect(emote.Name).toBe(name)
				t.expect(emote.Duration >= 1.5 and emote.Duration <= 6).toBe(true)
				t.expect(EmoteConfig.indexOf(name)).toBe(index)
				t.expect(EmoteConfig.byIndex(index)).toBe(emote)
				t.expect(EmoteConfig.byName(name)).toBe(emote)
			end
			t.expect(EmoteConfig.byName("Victory")).toBeNil()
			t.expect(EmoteConfig.Request).toBe("RequestEmote")
			t.expect(EmoteConfig.StopIndex).toBe(0)
			t.expect(EmoteConfig.MinInterval >= 1).toBe(true)
		end)

		t.it("accepts only whole indexes 1-6", function()
			for index = 1, 6 do
				t.expect(EmoteConfig.isIndex(index)).toBe(true)
			end
			for _, bad in { 0, 7, -1, 1.5, 0 / 0, math.huge, "1", true, {} } :: { any } do
				t.expect(EmoteConfig.isIndex(bad)).toBe(false)
			end
			t.expect(EmoteConfig.isIndex(nil)).toBe(false)
		end)

		t.it("points the right stick at the option drawn in that direction (1 on top, then clockwise)", function()
			t.expect(EmoteConfig.optionAt(Vector2.new(0, 1))).toBe(1) -- up
			t.expect(EmoteConfig.optionAt(Vector2.new(0.85, 0.5))).toBe(2) -- up-right
			t.expect(EmoteConfig.optionAt(Vector2.new(0.85, -0.5))).toBe(3) -- down-right
			t.expect(EmoteConfig.optionAt(Vector2.new(0, -1))).toBe(4) -- down
			t.expect(EmoteConfig.optionAt(Vector2.new(-0.85, -0.5))).toBe(5) -- down-left
			t.expect(EmoteConfig.optionAt(Vector2.new(-0.85, 0.5))).toBe(6) -- up-left
			t.expect(EmoteConfig.optionAt(Vector2.new(0.2, 0.2))).toBeNil() -- inside the deadzone
			-- every option's own direction picks it
			for index = 1, 6 do
				local offset = EmoteConfig.optionOffset(index)
				t.expect(EmoteConfig.optionAt(Vector2.new(offset.X, -offset.Y).Unit)).toBe(index)
			end
		end)

		t.it("pops in ×0.7 -> 1 on a back ease over 0.16 s and back out", function()
			t.expect(W.PopSeconds).toBe(0.16)
			t.expect(W.PopFrom).toBe(0.7)
			local s0, a0 = EmoteConfig.pop(0, true)
			t.expect(s0).toBeCloseTo(0.7, 1e-6)
			t.expect(a0).toBe(0)
			local s1, a1 = EmoteConfig.pop(0.16, true)
			t.expect(s1).toBeCloseTo(1, 1e-6)
			t.expect(a1).toBe(1)
			local peak = 0
			for i = 1, 15 do
				peak = math.max(peak, (EmoteConfig.pop(0.16 * i / 16, true)))
			end
			t.expect(peak > 1.02).toBe(true) -- the back ease overshoots
			local c0, ca0 = EmoteConfig.pop(0, false)
			t.expect(c0).toBeCloseTo(1, 1e-6)
			t.expect(ca0).toBe(1)
			local c1, ca1 = EmoteConfig.pop(1, false)
			t.expect(c1).toBeCloseTo(0.7, 1e-6)
			t.expect(ca1).toBe(0)
			t.expect(W.CloseDelay).toBe(0.35)
		end)

		t.it("eases each pose in and out over its duration", function()
			t.expect(EmoteConfig.weight(0, 2)).toBe(0)
			t.expect(EmoteConfig.weight(1, 2)).toBe(1)
			t.expect(EmoteConfig.weight(2, 2)).toBe(0)
			t.expect(EmoteConfig.weight(-0.1, 2)).toBe(0)
			local early = EmoteConfig.weight(0.1, 2)
			t.expect(early > 0 and early < 1).toBe(true)
		end)

		t.it("reads the replicated pair: plays inside [EmoteAt, EmoteAt + Duration), tolerates a little clock skew", function()
			local wave = EmoteConfig.byName("Wave") :: EmoteConfig.Emote
			local emote, elapsed = EmoteConfig.active("Wave", 100, 101)
			t.expect(emote).toBe(wave)
			t.expect(elapsed).toBeCloseTo(1, 1e-6)
			t.expect((EmoteConfig.active("Wave", 100, 100 + wave.Duration))).toBeNil()
			local early, at = EmoteConfig.active("Wave", 100, 99.8) -- the server clock runs a bit ahead
			t.expect(early).toBe(wave)
			t.expect(at).toBe(0)
			t.expect((EmoteConfig.active("Wave", 100, 99))).toBeNil()
			t.expect((EmoteConfig.active("Victory", 100, 100.5))).toBeNil()
			t.expect((EmoteConfig.active(nil, 100, 100.5))).toBeNil()
			t.expect((EmoteConfig.active("Wave", nil, 100.5))).toBeNil()
			t.expect((EmoteConfig.active("Wave", 0 / 0, 100.5))).toBeNil()
		end)
	end)

	t.describe("pick and cancel rules (client and server)", function()
		local function ctx(over: { [string]: any }): EmoteConfig.StartContext
			local base: { [string]: any } = { Index = 3, Deployed = true, Alive = true, State = ID.KidGround, Phase = "Playing", Now = 10, LastStart = nil }
			for key, value in over do
				base[key] = value
			end
			return base :: any
		end

		t.it("starts deployed, alive, in kid form on the ground, in a live phase, 1 s after the last start", function()
			t.expect(EmoteConfig.startRefusal(ctx({}))).toBeNil()
			t.expect(EmoteConfig.startRefusal(ctx({ Phase = "Intro" }))).toBeNil()
			t.expect(EmoteConfig.startRefusal(ctx({ Phase = "FinalPhase" }))).toBeNil()
			t.expect(EmoteConfig.startRefusal(ctx({ LastStart = 9 }))).toBeNil() -- exactly 1 s later
		end)

		t.it("refuses bad indexes, the lobby, splatted players, squid form, other phases and repeats within 1 s", function()
			t.expect(EmoteConfig.startRefusal(ctx({ Index = 7 }))).toBe("BadIndex")
			t.expect(EmoteConfig.startRefusal(ctx({ Index = 0 }))).toBe("BadIndex")
			t.expect(EmoteConfig.startRefusal(ctx({ Deployed = false }))).toBe("NotDeployed")
			t.expect(EmoteConfig.startRefusal(ctx({ Alive = false }))).toBe("Dead")
			t.expect(EmoteConfig.startRefusal(ctx({ Phase = "Lobby" }))).toBe("Phase")
			t.expect(EmoteConfig.startRefusal(ctx({ Phase = "Results" }))).toBe("Phase")
			t.expect(EmoteConfig.startRefusal(ctx({ Phase = "Ended" }))).toBe("Phase")
			for _, state in { ID.SquidDry, ID.SquidSwimming, ID.SquidWallSwimming, ID.SquidAir, ID.KidAir, ID.DodgeRoll, ID.SpecialLocked, ID.SuperJumpCharge, ID.Dead } do
				t.expect(EmoteConfig.startRefusal(ctx({ State = state }))).toBe("Form")
			end
			t.expect(EmoteConfig.startRefusal(ctx({ State = ID.None }))).toBe("Form")
			t.expect(EmoteConfig.startRefusal(ctx({ LastStart = 9.5 }))).toBe("TooSoon")
		end)

		t.it("ends on leaving the round, a death, squid form (or any non-kid state) and a hit; a hop or enemy ink keep it", function()
			local function keep(over: { [string]: any }): string?
				local base: { [string]: any } = { Deployed = true, Alive = true, State = ID.KidGround, Hit = false }
				for key, value in over do
					base[key] = value
				end
				return EmoteConfig.endReason(base :: any)
			end
			t.expect(keep({})).toBeNil()
			t.expect(keep({ State = ID.KidAir })).toBeNil()
			t.expect(keep({ State = ID.KidEnemyInk })).toBeNil()
			t.expect(keep({ Deployed = false })).toBe("NotDeployed")
			t.expect(keep({ Alive = false })).toBe("Dead")
			t.expect(keep({ State = ID.SquidDry })).toBe("Form")
			t.expect(keep({ State = ID.SquidSwimming })).toBe("Form")
			t.expect(keep({ State = ID.Dead })).toBe("Form")
			t.expect(keep({ Hit = true })).toBe("Hit")
		end)

		t.it("a move input of 0.15 or more cancels; the wheel's keys sit above the game's and the Equip frame's", function()
			t.expect(EmoteConfig.MoveCancel).toBe(0.15)
			t.expect(W.Priority > InputConfig.ActionPriority).toBe(true)
			t.expect(W.Priority > 3100).toBe(true) -- EquipController's frame keys
		end)
	end)

	t.describe("the wheel (EmoteWheel)", function()
		t.it("is a runtime ScreenGui above the HUD and its combat text, under the map, overlays and menus", function()
			local wheel, holder = buildWheel()
			local gui = wheel.Gui
			t.expect(gui.Name).toBe("EmoteWheel")
			t.expect(gui.Parent).toBe(holder)
			t.expect(gui.DisplayOrder).toBe(12)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.Enabled).toBe(false) -- EmoteController shows it
			t.expect(gui.DisplayOrder > ScreenPolicy.displayOrder("GameplayHUDScreen")).toBe(true)
			t.expect(gui.DisplayOrder > ScreenPolicy.displayOrder("CombatTextScreen")).toBe(true)
			t.expect(gui.DisplayOrder < ScreenPolicy.displayOrder("SplattedScreen")).toBe(true)
			t.expect(gui.DisplayOrder < ScreenPolicy.displayOrder("StageMapScreen")).toBe(true)
			t.expect(gui.DisplayOrder < ScreenPolicy.displayOrder("SettingsScreen")).toBe(true)
			t.expect(gui.DisplayOrder < ScreenPolicy.Layers.Menu.DisplayOrder).toBe(true)
			for name in ScreenPolicy.Screens do
				t.expect(ScreenPolicy.displayOrder(name) ~= gui.DisplayOrder).toBe(true)
			end
			-- not a StarterGui.UI screen (that registry is pinned by UiScreens / Contracts / UiTemplatesLive)
			local ui = StarterGui:FindFirstChild("UI")
			t.expect(if ui ~= nil then ui:FindFirstChild("EmoteWheel") else nil).toBeNil()
			holder:Destroy()
		end)

		t.it("lays out the preview's hub and six options on a 16:9 board in scale units (AnchorPoint 0.5, 0.5)", function()
			local wheel, holder = buildWheel()
			wheel:Resize(1) -- 1920 × 1080 (a ScreenGui outside PlayerGui still measures the edit viewport)
			local ratio = wheel.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
			t.expect(ratio).never.toBeNil()
			t.expect((ratio :: UIAspectRatioConstraint).AspectRatio).toBeCloseTo(1920 / 1080, 1e-6)
			t.expect(wheel.Board.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
			t.expect(wheel.Wheel.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
			t.expect(wheel.Hub.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
			t.expect(wheel.Hub.Size.X.Scale * 1920).toBeCloseTo(184, 1e-3)
			t.expect(wheel.Hub.Size.Y.Scale * 1080).toBeCloseTo(184, 1e-3)
			t.expect(wheel.Hub.Size.X.Offset + wheel.Hub.Size.Y.Offset).toBe(0)
			t.expect(wheel.Hub.BackgroundColor3).toEqual(Color3.new(0, 0, 0))
			t.expect(wheel.Hub.BackgroundTransparency).toBe(1) -- built closed (alpha 0)
			t.expect(wheel.Title.Text).toBe("Emote")
			t.expect(wheel.Title.Font).toBe(Enum.Font.FredokaOne)
			t.expect(wheel.Title.TextColor3).toEqual(Color3.new(1, 1, 1))
			t.expect(#wheel.Options).toBe(6)
			for index, option in wheel.Options do
				local button = option.Button
				local offset = EmoteConfig.optionOffset(index)
				t.expect(button.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				t.expect((button.Position.X.Scale - 0.5) * 1920).toBeCloseTo(offset.X, 1e-3)
				t.expect((button.Position.Y.Scale - 0.5) * 1080).toBeCloseTo(offset.Y, 1e-3)
				t.expect(button.Size.X.Scale * 1920).toBeCloseTo(150, 1e-3)
				t.expect(button.Size.Y.Scale * 1080).toBeCloseTo(64, 1e-3)
				t.expect(option.Corner.CornerRadius.Offset).toBe(18) -- at 1920 × 1080
				t.expect(option.Name.TextSize).toBe(24)
				t.expect(option.Key.TextSize).toBe(16)
				t.expect(option.Name.Text).toBe(NAMES[index])
				t.expect(option.Name.Font).toBe(Enum.Font.FredokaOne)
				t.expect(option.Key.Text).toBe(tostring(index))
				t.expect(option.Key.TextColor3).toEqual(Color3.new(0, 0, 0))
				t.expect(option.CapStroke.Color).toEqual(Color3.new(0, 0, 0))
				local gradient = option.Cap:FindFirstChildOfClass("UIGradient") :: UIGradient
				t.expect(gradient).never.toBeNil()
				t.expect(gradient.Color.Keypoints[1].Value).toEqual(Color3.new(1, 1, 1))
				t.expect(gradient.Color.Keypoints[#gradient.Color.Keypoints].Value).toEqual(Color3.fromRGB(222, 218, 240))
				t.expect(button:GetAttribute("Emote")).toBe(NAMES[index])
			end
			-- the radius: 205 across, 175 down
			t.expect((wheel.Options[1].Button.Position.Y.Scale - 0.5) * 1080).toBeCloseTo(-175, 1e-3)
			t.expect((wheel.Options[4].Button.Position.Y.Scale - 0.5) * 1080).toBeCloseTo(175, 1e-3)
			t.expect(math.abs((wheel.Options[2].Button.Position.X.Scale - 0.5) * 1920)).toBeCloseTo(205 * math.cos(math.pi / 6), 1e-3)
			holder:Destroy()
		end)

		t.it("rings the picked option white (4 px), the focused one softly, the rest grey; fades with the pop", function()
			local wheel, holder = buildWheel()
			wheel:Resize(1)
			wheel:Render(1, 1, 3, 5)
			t.expect(wheel.Pop.Scale).toBe(1)
			for index, option in wheel.Options do
				if index == 3 then
					t.expect(option.Ring.Color).toEqual(Color3.new(1, 1, 1))
					t.expect(option.Ring.Thickness).toBe(4)
					t.expect(option.Ring.Transparency).toBe(0)
				elseif index == 5 then
					t.expect(option.Ring.Color).toEqual(Color3.new(1, 1, 1))
					t.expect(option.Ring.Transparency > 0 and option.Ring.Transparency < 1).toBe(true)
				else
					t.expect(option.Ring.Color).toEqual(Color3.fromRGB(110, 110, 110))
					t.expect(option.Ring.Thickness).toBe(2)
				end
				t.expect(option.Button.BackgroundTransparency).toBeCloseTo(if index == 3 then 0.1 else 0.2, 1e-6)
				t.expect(option.Name.TextTransparency).toBe(0)
			end
			wheel:Render(0.7, 0, nil, nil)
			t.expect(wheel.Pop.Scale).toBeCloseTo(0.7, 1e-4) -- UIScale stores a float32
			for _, option in wheel.Options do
				t.expect(option.Button.BackgroundTransparency).toBe(1)
				t.expect(option.Name.TextTransparency).toBe(1)
				t.expect(option.Ring.Transparency).toBe(1)
				t.expect(option.Button.Active).toBe(false)
			end
			holder:Destroy()
		end)

		t.it("scales its pixel values with the screen (16:9 board)", function()
			t.expect(EmoteWheel.factorOf(Vector2.new(1920, 1080))).toBe(1)
			t.expect(EmoteWheel.factorOf(Vector2.new(960, 540))).toBe(0.5)
			t.expect(EmoteWheel.factorOf(Vector2.new(0, 0))).toBe(1)
			local wheel, holder = buildWheel()
			wheel:Resize(0.5)
			t.expect(wheel.Options[1].Corner.CornerRadius.Offset).toBe(9)
			t.expect(wheel.Title.TextSize).toBe(15)
			wheel:Render(1, 1, 2, nil)
			t.expect(wheel.Options[2].Ring.Thickness).toBe(2) -- 4 px at half size
			t.expect(wheel.Options[1].Ring.Thickness).toBe(1)
			holder:Destroy()
		end)
	end)

	t.describe("the server (EmoteCore / EmoteService)", function()
		t.it("starts a valid emote: replicates Emote + EmoteAt and schedules its end", function()
			local fake = fakeServer()
			local player = fakePlayer(fake)
			local result = fake.Core:Handle(player, { Index = 3 })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Emote).toBe("Dance")
			t.expect(attrs(player)).toEqual({ "Dance", 1000 })
			t.expect(#fake.Scheduled).toBe(1)
			t.expect(fake.Scheduled[1].At).toBeCloseTo(1000 + 4.8, 1e-6)
			t.expect({ fake.Core:Playing(player) }).toEqual({ "Dance", 1000 })
			advance(fake, 1004.9)
			t.expect(attrs(player)).toEqual({ nil, nil })
			t.expect(fake.Ended).toEqual({ "Done" })
		end)

		t.it("refuses bad indexes and players who can't emote, writing nothing", function()
			local fake = fakeServer()
			local cases: { { any } } = {
				{ { Index = 7 }, {}, "BadIndex" },
				{ { Index = 2.5 }, {}, "BadIndex" },
				{ { Index = "1" }, {}, "BadIndex" },
				{ {}, {}, "BadIndex" },
				{ { Index = 1 }, { Deployed = false }, "NotDeployed" },
				{ { Index = 1 }, { Alive = false }, "Dead" },
				{ { Index = 1 }, { Phase = "Lobby" }, "Phase" },
				{ { Index = 1 }, { State = ID.SquidDry }, "Form" },
			}
			for _, case in cases do
				local player = fakePlayer(fake, case[2])
				local result = fake.Core:Handle(player, case[1])
				t.expect(result.Ok).toBe(false)
				t.expect(result.Reason).toBe(case[3])
				t.expect(attrs(player)).toEqual({ nil, nil })
			end
			t.expect(#fake.Scheduled).toBe(0)
		end)

		t.it("rate limits starts to one per second; a restart's old end doesn't stop the new emote", function()
			local fake = fakeServer()
			local player = fakePlayer(fake)
			t.expect(fake.Core:Handle(player, { Index = 1 }).Ok).toBe(true)
			fake.Now = 1000.5
			local soon = fake.Core:Handle(player, { Index = 2 })
			t.expect(soon.Ok).toBe(false)
			t.expect(soon.Reason).toBe("TooSoon")
			t.expect(attrs(player)).toEqual({ "Wave", 1000 })
			fake.Now = 1001
			t.expect(fake.Core:Handle(player, { Index = 2 }).Ok).toBe(true)
			t.expect(attrs(player)).toEqual({ "Cheer", 1001 })
			advance(fake, 1002.5) -- Wave's old end (1002.4)
			t.expect(attrs(player)).toEqual({ "Cheer", 1001 })
			advance(fake, 1003.3) -- Cheer's end (1003.2)
			t.expect(attrs(player)).toEqual({ nil, nil })
		end)

		t.it("Index 0 stops the emote at once (no rate limit), and is harmless when none plays", function()
			local fake = fakeServer()
			local player = fakePlayer(fake)
			t.expect(fake.Core:Handle(player, { Index = 0 })).toEqual({ Ok = true, Reason = "NotPlaying" })
			fake.Core:Handle(player, { Index = 5 })
			fake.Now = 1000.1
			t.expect(fake.Core:Handle(player, { Index = 0 })).toEqual({ Ok = true, Reason = "Stopped" })
			t.expect(attrs(player)).toEqual({ nil, nil })
			t.expect(fake.Ended).toEqual({ "Request" })
		end)

		t.it("ends the emote on a hit, squid form, a death or leaving the round; healing raises the bar", function()
			local fake = fakeServer()
			local cases: { { any } } = { -- { reason, state changes }
				{ "Hit", { Hp = 70 } },
				{ "Form", { State = ID.SquidDry } },
				{ "Dead", { Alive = false } },
				{ "NotDeployed", { Deployed = false } },
			}
			for _, case in cases do
				local player = fakePlayer(fake)
				fake.Now += 2
				t.expect(fake.Core:Handle(player, { Index = 4 }).Ok).toBe(true)
				t.expect(fake.Core:Check(player)).toBeNil() -- nothing changed yet
				local state = fake.States[player] :: any
				for key, value in case[2] do
					state[key] = value
				end
				t.expect(fake.Core:Check(player)).toBe(case[1])
				t.expect(attrs(player)).toEqual({ nil, nil })
			end
			-- a hop keeps it; a heal raises the HP a later hit is measured from
			local player = fakePlayer(fake, { Hp = 60 })
			fake.Now += 2
			fake.Core:Handle(player, { Index = 1 })
			local state = fake.States[player] :: any
			state.State = ID.KidAir
			state.Hp = 90
			t.expect(fake.Core:Check(player)).toBeNil()
			state.Hp = 80
			t.expect(fake.Core:Check(player)).toBe("Hit")
		end)

		t.it("forgets a leaving player (their pending end does nothing)", function()
			local fake = fakeServer()
			local player = fakePlayer(fake)
			fake.Core:Handle(player, { Index = 6 })
			fake.Core:Forget(player)
			advance(fake, 1100)
			t.expect(fake.Ended).toEqual({})
			t.expect(fake.Core:State().Playing).toEqual({})
		end)

		t.it("validates RequestEmote's shape: an integer Index 0-6 and nothing else", function()
			local validate = EmoteService.Validator
			for index = 0, 6 do
				t.expect((validate({ Index = index }))).toBe(true)
			end
			for _, bad in { { Index = 7 }, { Index = -1 }, { Index = 1.5 }, { Index = 0 / 0 }, { Index = "1" }, {}, { Index = 1, Extra = 1 } } :: { any } do
				t.expect((validate(bad))).toBe(false)
			end
			t.expect(EmoteService.Name).toBe("EmoteService")
			t.expect(type(EmoteService.Init)).toBe("function")
			t.expect(type(EmoteService.Stop)).toBe("function") -- the Loader's shutdown hook, not the emote stop
			t.expect(type(EmoteService.StopEmote)).toBe("function")
		end)

		t.it("declares RequestEmote as a rate-limited, reliable client request owned by EmoteService", function()
			local definition = (Remotes :: any).RequestEmote
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("EmoteService")
			t.expect(definition.Payload).toBe("EmoteRequest")
			t.expect(definition.RateLimit.Burst >= 1 and definition.RateLimit.Burst <= 12).toBe(true)
			t.expect(definition.RateLimit.PerSecond > 0 and definition.RateLimit.PerSecond <= 10).toBe(true)
			-- Damage/NoClientDamage: no result words in the name or the payload type
			for _, word in { "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" } do
				t.expect(string.find(EmoteConfig.Request, word, 1, true)).toBeNil()
				t.expect(string.find(definition.Payload, word, 1, true)).toBeNil()
			end
			-- QA/Integration/RemoteFuzz has a template for it (its source is readable in Edit-mode runs only)
			local tests = ServerStorage:FindFirstChild("Tests")
			local folder = if tests ~= nil then tests:FindFirstChild("QA") else nil
			folder = if folder ~= nil then folder:FindFirstChild("Integration") else nil
			local fuzz = if folder ~= nil then folder:FindFirstChild("RemoteFuzz.spec") else nil
			local ok, source = pcall(function(): string
				return (fuzz :: any).Source
			end)
			if ok and type(source) == "string" then
				t.expect(string.find(source, "RequestEmote = ", 1, true) ~= nil).toBe(true)
			end
		end)
	end)

	t.describe("playback (EmotePoser through KidPoser) and the camera", function()
		t.it("poses every emote on the kid rig: eased in from nothing, finite, different from idle", function()
			for _, name in NAMES do
				t.expect(EmotePoser.has(name)).toBe(true)
				local duration = (EmoteConfig.byName(name) :: EmoteConfig.Emote).Duration
				t.expect(EmotePoser.weight(name, 0)).toBe(0)
				t.expect(EmotePoser.weight(name, duration / 2)).toBe(1)
				t.expect(EmotePoser.weight(name, duration)).toBe(0)
				local idle = KidPoser.newParams()
				local base = newPose()
				KidPoser.solve(idle, base)
				local params = KidPoser.newParams()
				params.Emote = name :: any
				params.EmoteTime = duration / 2
				local posed = newPose()
				KidPoser.solve(params, posed)
				t.expect(channelDelta(posed, base) > 0.5).toBe(true)
				params.EmoteTime = 0
				local start = newPose()
				KidPoser.solve(params, start)
				t.expect(channelDelta(start, base) < 1e-6).toBe(true) -- eased in: nothing yet at t = 0
			end
			t.expect(EmotePoser.has("Victory")).toBe(false)
			t.expect(EmotePoser.has("None")).toBe(false)
			t.expect(KidRig.BoneIndex.ShoulderL).never.toBeNil()
		end)

		-- (2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay"; user pick the same day: "3rd person while
		-- emoting") matches are first person only (CameraConfig.FirstPerson.ForceInMatch), but the local emote still plays in
		-- third person: the Emote key is in ForcedThirdPersonKeys too, so the camera eases behind the player and back after
		-- it. Without the force (forced = false: the rollback) the Emote key overrides first person as before.
		t.it("plays the local emote in third person, with and without ForceInMatch (the camera's Emote key)", function()
			local key = { [EmoteConfig.CameraKey] = EmoteConfig.CameraBoom }
			t.expect(table.find(CameraConfig.FirstPerson.ThirdPersonBoomKeys, EmoteConfig.CameraKey)).never.toBeNil()
			t.expect(FirstPerson.wanted("First", "Kid", false, {}, false)).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, key, false)).toBe(false)
			t.expect(CameraConfig.FirstPerson.ForceInMatch).toBe(true)
			t.expect(table.find(CameraConfig.FirstPerson.ForcedThirdPersonKeys, EmoteConfig.CameraKey)).never.toBeNil()
			t.expect(FirstPerson.wanted("First", "Kid", false, {}, true)).toBe(true) -- first person again once it ends
			t.expect(FirstPerson.wanted("First", "Kid", false, key, true)).toBe(false)
			t.expect(FirstPerson.wanted("First", "Kid", false, key)).toBe(false) -- the config's rule (forced)
			t.expect(EmoteConfig.CameraBoom > 0).toBe(true)
		end)

		t.it("the controller is a Loader unit with an Enabled rollback switch", function()
			local module = Controllers:FindFirstChild("EmoteController")
			t.expect(module).never.toBeNil()
			t.expect((module :: Instance):IsA("ModuleScript")).toBe(true)
			local switch = (module :: Instance):GetAttribute("Enabled")
			t.expect(switch == nil or type(switch) == "boolean").toBe(true)
			local service = ServerScriptService.Server.Services:FindFirstChild("EmoteService")
			local serviceSwitch = (service :: Instance):GetAttribute("Enabled")
			t.expect(serviceSwitch == nil or type(serviceSwitch) == "boolean").toBe(true)
		end)
	end)
end
