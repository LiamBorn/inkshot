--!strict
--[[
	SettingsSystems/SettingsTabsReaders (2026-11-18, NewInkShot Settings build, systems helper; reference/
	settings_newinkshot/build/systems/CHANGES.md): the readers of REDUCED VIGNETTES (InspectVignette, ScreenFx,
	GameplayScreen), SHOW DEATH EFFECTS (FXController), SHOW NAMETAGS (OverheadTitles, LobbyTitle, LobbyWalk, EnemyBars),
	DAMAGE MARKER TYPE (CombatTextScreen) and OVERRIDE SPECIAL (CrosshairRig), each at its default (today's game) and
	changed. SettingsTabsSystems.spec has the fields, the rows, Readers, the input readers and the trash. A case that
	pins a setting unpins it (Readers.clearOverrides), so the other specs see today's game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Readers = require(Controllers.SettingsController.Readers) :: any

-- How many times `text` occurs in `source` (plain).
local function count(source: string, text: string): number
	local found, at = 0, 1
	while true do
		local first, last = string.find(source, text, at, true)
		if first == nil then
			return found
		end
		found += 1
		at = (last :: number) + 1
	end
end

local function template(name: string): ScreenGui?
	local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function cloneScreen(source: ScreenGui, host: Instance): ScreenGui
	local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
	return ScreenCloner.CloneScreen(source, host)
end

-- Two combatants: the viewer 1 (team 1) and enemy 2 (team 2), as the HUD specs build them.
local function world(): any
	local Store = require(Controllers.UIController.MatchHud.Store) :: any
	local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
	local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState) :: any
	local ATTR = Keys.CombatantAttributes
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 2 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.State, CharacterState.Id.KidGround)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	return store
end

return function(t: TestKit.Context)
	t.describe("REDUCED VIGNETTES", function()
		t.afterEach(function()
			Readers.clearOverrides()
		end)

		t.it("InspectVignette draws its amount x 0.4 (today: x 1)", function()
			local InspectVignette = require(Controllers.WeaponController.InspectVignette) :: any
			t.expect(InspectVignette.amountFor(0.16)).toBe(0.16)
			t.expect(InspectVignette.amountFor(0)).toBe(0)
			Readers.override("ReducedVignettes", true)
			t.expect(InspectVignette.amountFor(0.16)).toBeCloseTo(0.065, 1e-9)
			t.expect(InspectVignette.amountFor(1)).toBeCloseTo(0.4, 1e-9)
		end)

		t.it("ScreenFx's kill-confirm edge flash peaks at x 0.4 (today: its peak)", function()
			local ScreenFx = require(Controllers.FXController.ScreenFx) :: any
			local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig) :: any
			local flash = FXConfig.Screen.KillFlash
			local function peak(): number
				local holder = Instance.new("Folder")
				local fx = ScreenFx.new(holder, function(): Instance?
					return holder
				end)
				fx:KillFlash(Color3.new(1, 1, 1))
				fx:Step(flash.Attack + 0.001)
				local alpha = 1 - fx._edges[1].BackgroundTransparency
				fx:Destroy()
				holder:Destroy()
				return alpha
			end
			t.expect(peak()).toBeCloseTo(flash.Peak, 1e-6)
			Readers.override("ReducedVignettes", true)
			t.expect(peak()).toBeCloseTo(flash.Peak * 0.4, 1e-6)
		end)

		t.it("GameplayScreen: the low-health edges and the enemy-ink border at x 0.4 (today: x 1)", function()
			local source = template("GameplayHUDScreen")
			if source == nil or source:GetAttribute("Redesign") ~= true then
				t.fail("no Redesign GameplayHUDScreen template")
				return
			end
			local GameplayScreen = require(Controllers.UIController.MatchHud.Screens.GameplayScreen) :: any
			local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any
			local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
			local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState) :: any
			local ATTR = Keys.CombatantAttributes
			UiFx.Configure({ ReducedMotion = false })
			local ok, problem = pcall(function()
				for _, scale in { 1, 0.4 } do
					Readers.override("ReducedVignettes", if scale < 1 then true else nil)
					local host = Instance.new("Folder")
					local gui = cloneScreen(source :: ScreenGui, host)
					local store = world()
					local screen = GameplayScreen.new({ Gui = gui, Store = store })
					local function frame(now: number): any
						return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
					end
					screen:Step(frame(1))
					store:ApplyAttribute(1, ATTR.HP, 50) -- 25 %: the low-health edges
					store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidEnemyInk) -- in enemy ink: the border
					local now = 1
					for _ = 1, 40 do
						now += 1 / 60
						screen:Step(frame(now))
					end
					local edge = (screen:Inspect() :: any).RedesignAim.LowHealthEdge
					t.expect(edge.Shown).toBe(true)
					t.expect(edge.Alpha).toBeCloseTo(GameplayScreen.lowHealthAlpha(0.25, now, false) * scale, 1e-6)
					t.expect((screen:Inspect() :: any).EnemyInkBorder).toBe(true)
					local looks = (screen :: any)._enemyLooks
					t.expect(#looks > 0).toBe(true)
					for _, look in looks do
						local object = look.Object :: any
						t.expect(object[look.Property]).toBeCloseTo(1 - (1 - look.Base) * scale, 2e-3)
					end
					screen:Destroy()
					host:Destroy()
				end
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(problem, 0)
			end
		end)
	end)

	t.describe("SHOW DEATH EFFECTS (FXController)", function()
		t.it("the goo burst plays only while the setting is on; the coins drop either way", function()
			local source = Controllers.FXController.Source
			local guard = 'local okShow, shown = pcall(settings.GetValue, settings, "ShowDeathEffects")\n\tif not okShow or shown ~= false then\n'
			t.expect(count(source, guard)).toBe(1)
			t.expect(count(source, 'playRecipe("DeathBurst"')).toBe(1) -- no other way to the burst
			local at = string.find(source, guard, 1, true) :: number
			local burst = string.find(source, 'playRecipe("DeathBurst", position, {', at, true)
			local skip = string.find(source, 'recordTrace("DeathBurstOff", nil)', at, true)
			local coins = string.find(source, "spawnCoins(position, earned.Total, earned.Bonus)", at, true)
			t.expect(burst ~= nil and skip ~= nil and coins ~= nil).toBe(true)
			t.expect((burst :: number) < (skip :: number) and (skip :: number) < (coins :: number)).toBe(true)
		end)
	end)

	t.describe("SHOW NAMETAGS", function()
		t.afterEach(function()
			Readers.clearOverrides()
		end)

		t.it("OverheadTitles: no title over anyone's head while Unnamed (Nametags); TitleController wires the setting", function()
			local PlacementFakes = require(script.Parent.Parent.Titles.Support.PlacementFakes) :: any
			local OverheadTitles = require(Controllers.TitleController.OverheadTitles) :: any
			local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState) :: any
			local unnamed = false
			local records = PlacementFakes.records({
				{ Id = 1, TitleId = "FreshInk", TeamId = 1, State = CharacterState.Id.KidGround },
				{ Id = 2, TitleId = "GoldVolt", TeamId = 2, State = CharacterState.Id.KidGround },
			})
			local puppets = PlacementFakes.puppets()
			puppets:Add(1, Vector3.new(-3, 3, 0))
			puppets:Add(2, Vector3.new(3, 3, 0))
			local stub = PlacementFakes.render()
			local parent = Instance.new("Folder")
			local camera = PlacementFakes.camera(Vector3.new(0, 6, 40), Vector3.new(0, 3, 0))
			local titles = OverheadTitles.new({
				Records = records,
				PaintOwners = Instance.new("Folder"),
				Attachment = puppets.Attachment,
				Camera = function(): any
					return camera
				end,
				ViewerId = function(): number?
					return 1
				end,
				Parent = function(): Instance?
					return parent
				end,
				Render = function(): any
					return stub
				end,
				Unnamed = function(): boolean
					return unnamed
				end,
			})
			local function enemy(): any
				for _, item in titles:Inspect().Titles do
					if item.Id == 2 then
						return item
					end
				end
				return nil
			end
			titles:Refresh()
			t.expect(enemy().Reason).toBe("Shown")
			t.expect(enemy().Enabled).toBe(true)
			unnamed = true
			titles:Refresh()
			t.expect(enemy().Reason).toBe("Nametags")
			t.expect(enemy().Enabled).toBe(false)
			unnamed = false
			titles:Refresh()
			t.expect(enemy().Enabled).toBe(true)
			titles:Destroy()
			puppets:Destroy()
			records:Destroy()
			parent:Destroy()
			local source = Controllers.TitleController.Source
			t.expect(count(source, "Unnamed = unnamed,")).toBe(2)
			t.expect(count(source, 'SettingsReaders.flag("ShowNametags", true) == false')).toBe(1)
		end)

		t.it("LobbyTitle: other walkers lose their titles while Unnamed, yours stays", function()
			local PlacementFakes = require(script.Parent.Parent.Titles.Support.PlacementFakes) :: any
			local LobbyTitle = require(Controllers.TitleController.LobbyTitle) :: any
			local parts: { BasePart } = {}
			local function puppet(position: Vector3): (any, BasePart)
				local part = Instance.new("Part")
				part.Anchored = true
				part.CFrame = CFrame.new(position)
				local model = Instance.new("Model")
				part.Parent = model
				model.PrimaryPart = part
				local attachment = Instance.new("Attachment")
				attachment.Name = "HeadTop"
				attachment.Position = Vector3.new(0, 2.5, 0)
				attachment.Parent = part
				table.insert(parts, part)
				return {
					Model = model,
					GetAttachment = function(_self: any, name: string): Attachment?
						local found = part:FindFirstChild(name)
						return if found ~= nil and found:IsA("Attachment") then found else nil
					end,
				}, part
			end
			local mine, myPart = puppet(Vector3.new(0, 1, 0))
			local theirs, theirPart = puppet(Vector3.new(4, 1, 0))
			local walkers = {
				{ UserId = 100, Local = true, Puppet = mine, Root = myPart },
				{ UserId = 200, Local = false, Puppet = theirs, Root = theirPart },
			}
			local unnamed = false
			local stub = PlacementFakes.render()
			local parent = Instance.new("Folder")
			local titles = LobbyTitle.new({
				View = function(): any
					return {
						GetAvatar = function(): any
							return { Puppet = mine, Form = "Kid" }
						end,
						GetWalkers = function(): any
							return walkers
						end,
					}
				end,
				TitleOf = function(userId: number?, isLocal: boolean): any
					return if isLocal then "FreshInk" elseif userId == 200 then "NebulaDrift" else nil
				end,
				NameOf = function(userId: number?, isLocal: boolean): string?
					return if isLocal then "Me" else "User" .. tostring(userId)
				end,
				Camera = function(): any
					return PlacementFakes.camera(Vector3.new(0, 6, 20), Vector3.new(0, 4, 0))
				end,
				Parent = function(): Instance?
					return parent
				end,
				Render = function(): any
					return stub
				end,
				Unnamed = function(): boolean
					return unnamed
				end,
			})
			local function keys(): { [string]: any }
				local map = {}
				for _, item in titles:Inspect().Titles do
					map[item.Key] = item
				end
				return map
			end
			titles:Refresh()
			t.expect(keys().Local ~= nil and keys().User200 ~= nil).toBe(true)
			unnamed = true
			titles:Refresh()
			t.expect(keys().Local).never.toBeNil()
			t.expect(keys().User200).toBeNil()
			unnamed = false
			titles:Refresh()
			t.expect(keys().User200).never.toBeNil()
			titles:Destroy()
			parent:Destroy()
			for _, part in parts do
				(part.Parent :: Instance):Destroy()
			end
		end)

		t.it("LobbyWalk's name tags follow the setting live (a title still replaces a tag)", function()
			local LobbyWalk = require(Controllers.LobbyController.LobbyWalk) :: any
			t.expect(LobbyWalk.tagShown(nil)).toBe(true) -- no title: today's tag
			Readers.override("ShowNametags", false)
			t.expect(LobbyWalk.tagShown(nil)).toBe(false)
			Readers.override("ShowNametags", nil)
			t.expect(LobbyWalk.tagShown(nil)).toBe(true)
			local source = Controllers.LobbyController.LobbyWalk.Source
			t.expect(count(source, "tag.Enabled = LobbyWalk.tagShown(entry.UserId)")).toBe(3)
			t.expect(count(source, "not hasTitle(entry.UserId)")).toBe(0)
			t.expect(count(source, 'SettingsReaders.changed("ShowNametags"')).toBe(1)
		end)

		t.it("EnemyBars: the name above a bar hides while the setting is off and comes back", function()
			local camera = Workspace.CurrentCamera
			if camera == nil or camera.ViewportSize.Y <= 0 then
				return -- no viewport to project on
			end
			local source = template("GameplayHUDScreen")
			if source == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local EnemyBars = require(Controllers.UIController.MatchHud.Screens.EnemyBars) :: any
			local host = Instance.new("Folder")
			local gui = cloneScreen(source :: ScreenGui, host)
			local screenRoot = gui:FindFirstChild("Screen") :: Instance
			local scene = Instance.new("Folder")
			scene.Name = "SettingsTabsSystemsSpec"
			scene.Archivable = false
			local part = Instance.new("Part")
			part.Anchored = true
			part.Transparency = 1
			part.CanCollide = false
			part.CFrame = camera.CFrame * CFrame.new(0, 0, -20) -- right on the crosshair: aimed at
			local attachment = Instance.new("Attachment")
			attachment.Parent = part
			part.Parent = scene
			scene.Parent = Workspace
			local bars = EnemyBars.new({
				Store = world(),
				Template = screenRoot:FindFirstChild("EnemyHealthbar"),
				Parent = host,
				Attachment = function(id: number, _name: string): Attachment?
					return if id == 2 then attachment else nil
				end,
			})
			local ok, problem = pcall(function()
				local now = 1
				local function run(frames: number)
					for _ = 1, frames do
						now += 1 / 30
						bars:Step({ Now = now, Dt = 1 / 30, Camera = camera, Aiming = true })
					end
				end
				local function label(): TextLabel?
					local folder = host:FindFirstChild("EnemyHealthbars")
					for _, billboard in (if folder ~= nil then folder:GetChildren() else {}) do
						if billboard:IsA("BillboardGui") and billboard.Enabled then
							local found = billboard:FindFirstChild("PlayerName", true)
							return if found ~= nil and found:IsA("TextLabel") then found else nil
						end
					end
					return nil
				end
				run(6)
				local name = label()
				t.expect(name ~= nil).toBe(true)
				t.expect((name :: TextLabel).Text).toBe("P2")
				t.expect((name :: TextLabel).Visible).toBe(true)
				Readers.override("ShowNametags", false)
				run(1)
				t.expect((label() :: TextLabel).Visible).toBe(false)
				Readers.override("ShowNametags", nil)
				run(1)
				t.expect((label() :: TextLabel).Visible).toBe(true)
			end)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)

	t.describe("DAMAGE MARKER TYPE (CombatTextScreen)", function()
		t.afterEach(function()
			Readers.clearOverrides()
		end)

		t.it("Stacked = today's numbers, Static = one running total per enemy, Off = none", function()
			local source = template("CombatTextScreen")
			if source == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local CombatTextScreen = require(Controllers.UIController.MatchHud.Screens.CombatTextScreen) :: any
			local camera = Workspace.CurrentCamera
			local ahead = camera.CFrame.Position + camera.CFrame.LookVector * 30
			-- alone (no HUD beside it) the screen draws the Pop look, which stacks every hit today (Pop.Stack)
			local function hits(marker: string?): any
				Readers.override("DamageMarkerType", marker)
				local host = Instance.new("Folder")
				local screen = CombatTextScreen.new(cloneScreen(source :: ScreenGui, host))
				screen:OnHit(7, 12, "Body", ahead, false, false, 1)
				screen:OnHit(7, 12, "Body", ahead, false, false, 1.3) -- past Pop.MergeWindow: its own number when stacked
				local view = screen:Inspect()
				host:Destroy()
				return view
			end
			local today = hits(nil)
			t.expect(today.MarkerType).toBe("Stacked")
			t.expect(today.Look).toBe("Pop")
			t.expect(today.Hits).toBe(2)
			t.expect(today.ActiveNumbers).toBe(if today.Stacked then 2 else 1)
			local static = hits("Static")
			t.expect(static.MarkerType).toBe("Static")
			t.expect(static.Stacked).toBe(false)
			t.expect(static.Hits).toBe(2)
			t.expect(static.ActiveNumbers).toBe(1)
			local off = hits("Off")
			t.expect(off.MarkerType).toBe("Off")
			t.expect(off.Hits).toBe(0)
			t.expect(off.ActiveNumbers).toBe(0)
		end)
	end)

	t.describe("OVERRIDE SPECIAL (CrosshairRig)", function()
		-- (2026-11-19, the user: "Fix the OVERRIDE SPECIAL default crosshair issue") only the special crosshairs take the default
		t.it("the Sim draws the default class for a special crosshair while on, the other guns keep theirs (a forced class still wins); off = each gun's own", function()
			local CrosshairRig = require(Controllers.UIController.MatchHud.Screens.CrosshairRig) :: any
			local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig) :: any
			local Sim = CrosshairRig.Sim
			local s = Sim.new()
			t.expect(s.OverrideSpecial).toBe(false)
			Sim.step(s, 1, 1 / 60, { WeaponId = "InkSniper" })
			t.expect(s.Style).toBe("Sniper")
			s.OverrideSpecial = true
			Sim.step(s, 1.1, 1 / 60, { WeaponId = "InkSniper" })
			t.expect(s.Style).toBe(CrosshairConfig.Default)
			Sim.step(s, 1.2, 1 / 60, { WeaponId = "InkRPG" })
			t.expect(s.Style).toBe(CrosshairConfig.Default)
			-- the shotgun and the pistol draw the default crosshair at their own spread already: they keep their class
			Sim.step(s, 1.25, 1 / 60, { WeaponId = "InkShotgun" })
			t.expect(s.Style).toBe("Shotgun")
			Sim.step(s, 1.27, 1 / 60, { WeaponId = "InkPistol" })
			t.expect(s.Style).toBe("Pistol")
			Sim.step(s, 1.3, 1 / 60, { WeaponId = "InkShotgun", Style = "Sniper" }) -- the Settings preview forces a class
			t.expect(s.Style).toBe("Sniper")
			s.OverrideSpecial = false
			Sim.step(s, 1.4, 1 / 60, { WeaponId = "InkShotgun" })
			t.expect(s.Style).toBe("Shotgun")
			t.expect(CrosshairRig.styleFor("InkSniper")).toBe("Sniper") -- the pure class picker is unchanged
			for name, special in { Sniper = true, Explosive = true, Rifle = false, SMG = false, Shotgun = false, Pistol = false } do
				t.expect(CrosshairRig.isSpecial(name)).toBe(special)
			end
			t.expect(#CrosshairRig.SettingKeys).toBe(8) -- the look's keys stay eight
		end)

		t.it("a rig follows the setting live (BindSettings) and keeps it through a new round (Reset)", function()
			local CrosshairRig = require(Controllers.UIController.MatchHud.Screens.CrosshairRig) :: any
			local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig) :: any
			local Signal = require(ReplicatedStorage.Shared.Utilities.Signal) :: any
			local values: { [string]: any } = {}
			local settingsSource = {
				Changed = Signal.new(),
				GetValue = function(_self: any, key: string): any
					local spec = SettingsConfig.Fields[key]
					if spec == nil then
						error("unknown setting " .. key)
					end
					local value = values[key]
					return if value == nil then spec.Default else value
				end,
			}
			local host = Instance.new("ScreenGui")
			local crosshair = Instance.new("Frame")
			crosshair.Name = "Crosshair"
			crosshair.BackgroundTransparency = 1
			crosshair.Size = UDim2.fromOffset(200, 200)
			crosshair.Parent = host
			local rig = CrosshairRig.new(crosshair, { Settings = settingsSource })
			local input = { WeaponId = "InkSniper", Spread = 0, Charge = 0, Zoom = 0, Hostile = false, Squid = false, Swim = 1, Lateral = 0, YawRate = 0, Reloading = false, Ammo = 30, Reduced = false }
			local ok, problem = pcall(function()
				rig:Step(1, 1 / 60, table.clone(input))
				t.expect(rig._s.Style).toBe("Sniper")
				values.OverrideSpecial = true
				settingsSource.Changed:Fire("OverrideSpecial", true)
				rig:Step(1.1, 1 / 60, table.clone(input))
				t.expect(rig._s.Style).toBe(CrosshairConfig.Default)
				rig:Reset()
				rig:Step(1.2, 1 / 60, table.clone(input))
				t.expect(rig._s.Style).toBe(CrosshairConfig.Default)
				values.OverrideSpecial = false
				settingsSource.Changed:Fire("OverrideSpecial", false)
				rig:Step(1.3, 1 / 60, table.clone(input))
				t.expect(rig._s.Style).toBe("Sniper")
			end)
			rig:Destroy()
			host:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
