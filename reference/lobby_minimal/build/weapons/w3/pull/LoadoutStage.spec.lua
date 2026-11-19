--!strict
-- Lobby/LoadoutStage (InkShot Loadout build, Stage session, 2026-10-15): the big gun of the InkShot Loadout and the
-- stats card's picture (LobbyController.LoadoutStage; reference/loadout_inkshot/build/CONTRACT.md "LoadoutStage",
-- PLAN.md §6 M4 swap / M5 lock / M6 unlock / M13 idle, D16 the real 3D model). Edit mode, no playtest: the stage
-- has its own clock (stage:Step), so the timings hold while Studio isn't drawing. Hosts are plain Frames in a
-- non-Archivable folder that never enters the DataModel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local LoadoutStage = require(LobbyController.LoadoutStage)
local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)

local M = LoadoutStage.Motion
local D = LoadoutStage.Design
local GUN = { Locked = false, Soon = false, Kind = "Gun" }
local LOCKED = { Locked = true, Soon = false, Kind = "Gun" }
local ABILITY = { Locked = false, Soon = false, Kind = "Ability" }
local SOON = { Locked = false, Soon = true, Kind = "Soon" }
local SKIN = "InkAK_RicePaper"
local CENTER = Vector2.new(0.5, 0.5)

local folders: { Folder } = {}

local function newHost(): Frame
	local folder = Instance.new("Folder")
	folder.Name = "LoadoutStageSpec"
	folder.Archivable = false
	table.insert(folders, folder)
	local host = Instance.new("Frame")
	host.Name = "Render"
	host.AnchorPoint = CENTER
	host.Position = UDim2.fromScale(0.5, 0.45)
	host.Size = UDim2.fromScale(451 / 1920, 426 / 1080)
	host.Parent = folder
	return host
end

local function rootOf(host: Instance): Frame
	return host:FindFirstChild("LoadoutStage") :: Frame
end

local function liveModel(stage: any): Model?
	local preview = stage:GetPreview()
	if preview == nil then
		return nil
	end
	local world = preview.Viewport:FindFirstChildOfClass("WorldModel")
	return if world ~= nil then world:FindFirstChildOfClass("Model") else nil
end

-- the padlock's lowest and highest Drop, sampled every 1/120 s for `seconds`
local function sampleDrop(stage: any, seconds: number): (number, number)
	local low, high = math.huge, -math.huge
	for _ = 1, math.floor(seconds * 120 + 0.5) do
		stage:Step(1 / 120)
		local drop = stage:Inspect().Padlock.Drop
		low = math.min(low, drop)
		high = math.max(high, drop)
	end
	return low, high
end

return function(t: TestKit.Context)
	t.afterEach(function()
		for _, folder in folders do
			folder:Destroy()
		end
		table.clear(folders)
	end)

	t.describe("building", function()
		t.it("every GuiObject it makes is anchored 0.5, 0.5 and sized in scale (live, ghost, tint, padlock, shards)", function()
			local host = newHost()
			local stage = LoadoutStage.new(host, {})
			stage:Show("InkShotgun", nil, LOCKED, "Instant")
			stage:Step(0.1)
			t.expect(stage:Unlock()).toBe(true) -- shards, flash
			stage:Step(0.05)
			stage:Show("InkPistol", nil, GUN, "Swap") -- the ghost (with the tint copy) while the colour comes back
			stage:Step(0.03)
			local info = stage:Inspect()
			t.expect(info.Ghost).toBe(true)
			t.expect(info.Tint).toBe(true)
			t.expect(info.Shards).toBe(M.Shards)
			local bad = {}
			local count = 0
			for _, d in host:GetDescendants() do
				if d:IsA("GuiObject") then
					count += 1
					if d.AnchorPoint ~= CENTER or d.Size.X.Offset ~= 0 or d.Size.Y.Offset ~= 0 then
						table.insert(bad, d:GetFullName())
					end
				end
			end
			t.expect(count).toBeGreaterThan(15)
			t.expect(bad).toEqual({})
			stage:Destroy()
		end)

		t.it("a gun shows its live 3D model (WeaponPreview, drag to spin) wearing the skin's look", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", SKIN, GUN, "Instant")
			local info = stage:Inspect()
			t.expect(info.Visual).toBe("Model")
			t.expect(info.HasModel).toBe(true)
			t.expect(info.Look).toBe(SKIN)
			t.expect(SkinLook.current(liveModel(stage) :: Model)).toBe(SKIN)
			local preview = stage:GetPreview() :: any
			t.expect(preview).never.toBeNil()
			t.expect(preview:GetState().ItemId).toBe("InkAK")
			t.expect(preview:GetState().SkinId).toBe(SKIN)
			t.expect(preview.Frame.Parent).toBe(rootOf(host))
			t.expect(preview.Frame.Active).toBe(true) -- drags land on the preview
			t.expect((rootOf(host):FindFirstChild("Icon") :: ImageLabel).Visible).toBe(false)
			-- the grenade (Utility) is a model too; the skin goes back to the default look
			stage:Show("InkGrenade", nil, { Kind = "Utility" }, "Instant")
			t.expect(stage:Inspect().Visual).toBe("Model")
			t.expect(preview:GetState().ItemId).toBe("InkGrenade")
			stage:Destroy()
		end)

		t.it("abilities and the Soon slots draw their 2D icon; Soon is dimmed and has no padlock", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Show("TidalSlam", nil, ABILITY, "Instant")
			local info = stage:Inspect()
			t.expect(info.Visual).toBe("Icon")
			t.expect(info.Icon).toBe(LoadoutStage.Icons.TidalSlam)
			t.expect(info.HasModel).toBe(false)
			local icon = rootOf(host):FindFirstChild("Icon") :: ImageLabel
			t.expect(icon.Visible).toBe(true)
			t.expect(icon.ImageColor3.R).toBeCloseTo(1, 1e-3)
			t.expect((stage:GetPreview() :: any).Frame.Visible).toBe(false)
			t.expect(liveModel(stage)).toBeNil() -- the hidden preview drops its model
			stage:Show("Soon1", nil, SOON, "Instant")
			local soon = stage:Inspect()
			t.expect(soon.Soon).toBe(true)
			t.expect(soon.Locked).toBe(false)
			t.expect(soon.Icon).toBe(LoadoutStage.Icons.Soon1)
			t.expect(soon.Dim).toBeCloseTo(M.SoonDim, 1e-3)
			t.expect(soon.Padlock.Visible).toBe(false)
			t.expect(icon.ImageColor3.R).toBeCloseTo(1 - M.Dark * M.SoonDim, 1e-3)
			t.expect((rootOf(host):FindFirstChild("Padlock") :: Frame).Visible).toBe(false)
			stage:Show("Soon2", nil, SOON, "Instant")
			t.expect(stage:Inspect().Icon).toBe(LoadoutStage.Icons.Soon2)
			stage:Destroy()
		end)

		t.it("every ability icon is an asset id, and opts.Icons overrides one", function()
			for _, id in { "TidalSlam", "InkTempest", "Soon1", "Soon2" } do
				local image = LoadoutStage.Icons[id]
				t.expect(type(image) == "string" and string.match(image, "^rbxassetid://%d+$") ~= nil).toBe(true)
			end
			local host = newHost()
			local stage = LoadoutStage.new(host, { Icons = { InkTempest = "rbxassetid://1" } })
			stage:Show("InkTempest", nil, ABILITY, "Instant")
			t.expect(stage:Inspect().Icon).toBe("rbxassetid://1")
			stage:Destroy()
		end)

		t.it("an unknown item or nil shows nothing and doesn't error", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("NoSuchGun", nil, GUN, "Swap")
			t.expect(stage:Inspect().Visual).toBe("None")
			stage:Show("InkAK", nil, GUN, "Swap")
			t.expect(stage:Inspect().Visual).toBe("Model")
			stage:Show(nil, nil, nil, "Instant")
			local info = stage:Inspect()
			t.expect(info.Visual).toBe("None")
			t.expect(info.ItemId).toBeNil()
			t.expect((stage:GetPreview() :: any).Frame.Visible).toBe(false)
			stage:Step(0.5)
			stage:Destroy()
		end)

		t.it("opts.LockImage draws that picture; without it a drawn placeholder padlock", function()
			local host = newHost()
			local stage = LoadoutStage.new(host, { LockImage = "rbxassetid://136957181147772" })
			stage:Show("InkSniper", nil, LOCKED, "Instant")
			local padlock = rootOf(host):FindFirstChild("Padlock") :: Frame
			local art = padlock:FindFirstChild("Art") :: ImageLabel
			t.expect(art.Image).toBe("rbxassetid://136957181147772")
			t.expect(art.ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(stage:Inspect().PlaceholderLock).toBe(false)
			t.expect(padlock:FindFirstChildOfClass("UIAspectRatioConstraint")).never.toBeNil()
			stage:Destroy()

			local host2 = newHost()
			local stage2 = LoadoutStage.new(host2)
			stage2:Show("InkSniper", nil, LOCKED, "Instant")
			local padlock2 = rootOf(host2):FindFirstChild("Padlock") :: Frame
			for _, name in { "Body", "ShackleL", "ShackleR", "ShackleTop", "Keyhole" } do
				local part = padlock2:FindFirstChild(name) :: Frame
				t.expect(part).never.toBeNil()
				t.expect(part.BackgroundTransparency).toBeCloseTo(0, 1e-3)
			end
			t.expect(padlock2:FindFirstChild("Art")).toBeNil()
			t.expect(stage2:Inspect().PlaceholderLock).toBe(true)
			stage2:Destroy()
		end)
	end)

	t.describe("swap (M4)", function()
		t.it("the old gun slides 60 px left and fades; the new one comes from +70 px with an 8° tilt and a pop", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Show("InkPistol", nil, GUN, "Swap")
			local a = stage:Inspect()
			t.expect(a.Swapping).toBe(true)
			t.expect(a.Ghost).toBe(true)
			t.expect(a.Slide).toBeCloseTo(M.SlideIn, 1e-3)
			t.expect(a.Tilt).toBeCloseTo(M.Tilt, 1e-3)
			t.expect(a.Alpha).toBeCloseTo(0, 1e-3)
			t.expect(a.Pop).toBeCloseTo(M.PopFrom, 1e-3)
			local preview = stage:GetPreview() :: any
			t.expect(preview.Frame.Position.X.Scale).toBeCloseTo(0.5 + M.SlideIn / D.X, 1e-4)
			t.expect(preview.Viewport.ImageTransparency).toBeCloseTo(1, 1e-3)
			t.expect(preview:GetState().ItemId).toBe("InkPistol")
			-- the old one (a still copy of the AK's viewport) slides left and fades
			stage:Step(0.06)
			local ghost = rootOf(host):FindFirstChild("Ghost") :: Frame
			t.expect(ghost).never.toBeNil()
			local ou = math.clamp(0.06 / M.Swap / M.OldOut, 0, 1)
			t.expect(ghost.Position.X.Scale).toBeCloseTo(0.5 - M.SlideOut * LoadoutStage.outCubic(ou) / D.X, 1e-4)
			local copy = ghost:FindFirstChildOfClass("ViewportFrame") :: ViewportFrame
			t.expect(copy).never.toBeNil()
			t.expect(copy.CurrentCamera).never.toBeNil()
			t.expect(copy.ImageTransparency).toBeCloseTo(ou, 1e-3)
			-- half way through the new one's part: 1/8 of the slide and tilt left, popping past 1, the old one gone
			stage:Step(M.Swap * (M.NewFrom + M.NewSpan * 0.5) - 0.06)
			local mid = stage:Inspect()
			t.expect(mid.Slide).toBeCloseTo(M.SlideIn * 0.125, 1e-3)
			t.expect(mid.Tilt).toBeCloseTo(M.Tilt * 0.125, 1e-3)
			t.expect(mid.Pop).toBeGreaterThan(1)
			t.expect(mid.Ghost).toBe(false)
			t.expect(rootOf(host):FindFirstChild("Ghost")).toBeNil()
			-- done
			stage:Step(M.Swap)
			local done = stage:Inspect()
			t.expect(done.Swapping).toBe(false)
			t.expect(done.Slide).toBeCloseTo(0, 1e-4)
			t.expect(done.Tilt).toBeCloseTo(0, 1e-4)
			t.expect(done.Pop).toBeCloseTo(1, 1e-4)
			t.expect(done.Alpha).toBeCloseTo(1, 1e-4)
			t.expect(preview.Frame.Position.X.Scale).toBeCloseTo(0.5, 1e-4)
			t.expect(preview.Viewport.ImageTransparency).toBeCloseTo(0, 1e-4)
			stage:Destroy()
		end)

		t.it("a skin change swaps too; Instant and the same item again don't", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			t.expect(stage:Inspect().Swapping).toBe(false) -- the first picture never slides in
			stage:Show("InkAK", SKIN, GUN, "Swap")
			t.expect(stage:Inspect().Swapping).toBe(true)
			t.expect(stage:Inspect().Look).toBe(SKIN)
			stage:Step(1)
			stage:Show("InkAK", SKIN, GUN, "Swap")
			t.expect(stage:Inspect().Swapping).toBe(false)
			stage:Show("InkPistol", nil, GUN, "Instant")
			local info = stage:Inspect()
			t.expect(info.Swapping).toBe(false)
			t.expect(info.Ghost).toBe(false)
			t.expect(info.Slide).toBeCloseTo(0, 1e-4)
			stage:Destroy()
		end)

		t.it("a gun -> ability swap slides the gun's copy out and turns the icon in with the tilt", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Show("TidalSlam", nil, ABILITY, "Swap")
			stage:Step(0.08)
			local ghost = rootOf(host):FindFirstChild("Ghost") :: Frame
			t.expect(ghost:FindFirstChildOfClass("ViewportFrame")).never.toBeNil()
			local info = stage:Inspect()
			local icon = rootOf(host):FindFirstChild("Icon") :: ImageLabel
			t.expect(info.Tilt).toBeGreaterThan(0)
			t.expect(icon.Rotation).toBeCloseTo(info.Roll, 1e-4)
			t.expect(icon.Position.X.Scale).toBeCloseTo(0.5 + info.Slide / D.X, 1e-4)
			t.expect(icon.ImageTransparency).toBeCloseTo(1 - info.Alpha, 1e-4)
			stage:Destroy()
		end)
	end)

	t.describe("lock (M5)", function()
		t.it("a locked gun greys and darkens over 0.22 s and the padlock drops 90 px with a bounce", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Show("InkSniper", nil, LOCKED, "Swap")
			local first = stage:Inspect()
			t.expect(first.Locked).toBe(true)
			t.expect(first.Dim).toBeCloseTo(0, 1e-3)
			t.expect(first.Padlock.Drop).toBeCloseTo(0, 1e-3)
			stage:Step(0.05)
			local early = stage:Inspect()
			t.expect(early.Padlock.Drop).toBeLessThan(0.9)
			t.expect(early.Padlock.Alpha).toBeCloseTo(0.05 / M.DropFade, 1e-3)
			local padlock = rootOf(host):FindFirstChild("Padlock") :: Frame
			t.expect(padlock.Visible).toBe(true)
			t.expect(padlock.Position.Y.Scale).toBeLessThan(0.5) -- still above its rest
			stage:Step(M.Dim / 2 - 0.05)
			t.expect(stage:Inspect().Dim).toBeCloseTo(LoadoutStage.outCubic(0.5), 1e-3)
			local _, high = sampleDrop(stage, M.Drop - M.Dim / 2 + 0.05)
			t.expect(high).toBeGreaterThan(1.05) -- the bounce
			local rest = stage:Inspect()
			t.expect(rest.Dim).toBeCloseTo(1, 1e-4)
			t.expect(rest.Padlock.Drop).toBeCloseTo(1, 1e-4)
			t.expect(rest.Padlock.Alpha).toBeCloseTo(1, 1e-4)
			t.expect(padlock.Position.Y.Scale).toBeCloseTo(0.5, 1e-4)
			-- darker (ImageColor3) and greyer: the Tint copy of the gun, untextured, blended over it at 75 %
			local preview = stage:GetPreview() :: any
			t.expect(preview.Viewport.ImageColor3.R).toBeCloseTo(1 - M.Dark, 1e-3)
			local tint = preview.Frame:FindFirstChild("Tint") :: ViewportFrame
			t.expect(tint).never.toBeNil()
			t.expect(tint.ImageTransparency).toBeCloseTo(1 - M.Grey, 1e-3)
			t.expect(tint.CurrentCamera.CFrame).toEqual(preview.Viewport.CurrentCamera.CFrame)
			local tintModel = tint:FindFirstChildOfClass("Model") :: Model
			local ivory = tintModel:FindFirstChild("Ivory", true) :: MeshPart
			t.expect(ivory.TextureID).toBe("")
			t.expect(ivory.Color.R).toBeCloseTo(ivory.Color.G, 1e-3) -- grey
			t.expect(tintModel:GetPivot().Position:FuzzyEq((liveModel(stage) :: Model):GetPivot().Position, 1e-4)).toBe(true)
			stage:Destroy()
		end)

		t.it("Instant shows the lock at rest; the same locked item again doesn't drop it; a new one does", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkSniper", nil, LOCKED, "Instant")
			local info = stage:Inspect()
			t.expect(info.Padlock.Visible).toBe(true)
			t.expect(info.Padlock.Drop).toBeCloseTo(1, 1e-4)
			t.expect(info.Padlock.Alpha).toBeCloseTo(1, 1e-4)
			t.expect(info.Dim).toBeCloseTo(1, 1e-4)
			stage:Step(1)
			stage:Show("InkSniper", nil, LOCKED, "Swap")
			t.expect(stage:Inspect().Padlock.Drop).toBeCloseTo(1, 1e-4)
			t.expect(stage:Inspect().Swapping).toBe(false)
			stage:Show("InkRPG", nil, LOCKED, "Swap")
			t.expect(stage:Inspect().Padlock.Drop).toBeCloseTo(0, 1e-4)
			t.expect(stage:Inspect().Dim).toBeCloseTo(1, 1e-4) -- still locked: no flicker between two locked guns
			stage:Step(1)
			-- an owned item locking (state change only): no swap, the padlock drops
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Show("InkAK", nil, LOCKED, "Swap")
			t.expect(stage:Inspect().Swapping).toBe(false)
			t.expect(stage:Inspect().Padlock.Drop).toBeCloseTo(0, 1e-4)
			stage:Destroy()
		end)

		t.it("a locked ability icon is darkened and gets the padlock", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkTempest", nil, { Locked = true, Kind = "Ability" }, "Instant")
			local icon = rootOf(host):FindFirstChild("Icon") :: ImageLabel
			t.expect(icon.ImageColor3.R).toBeCloseTo(1 - M.Dark, 1e-3)
			t.expect(stage:Inspect().Padlock.Visible).toBe(true)
			stage:Destroy()
		end)
	end)

	t.describe("unlock (M6)", function()
		t.it("the padlock grows x1.5, turns and fades, 8 shards fly out, the gun flashes white and gets its colour back", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkShotgun", nil, LOCKED, "Instant")
			stage:Step(0.5)
			t.expect(stage:Unlock()).toBe(true)
			local u0 = stage:Inspect()
			t.expect(u0.Locked).toBe(false)
			t.expect(u0.Bursting).toBe(true)
			t.expect(u0.Flash).toBeCloseTo(1, 1e-4)
			t.expect(u0.Shards).toBe(M.Shards)
			stage:Step(0.15)
			local u1 = stage:Inspect()
			t.expect(u1.Padlock.Scale).toBeCloseTo(1 + M.BurstGrow * 0.5, 1e-3)
			t.expect(u1.Padlock.Alpha).toBeCloseTo(0.5, 1e-3)
			t.expect(u1.Padlock.Rotation).toBeCloseTo(u1.Sway + M.BurstSpin * 0.5, 1e-3)
			t.expect(u1.Flash).toBeCloseTo(1 - (0.15 - M.FlashDelay) / M.Flash, 1e-3)
			t.expect(u1.Dim).toBeCloseTo(1 - LoadoutStage.outCubic(0.5), 1e-3)
			t.expect(u1.Shards).toBe(M.Shards)
			local shard = rootOf(host):FindFirstChild("Shard1") :: Frame
			local u = (0.15 - M.ShardDelay) / M.ShardFly
			t.expect(shard.Visible).toBe(true)
			t.expect(shard.Position.X.Scale).toBeCloseTo(0.5 + math.cos(M.ShardAngle) * M.ShardReachX * LoadoutStage.outCubic(u) / D.X, 1e-4)
			t.expect(shard.Position.Y.Scale).toBeCloseTo(0.5 + math.sin(M.ShardAngle) * M.ShardReachY * LoadoutStage.outCubic(u) / D.Y, 1e-4)
			t.expect(shard.BackgroundTransparency).toBeCloseTo(u, 1e-3)
			local tint = (stage:GetPreview() :: any).Frame:FindFirstChild("Tint") :: ViewportFrame
			local part = (tint:FindFirstChildOfClass("Model") :: Model):FindFirstChild("Ivory", true) :: BasePart
			t.expect(part.Color.R).toBeGreaterThan(0.9) -- going white
			stage:Step(0.3)
			local u2 = stage:Inspect()
			t.expect(u2.Bursting).toBe(false)
			t.expect(u2.Padlock.Visible).toBe(false)
			t.expect(u2.Flash).toBeCloseTo(0, 1e-4)
			t.expect(u2.Dim).toBeCloseTo(0, 1e-4)
			t.expect(u2.Tint).toBe(false)
			t.expect(((stage:GetPreview() :: any).Viewport :: ViewportFrame).ImageColor3.R).toBeCloseTo(1, 1e-4)
			stage:Step(0.2)
			t.expect(stage:Inspect().Shards).toBe(0)
			t.expect(shard.Visible).toBe(false)
			t.expect(stage:Unlock()).toBe(false) -- nothing locked any more
			stage:Destroy()
		end)

		t.it("Unlock still bursts when a Refresh cleared the lock just before, not later and not for owned items", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkShotgun", nil, LOCKED, "Instant")
			stage:Show("InkShotgun", nil, GUN, "Swap")
			stage:Step(0.1)
			t.expect(stage:Unlock()).toBe(true)
			t.expect(stage:Inspect().Bursting).toBe(true)
			stage:Step(1)
			stage:Show("InkSniper", nil, LOCKED, "Instant")
			stage:Show("InkSniper", nil, GUN, "Swap")
			stage:Step(M.Late + 0.1)
			t.expect(stage:Unlock()).toBe(false)
			stage:Show("InkAK", nil, GUN, "Instant")
			t.expect(stage:Unlock()).toBe(false)
			stage:Show("Soon1", nil, SOON, "Instant")
			t.expect(stage:Unlock()).toBe(false)
			stage:Destroy()
		end)
	end)

	t.describe("idle (M13)", function()
		t.it("bobs 6 px over 3.2 s and sways 1.6° over 4.4 s, the same for any frame rate", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Step(M.BobPeriod / 4)
			local a = stage:Inspect()
			t.expect(a.Bob).toBeCloseTo(M.Bob, 1e-3)
			t.expect(rootOf(host).Position.Y.Scale).toBeCloseTo(0.5 + M.Bob / D.Y, 1e-4)
			stage:Step(M.SwayPeriod / 4 - M.BobPeriod / 4)
			local b = stage:Inspect()
			t.expect(b.Sway).toBeCloseTo(M.Sway, 1e-3)
			t.expect(b.Roll).toBeCloseTo(M.Sway, 1e-3)
			-- deterministic: 60 small steps = 1 big one
			local host2, host3 = newHost(), newHost()
			local s2, s3 = LoadoutStage.new(host2), LoadoutStage.new(host3)
			s2:Show("TidalSlam", nil, ABILITY, "Instant")
			s3:Show("TidalSlam", nil, ABILITY, "Instant")
			for _ = 1, 60 do
				s2:Step(1 / 60)
			end
			s3:Step(1)
			t.expect(s2:Inspect().Bob).toBeCloseTo(s3:Inspect().Bob, 1e-4)
			t.expect(s2:Inspect().Sway).toBeCloseTo(s3:Inspect().Sway, 1e-4)
			t.expect((rootOf(host2):FindFirstChild("Icon") :: ImageLabel).Rotation).toBeCloseTo(s3:Inspect().Roll, 1e-4)
			stage:Destroy()
			s2:Destroy()
			s3:Destroy()
		end)

		t.it("the 3D gun rolls by the sway about the camera's view axis (clockwise for +)", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Step(M.SwayPeriod / 4)
			local model = liveModel(stage) :: Model
			local rolled = model:GetPivot()
			local preview = stage:GetPreview() :: any
			preview:Step(0) -- WeaponPreview places it again from its spin alone (dt 0 doesn't move the spin)
			local plain = model:GetPivot()
			local axis, angle = (rolled * plain:Inverse()):ToAxisAngle()
			t.expect(math.deg(angle)).toBeCloseTo(M.Sway, 1e-2)
			t.expect(axis:Dot(preview.Viewport.CurrentCamera.CFrame.LookVector)).toBeCloseTo(1, 1e-3)
			stage:Destroy()
		end)
	end)

	t.describe("binder contract", function()
		t.it("stage.Preview is the WeaponPreview while a 3D gun shows (DevBridge Drag drives it); nil otherwise", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			t.expect(stage.Preview).toBeNil()
			stage:Show("InkAK", nil, GUN, "Instant")
			local preview = stage.Preview :: any
			t.expect(preview).never.toBeNil()
			t.expect(preview).toBe(stage:GetPreview())
			-- LobbyController's DevBridge "Drag": Grab / Drag / Release / GetState
			local before = preview:GetState().Look
			preview:Grab()
			t.expect(preview:GetState().Dragging).toBe(true)
			preview:Drag(60, 0, 1 / 60)
			preview:Release()
			local after = preview:GetState()
			t.expect(after.Dragging).toBe(false)
			local moved = math.abs(after.Look[1] - before[1]) + math.abs(after.Look[2] - before[2]) + math.abs(after.Look[3] - before[3])
			t.expect(moved).toBeGreaterThan(0.01)
			stage:Step(0.1) -- the release spin carries on under the stage's Step
			stage:Show("TidalSlam", nil, ABILITY, "Swap")
			t.expect(stage.Preview).toBeNil()
			t.expect(stage:GetPreview()).toBe(preview) -- kept, hidden, for the next gun
			stage:Show("InkPistol", nil, GUN, "Swap")
			t.expect(stage.Preview).toBe(preview)
			stage:Show("NoSuchGun", nil, GUN, "Instant")
			t.expect(stage.Preview).toBeNil()
			stage:Show("InkAK", nil, GUN, "Instant")
			t.expect(stage.Preview).toBe(preview)
			stage:Destroy()
			t.expect(stage.Preview).toBeNil()
		end)

		t.it("Instant moves nothing (no ghost, slide, tilt, pop, fade, drop; a burst is cut off); the host is never written", function()
			local host = newHost()
			local size, position = host.Size, host.Position
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, GUN, "Instant")
			stage:Step(0.5)
			stage:Show("InkSniper", nil, LOCKED, "Instant")
			local a = stage:Inspect()
			t.expect(a.Swapping).toBe(false)
			t.expect(a.Ghost).toBe(false)
			t.expect(a.Slide).toBeCloseTo(0, 1e-6)
			t.expect(a.Tilt).toBeCloseTo(0, 1e-6)
			t.expect(a.Pop).toBeCloseTo(1, 1e-6)
			t.expect(a.Alpha).toBeCloseTo(1, 1e-6)
			t.expect(a.Dim).toBeCloseTo(1, 1e-6)
			t.expect(a.Padlock.Drop).toBeCloseTo(1, 1e-6)
			t.expect(a.Padlock.Alpha).toBeCloseTo(1, 1e-6)
			local preview = stage.Preview :: any
			t.expect(preview.Frame.Position.X.Scale).toBeCloseTo(0.5, 1e-6)
			t.expect((preview.Frame:FindFirstChild("StagePop") :: UIScale).Scale).toBeCloseTo(1, 1e-6)
			t.expect(preview.Viewport.ImageTransparency).toBeCloseTo(0, 1e-6)
			-- an unlock burst still playing is cut off by an Instant Show
			t.expect(stage:Unlock()).toBe(true)
			stage:Step(0.05)
			stage:Show("InkRPG", nil, GUN, "Instant")
			local b = stage:Inspect()
			t.expect(b.Bursting).toBe(false)
			t.expect(b.Shards).toBe(0)
			t.expect(b.Flash).toBeCloseTo(0, 1e-6)
			t.expect(b.Padlock.Visible).toBe(false)
			t.expect(b.Dim).toBeCloseTo(0, 1e-6)
			t.expect(b.Tint).toBe(false)
			stage:Step(0.05)
			t.expect(stage:Inspect().Shards).toBe(0)
			-- the host's Size / Position: never written by Show / Step / Unlock / swaps (the binder tweens it)
			stage:Show("InkAK", nil, LOCKED, "Swap")
			stage:Step(0.2)
			stage:Unlock()
			stage:Step(1)
			t.expect(host.Size).toEqual(size)
			t.expect(host.Position).toEqual(position)
			stage:Destroy()
		end)
	end)

	t.describe("picture and cleanup", function()
		t.it("picture: a static render for guns, the icon for abilities (Soon dimmed), Set swaps, Destroy clears", function()
			local host = newHost()
			local picture = LoadoutStage.picture(host, "InkAK", nil)
			t.expect(picture:Inspect().Visual).toBe("Model")
			local render = host:FindFirstChild("LobbyIcon") :: ViewportFrame
			t.expect(render).never.toBeNil()
			t.expect(render.AnchorPoint).toEqual(CENTER)
			picture:Set("InkAK", SKIN)
			t.expect((host:FindFirstChild("LobbyIcon") :: ViewportFrame):GetAttribute("Key")).toBe("InkAK/" .. SKIN)
			picture:Set("TidalSlam", nil)
			t.expect(host:FindFirstChild("LobbyIcon")).toBeNil()
			local art = host:FindFirstChild("StagePicture") :: ImageLabel
			t.expect(art.Image).toBe(LoadoutStage.Icons.TidalSlam)
			t.expect(art.AnchorPoint).toEqual(CENTER)
			t.expect(art.Size.X.Offset).toBe(0)
			t.expect(art.ImageColor3.R).toBeCloseTo(1, 1e-3)
			picture:Set("Soon2", nil)
			t.expect(art.ImageColor3.R).toBeLessThan(0.8)
			picture:Set("InkGrenade", nil)
			t.expect(host:FindFirstChild("StagePicture")).toBeNil()
			t.expect(picture:Inspect().Visual).toBe("Model")
			picture:Set("NoSuchGun", nil)
			t.expect(picture:Inspect().Visual).toBe("None")
			picture:Set("InkPistol", nil)
			picture:Destroy()
			task.wait()
			t.expect(#host:GetChildren()).toBe(0)
		end)

		t.it("Destroy removes everything it made; later calls do nothing", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:Show("InkAK", nil, LOCKED, "Instant")
			stage:Show("InkPistol", nil, GUN, "Swap")
			stage:Step(0.05)
			stage:Destroy()
			task.wait() -- Destroying handlers run deferred
			t.expect(#host:GetChildren()).toBe(0)
			stage:Step(0.1)
			stage:Show("InkAK", nil, GUN, "Swap")
			t.expect(stage:Unlock()).toBe(false)
			stage:Destroy()
		end)

		t.it("SetFrame moves / sizes the host; the module never uses TweenService", function()
			local host = newHost()
			local stage = LoadoutStage.new(host)
			stage:SetFrame({ Size = UDim2.fromScale(368 / 1920, 347 / 1080), Position = UDim2.fromScale(0.5, 0.5) })
			t.expect(host.Size).toEqual(UDim2.fromScale(368 / 1920, 347 / 1080))
			t.expect(host.Position).toEqual(UDim2.fromScale(0.5, 0.5))
			stage:Destroy()
			local source = (LobbyController.LoadoutStage :: ModuleScript).Source
			t.expect(string.find(source, 'GetService("TweenService")', 1, true)).toBeNil()
		end)
	end)
end
