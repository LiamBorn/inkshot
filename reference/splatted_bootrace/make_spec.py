# Builds fix/DeathFlow.spec.lua from orig/DeathFlow.spec.lua: the late-bound death screen (2026-10-08 boot race).
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def sub(src, old, new):
    n = src.count(old)
    if n != 1:
        sys.exit("anchor matched %d time(s):\n%s" % (n, old))
    return src.replace(old, new)


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h


src = open(os.path.join(HERE, "orig/DeathFlow.spec.lua"), encoding="utf-8", newline="").read()

src = sub(src,
    "-- is open). Fakes only: no camera, screens or Workspace.\n",
    "-- is open). Fakes only: no camera, screens or Workspace.\n"
    "-- (2026-10-08) A slow client boot bound the designer screens after the death screen's 40 s wait ran out, and the\n"
    "-- death screen stayed off for the session: MatchHud now binds such a screen when UiScreens has it (Bound / Ready),\n"
    "-- keeps the other screens' order, and a death screen bound during a splat shows that death (a fake UiScreens\n"
    "-- over detached, script-free copies of the authored screens).\n")

src = sub(src,
    "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n"
    "local StarterPlayer = game:GetService(\"StarterPlayer\")\n",
    "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n"
    "local StarterGui = game:GetService(\"StarterGui\")\n"
    "local StarterPlayer = game:GetService(\"StarterPlayer\")\n")

src = sub(src,
    "local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n"
    "local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)\n",
    "local Keys = require(ReplicatedStorage.Shared.Types.Keys)\n"
    "local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)\n"
    "local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)\n")

src = sub(src,
    "local Store = require(MatchHudFolder.Store)\n",
    "local Store = require(MatchHudFolder.Store)\n"
    "local ScreenCloner = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner)\n")

LATE = r'''
	t.describe("(2026-10-08) screens bound after their wait ran out (slow boot)", function()
		-- The screens MatchHud binds, in its order.
		local ORDER = {
			SCREENS.GameplayHUDScreen,
			SCREENS.CombatTextScreen,
			SCREENS.SplattedScreen,
			SCREENS.StageMapScreen,
			SCREENS.ResultsScreen,
			SCREENS.JudgingScreen,
			SCREENS.MapVotingScreen,
		}

		-- A detached, script-free copy of the authored screen (as UiScreens' clone).
		local function screenCopy(name: string, host: Instance): ScreenGui?
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local found = if folder ~= nil then folder:FindFirstChild(name) else nil
			return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
		end

		-- A UiScreens stand-in in the middle of a slow boot: WaitFor never yields and gives nil for a screen that is not
		-- bound yet (its deadline ran out); :Get / :IsReady / Show / Hide like UiScreens; Bound and Ready are real
		-- signals (nil = a UiScreens without that signal).
		type FakeUi = {
			Guis: { [string]: ScreenGui },
			Ready: any,
			Bound: any,
			ReadyNow: boolean,
			Waits: { string },
			Calls: { string },
			WaitFor: (self: FakeUi, name: string, timeout: number?) -> ScreenGui?,
			Get: (self: FakeUi, name: string) -> ScreenGui?,
			IsReady: (self: FakeUi) -> boolean,
			Show: (self: FakeUi, name: string, options: any) -> boolean,
			Hide: (self: FakeUi, name: string, options: any) -> boolean,
			SetDefaultSelection: (self: FakeUi, name: string, object: any) -> (),
		}

		local function fakeUi(withBound: boolean?): FakeUi
			return {
				Guis = {},
				Ready = Signal.new(),
				Bound = if withBound == false then nil else Signal.new(),
				ReadyNow = false,
				Waits = {},
				Calls = {},
				WaitFor = function(self: FakeUi, name: string, _timeout: number?): ScreenGui?
					table.insert(self.Waits, name)
					return self.Guis[name]
				end,
				Get = function(self: FakeUi, name: string): ScreenGui?
					return self.Guis[name]
				end,
				IsReady = function(self: FakeUi): boolean
					return self.ReadyNow
				end,
				Show = function(self: FakeUi, name: string, _options: any): boolean
					table.insert(self.Calls, "show:" .. name)
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = true
					end
					return gui ~= nil
				end,
				Hide = function(self: FakeUi, name: string, _options: any): boolean
					table.insert(self.Calls, "hide:" .. name)
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = false
					end
					return gui ~= nil
				end,
				SetDefaultSelection = function(_self: FakeUi, _name: string, _object: any) end,
			}
		end

		type LateRig = { Hud: any, Ui: FakeUi, Host: Folder, Root: Folder, Me: Folder, Splatted: ScreenGui }

		-- The viewer (id 1) deployed in a live round on a preview source; every screen bound but the death screen,
		-- whose copy waits in rig.Splatted.
		local function lateRig(withBound: boolean?): LateRig?
			local host = Instance.new("Folder")
			host.Name = "LateScreensSpec"
			local splatted = screenCopy(SCREENS.SplattedScreen, host)
			if splatted == nil then
				host:Destroy()
				return nil
			end
			local ui = fakeUi(withBound)
			for _, name in ORDER do
				if name ~= SCREENS.SplattedScreen then
					local gui = screenCopy(name, host)
					if gui ~= nil then
						ui.Guis[name] = gui
					end
				end
			end
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
			local function record(id: number, attributes: { [string]: any }): Folder
				local entry = Instance.new("Folder")
				entry.Name = tostring(id)
				for name, value in attributes do
					entry:SetAttribute(name, value)
				end
				entry.Parent = combatants
				return entry
			end
			local me = record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true })
			record(2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true })
			local player = folder:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local match = folder:FindFirstChild("Match") :: Folder
			match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
			match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder), UiScreens = ui })
			for _ = 1, 60 do
				if hud:Inspect().Ready then
					break
				end
				task.wait()
			end
			hud:Step(1 / 60)
			return { Hud = hud, Ui = ui, Host = host, Root = root, Me = me, Splatted = splatted }
		end

		local function frame(rig: LateRig)
			task.wait() -- attribute signals may be deferred
			rig.Hud:Step(1 / 60)
		end

		local function cleanup(rig: LateRig)
			rig.Hud:Destroy()
			rig.Root:Destroy()
			rig.Host:Destroy()
		end

		-- UiScreens binds the death screen now: its clone appears, then Bound fires (fire = false: only the clone).
		local function bindSplatted(rig: LateRig, fire: boolean?)
			rig.Ui.Guis[SCREENS.SplattedScreen] = rig.Splatted
			if fire ~= false and rig.Ui.Bound ~= nil then
				rig.Ui.Bound:Fire(SCREENS.SplattedScreen)
			end
		end

		local function binds(history: { string }): { string }
			local list: { string } = {}
			for _, entry in history do
				if string.sub(entry, 1, 5) == "bind:" or string.sub(entry, 1, 5) == "late:" then
					table.insert(list, entry)
				end
			end
			return list
		end

		local function splat(rig: LateRig)
			rig.Me:SetAttribute(ATTR.Alive, false)
			rig.Me:SetAttribute(ATTR.RespawnAt, workspace:GetServerTimeNow() + 5)
			frame(rig)
		end

		t.it("a death screen UiScreens had not bound yet binds when it appears; the other screens keep their order", function()
			local rig = lateRig()
			t.expect(rig).never.toBeNil()
			if rig == nil then
				return
			end
			local first = rig.Hud:Inspect()
			t.expect(first.Ready).toBe(true)
			t.expect(first.Splatted).toBeNil()
			t.expect(first.LateScreens).toEqual({ SCREENS.SplattedScreen })
			t.expect(rig.Ui.Waits).toEqual(ORDER)
			t.expect(binds(first.History)).toEqual({
				"bind:" .. SCREENS.GameplayHUDScreen,
				"bind:" .. SCREENS.CombatTextScreen,
				"late:" .. SCREENS.SplattedScreen,
				"bind:" .. SCREENS.StageMapScreen,
				"bind:" .. SCREENS.ResultsScreen,
				"bind:" .. SCREENS.JudgingScreen,
				"bind:" .. SCREENS.MapVotingScreen,
			})
			bindSplatted(rig)
			local bound = rig.Hud:Inspect()
			t.expect(bound.Splatted).never.toBeNil()
			t.expect(bound.LateScreens).toEqual({})
			t.expect(bound.History[#bound.History]).toBe("bind:" .. SCREENS.SplattedScreen)
			-- the next splat shows the death screen as on a normal boot
			splat(rig)
			local dead = rig.Hud:Inspect()
			t.expect(dead.Respawn.Phase).toBe("Dead")
			t.expect(dead.Splatted.Showing).toBe(true)
			frame(rig)
			t.expect(table.find(rig.Ui.Calls, "show:" .. SCREENS.SplattedScreen)).never.toBeNil()
			t.expect(rig.Splatted.Enabled).toBe(true)
			local card = rig.Splatted:FindFirstChild("SplatCard", true)
			t.expect(card).never.toBeNil()
			cleanup(rig)
		end)

		t.it("a death screen bound during a splat shows that death at once", function()
			local rig = lateRig()
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			splat(rig)
			local dead = rig.Hud:Inspect()
			t.expect(dead.Respawn.Phase).toBe("Dead")
			t.expect(dead.HudHidden).toBe(true)
			t.expect(dead.Splatted).toBeNil() -- nothing to show it on yet
			bindSplatted(rig)
			local caught = rig.Hud:Inspect()
			t.expect(caught.Splatted).never.toBeNil()
			t.expect(caught.Splatted.Showing).toBe(true)
			t.expect(table.find(caught.History, "death:late:?")).never.toBeNil()
			frame(rig)
			t.expect(table.find(rig.Ui.Calls, "show:" .. SCREENS.SplattedScreen)).never.toBeNil()
			t.expect(rig.Splatted.Enabled).toBe(true)
			-- the respawn takes it away as usual (previews have no splatter: the swap is immediate)
			rig.Me:SetAttribute(ATTR.RespawnAt, nil)
			rig.Me:SetAttribute(ATTR.Alive, true)
			frame(rig)
			local back = rig.Hud:Inspect()
			t.expect(back.Splatted.Showing).toBe(false)
			t.expect(back.Respawn.Phase).toBe("Idle")
			cleanup(rig)
		end)

		t.it("UiScreens.Ready binds it when no Bound came (a UiScreens without that signal)", function()
			local rig = lateRig(false)
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			bindSplatted(rig, false)
			t.expect(rig.Hud:Inspect().Splatted).toBeNil() -- not looked at before a signal
			rig.Ui.ReadyNow = true
			rig.Ui.Ready:Fire()
			local view = rig.Hud:Inspect()
			t.expect(view.Splatted).never.toBeNil()
			t.expect(view.LateScreens).toEqual({})
			cleanup(rig)
		end)

		t.it("a screen that a ready UiScreens does not have stays off; nothing binds after that or after Destroy", function()
			local rig = lateRig()
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			rig.Ui.ReadyNow = true
			rig.Ui.Ready:Fire() -- finished without the death screen
			local view = rig.Hud:Inspect()
			t.expect(view.LateScreens).toEqual({})
			t.expect(view.Splatted).toBeNil()
			bindSplatted(rig) -- (stopped listening)
			t.expect(rig.Hud:Inspect().Splatted).toBeNil()
			cleanup(rig)
			-- destroyed while a screen is late: a later Bound / Ready does nothing
			local other = lateRig()
			if other == nil then
				return
			end
			other.Hud:Destroy()
			bindSplatted(other)
			other.Ui.ReadyNow = true
			other.Ui.Ready:Fire()
			t.expect(other.Hud:Inspect().Splatted).toBeNil()
			other.Root:Destroy()
			other.Host:Destroy()
		end)
	end)
end
'''

# the spec's last describe ends the returned function: insert the new describe before its final `end`
assert src.endswith("\t\tend)\n\tend)\nend\n"), repr(src[-40:])
src = src[: -len("end\n")] + LATE.lstrip("\n")

with open(os.path.join(HERE, "fix/DeathFlow.spec.lua"), "w", encoding="utf-8", newline="") as f:
    f.write(src)
print("fix/DeathFlow.spec.lua %d bytes checksum %d" % (len(src.encode("utf-8")), checksum(src)))
