--!strict
-- Tests for CharacterVisualController/Puppet, AvatarKid and PuppetPool (Chat 18 / 18B): real puppet
-- Instances in Edit mode whose kid form is an avatar template (the code-built Mannequin), driven
-- with a fake gameplay root (no playtest needed).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local SquidRig = require(ReplicatedStorage.Shared.Characters.SquidRig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controller = StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local AvatarKid = require(Controller.AvatarKid)
local Puppet = require(Controller.Puppet)
local PuppetPool = require(Controller.PuppetPool)
local TeamOutline = require(Controller.TeamOutline)

type Puppet = Puppet.Puppet

local ID = CharacterState.Id
local DT = 1 / 60
local FEET = Vector3.new(0, 100, 0)

type Rig = { Character: Model, Root: Part }

-- A root shaped like the real gameplay collider (ARCHITECTURE §9): a Ball hovering above the feet.
local function ballRoot(feet: Vector3): Rig
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Size = CharacterRig.GetColliderSize()
	root.CFrame = CFrame.new(feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0))
	root.Anchored = true
	root.Parent = character
	return { Character = character, Root = root }
end

-- Camera 10 studs from the feet (near LOD: pose and placement every frame).
local function context(): Puppet.FrameContext
	return { CameraPosition = FEET + Vector3.new(0, 3, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
end

local function step(puppet: Puppet, ctx: Puppet.FrameContext, frames: number)
	for _ = 1, frames do
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		puppet:Step(DT, ctx)
	end
end

local function placedCFrame(ctx: Puppet.FrameContext, part: BasePart): CFrame?
	for index = 1, ctx.Count do
		if ctx.Parts[index] == part then
			return ctx.CFrames[index]
		end
	end
	return nil
end

-- Lowest point (world Y) of the avatar's feet as placed this frame.
local function soleY(puppet: Puppet, ctx: Puppet.FrameContext): number
	local avatar = puppet.Avatar :: AvatarKid.AvatarKid
	local lowest = math.huge
	for _, name in { "LeftFoot", "RightFoot" } do
		local part = avatar:GetPart(avatar.Skeleton.PartIndex[name])
		local cf = placedCFrame(ctx, part)
		if cf then
			local low = AvatarRig.boxExtents(cf, part.Size)
			lowest = math.min(lowest, low)
		end
	end
	return lowest
end

return function(t: TestKit.Context)
	t.describe("Puppet (avatar kid form)", function()
		local puppet: Puppet
		local rig: Rig
		local template: Model
		t.beforeEach(function()
			template = Mannequin.build()
			puppet = Puppet.new()
			rig = ballRoot(FEET)
			puppet:Assign(42, ID.KidGround)
			puppet:SetTemplate(template)
			puppet:SetCharacter(rig.Character, rig.Root)
			puppet.StateId = ID.KidGround
		end)
		t.afterEach(function()
			puppet:Destroy()
			rig.Character:Destroy()
			template:Destroy()
		end)

		t.it("builds the squid, the gear and the mound; everything hidden and non-interactive", function()
			t.expect(#puppet.Squid.Parts).toBe(#SquidRig.Spec.Parts)
			t.expect(puppet.Tank.PartIndex.TankInk).never.toBeNil()
			t.expect(puppet.Weapon.PartIndex.WeaponBody).never.toBeNil()
			for _, part in puppet.Model:GetDescendants() do
				if part:IsA("BasePart") then
					t.expect(part.CanCollide).toBe(false)
					t.expect(part.CanQuery).toBe(false)
					t.expect(part.CanTouch).toBe(false)
					if part.Name ~= "HumanoidRootPart" then
						t.expect(part.LocalTransparencyModifier).toBe(1)
					end
				end
			end
		end)

		t.it("wears a clone of the template: anchored body parts, disabled joints, no display", function()
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar).never.toBeNil()
			t.expect(avatar.Template).toBe(template)
			t.expect(avatar.Model.Parent).toBe(puppet.Model)
			t.expect(avatar.Model.Name).toBe(RigContract.ModelNames.Kid)
			t.expect(#avatar.Skeleton.Parts).toBe(16)
			for _, part in avatar.Skeleton.Parts do
				t.expect(part.Anchored).toBe(true)
			end
			for _, descendant in avatar.Model:GetDescendants() do
				if descendant:IsA("Motor6D") then
					t.expect(descendant.Enabled).toBe(false)
				end
			end
			local humanoid = avatar.Model:FindFirstChildOfClass("Humanoid") :: Humanoid
			t.expect(humanoid.DisplayDistanceType).toBe(Enum.HumanoidDisplayDistanceType.None)
			t.expect(humanoid.EvaluateStateMachine).toBe(false)
			-- the template itself is untouched
			t.expect((template:FindFirstChild("LeftFoot") :: BasePart).LocalTransparencyModifier).toBe(0)
		end)

		t.it("stands the avatar's soles on the feet of the Ball gameplay root", function()
			local ctx = context()
			step(puppet, ctx, 3)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar.Visible).toBe(true)
			t.expect(soleY(puppet, ctx)).toBeCloseTo(FEET.Y, 0.12)
			local head = avatar:GetPart(avatar.Head)
			local headCFrame = placedCFrame(ctx, head) :: CFrame
			t.expect(headCFrame.Y).toBeGreaterThan(FEET.Y + 4)
			-- every body part, the tank and the weapon are placed every frame near the camera
			t.expect(ctx.Count).toBe(16 + #puppet.Tank.Parts + #puppet.Weapon.Parts)
		end)

		t.it("stands on the bottom face of a box root (preview/legacy roots)", function()
			local character = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Size = Vector3.new(3, 5.8, 3)
			root.CFrame = CFrame.new(FEET + Vector3.new(20, 2.9, 0))
			root.Anchored = true
			root.Parent = character
			puppet:SetCharacter(character, root)
			local ctx = context()
			ctx.CameraPosition = root.Position
			step(puppet, ctx, 2)
			t.expect(soleY(puppet, ctx)).toBeCloseTo(FEET.Y, 0.12)
			character:Destroy()
		end)

		t.it("culls far away and moves distant puppets at the reduced LOD rate", function()
			local ctx = context()
			ctx.CameraPosition = FEET + Vector3.new(0, 0, 150) -- between Mid and Far
			local placedFrames = 0
			for _ = 1, 12 do
				ctx.Count = 0
				table.clear(ctx.Parts)
				table.clear(ctx.CFrames)
				puppet:Step(DT, ctx)
				if ctx.Count > 0 then
					placedFrames += 1
				end
			end
			t.expect(placedFrames).toBeGreaterThanOrEqual(5)
			t.expect(placedFrames).toBeLessThanOrEqual(7) -- about every 2nd frame
			-- detail gear parts are hidden at that distance
			local valve = puppet.Tank.Parts[puppet.Tank.PartIndex.TankValve]
			t.expect(valve.LocalTransparencyModifier).toBe(1)
			ctx.CameraPosition = FEET + Vector3.new(0, 0, 5000)
			step(puppet, ctx, 1)
			t.expect(ctx.Count).toBe(0)
			t.expect(puppet.Culled).toBe(true)
			t.expect((puppet.Avatar :: AvatarKid.AvatarKid).Visible).toBe(false)
		end)

		t.it("shows nothing while dead", function()
			local ctx = context()
			step(puppet, ctx, 2)
			puppet.StateId = ID.Dead
			-- (death goo, 2026-10-09) the body swells a moment before it pops
			step(puppet, ctx, math.ceil((CharacterVisualConfig :: any).Death.SwellTime / DT) + 2)
			t.expect(ctx.Count).toBe(0)
			for _, descendant in (puppet.Avatar :: AvatarKid.AvatarKid).Model:GetDescendants() do
				if descendant:IsA("BasePart") or descendant:IsA("Decal") then
					t.expect((descendant :: any).LocalTransparencyModifier).toBe(1)
				end
			end
		end)

		t.it("sinks a grounded avatar during the kid -> squid dip instead of scaling it", function()
			local ctx = context()
			step(puppet, ctx, 3)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			local head = avatar:GetPart(avatar.Head)
			local restHead = (placedCFrame(ctx, head) :: CFrame).Y
			local size = head.Size
			puppet.StateId = ID.SquidDry
			step(puppet, ctx, 5) -- 0.083 s: flattened and half gone
			local dipped = placedCFrame(ctx, head)
			if dipped then
				t.expect(dipped.Y).toBeLessThan(restHead - 1)
			else
				t.expect(avatar.Visible).toBe(false)
			end
			t.expect(head.Size).toBe(size) -- never resized
			step(puppet, ctx, 30)
			t.expect(avatar.Visible).toBe(false)
			t.expect(puppet.Animator.SquidVisible).toBe(true)
		end)

		t.it("remote swimmers show only the mound; the local swimmer gets the ghost", function()
			local ctx = context()
			puppet.Animator:Reset(ID.SquidSwimming)
			puppet.StateId = ID.SquidSwimming
			step(puppet, ctx, 2)
			-- the mound, plus the hidden avatar's Head and UpperTorso (they carry HeadTop / Chest)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar.Visible).toBe(false)
			t.expect(ctx.Count).toBe(3)
			t.expect(placedCFrame(ctx, puppet.Mound)).never.toBeNil()
			local head = placedCFrame(ctx, avatar:GetPart(avatar.Head)) :: CFrame
			t.expect(head.Y).toBeGreaterThan(FEET.Y + 4) -- name tags stay at kid height above the squid
			puppet.IsLocal = true
			step(puppet, ctx, 2)
			t.expect(ctx.Count).toBe(#SquidRig.Spec.Parts + 3)
			local ghost = puppet.Model:FindFirstChild("SwimGhost") :: Highlight
			t.expect(ghost).never.toBeNil()
			t.expect(ghost.Enabled).toBe(true)
			t.expect(ghost.DepthMode).toBe(Enum.HighlightDepthMode.AlwaysOnTop)
			-- highlights skip parts with a LocalTransparencyModifier, so ghost parts stay opaque
			t.expect(puppet.Squid.Parts[1].LocalTransparencyModifier).toBe(0)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight?
			t.expect(accent == nil or accent.Enabled == false).toBe(true)
		end)

		t.it("shrinks the ink column with the tank level", function()
			local ctx = context()
			puppet.Animator:SetInkFill(0.25)
			step(puppet, ctx, 90)
			local mesh = puppet.Tank.Meshes[puppet.Tank.PartIndex.TankInk]
			t.expect(mesh.Scale.X).toBeCloseTo(0.25, 0.02)
		end)

		t.it("wears the tank on the back and outlines the avatar in the ink colour", function()
			local ctx = context()
			local magenta = Color3.fromRGB(226, 34, 196)
			puppet:SetInkColor(magenta)
			step(puppet, ctx, 2)
			t.expect(puppet.Tank.Parts[puppet.Tank.PartIndex.TankInk].Color).toBe(magenta)
			t.expect(puppet.Squid.Parts[puppet.Squid.PartIndex.Mantle].Color).toBe(magenta)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent).never.toBeNil()
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.Adornee).toBe(avatar.Model)
			t.expect(accent.OutlineColor).toBe(magenta)
			t.expect(accent.FillTransparency).toBe(1)
			-- the tank sits behind (+Z of) the upper torso
			local torso = avatar.World[avatar.UpperTorso]
			local glass = puppet.Tank.Parts[puppet.Tank.PartIndex.TankGlass]
			local tankCFrame = placedCFrame(ctx, glass) :: CFrame
			t.expect(torso:PointToObjectSpace(tankCFrame.Position).Z).toBeGreaterThan(0.5)
		end)

		t.it("glows while the special is ready and flashes white while spawn protected", function()
			local ctx = context()
			puppet:SetSpecialReady(true)
			step(puppet, ctx, 2)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent.FillTransparency).toBeLessThan(0.9)
			t.expect(puppet.Tank.Parts[puppet.Tank.PartIndex.TankInk].Material).toBe(Enum.Material.Neon)
			puppet.Animator:SetSpawnProtected(true)
			step(puppet, ctx, 1)
			t.expect(accent.FillColor).toBe(CharacterVisualConfig.Colors.FlashColor)
			t.expect(accent.FillTransparency).toBeCloseTo(CharacterVisualConfig.Spawn.FlashFillTransparency, 1e-6)
		end)

		t.it("team outlines (wave H): enemies red and occluded; teammates green through walls only while hidden; self none", function()
			local ctx = context()
			local OUTLINE = CharacterVisualConfig.TeamOutline
			local magenta = Color3.fromRGB(226, 34, 196)
			puppet:SetInkColor(magenta)
			puppet:SetRelation("Enemy")
			step(puppet, ctx, 2)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.OutlineColor).toBe(OUTLINE.EnemyColor)
			t.expect(accent.DepthMode).toBe(Enum.HighlightDepthMode.Occluded)
			t.expect(accent.OutlineTransparency).toBe(OUTLINE.OutlineTransparency)
			t.expect(accent.FillTransparency).toBe(1)
			-- a teammate in clear view: no outline at all
			puppet:SetRelation("Ally")
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(false)
			t.expect(puppet.AccentWanted).toBe(false)
			-- hidden behind something (TeamOutline/Tracker): green outline through the map, never filled
			puppet:SetAllyHidden(true)
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.OutlineColor).toBe(OUTLINE.AllyColor)
			t.expect(accent.DepthMode).toBe(Enum.HighlightDepthMode.AlwaysOnTop)
			t.expect(accent.FillTransparency).toBe(1)
			step(puppet, ctx, 60)
			t.expect(accent.FillTransparency).toBe(1)
			puppet:SetAllyHidden(false)
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(false)
			-- a new relation forgets "hidden": a teammate is outlined only once it is seen hidden again
			puppet:SetAllyHidden(true)
			puppet:SetRelation("Enemy")
			puppet:SetRelation("Ally")
			t.expect(puppet.AllyHidden).toBe(false)
			-- the local player: no outline
			puppet:SetRelation("Self")
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(false)
			-- outside a match: back to the ink outline
			puppet:SetRelation("None")
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.OutlineColor).toBe(magenta)
			t.expect(accent.DepthMode).toBe(Enum.HighlightDepthMode.Occluded)
		end)

		t.it("fills an enemy solid red for a moment when it is hit, then fades out (0.15-0.25 s)", function()
			local ctx = context()
			local OUTLINE = CharacterVisualConfig.TeamOutline
			local total = OUTLINE.HitHold + OUTLINE.HitFade
			t.expect(total >= 0.15 and total <= 0.25).toBe(true)
			puppet:SetRelation("Enemy")
			step(puppet, ctx, 2)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			puppet:FlashHit()
			step(puppet, ctx, 1)
			t.expect(accent.FillColor).toBe(OUTLINE.HitColor)
			t.expect(accent.FillTransparency).toBeCloseTo(OUTLINE.HitFillTransparency, 1e-6)
			step(puppet, ctx, math.floor(OUTLINE.HitHold / DT) + 2) -- into the fade
			t.expect(accent.FillTransparency).toBeGreaterThan(OUTLINE.HitFillTransparency)
			t.expect(accent.FillTransparency).toBeLessThan(1)
			step(puppet, ctx, math.ceil(OUTLINE.HitFade / DT) + 1)
			t.expect(accent.FillTransparency).toBe(1)
			-- teammates never take the hit fill (not even drawn through a wall)
			puppet:SetRelation("Ally")
			puppet:SetAllyHidden(true)
			puppet:FlashHit()
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.FillTransparency).toBe(1)
		end)

		t.it("outlines a submerged teammate's swim mound only while hidden; a submerged enemy stays hidden", function()
			local ctx = context()
			puppet.Animator:Reset(ID.SquidSwimming)
			puppet.StateId = ID.SquidSwimming
			puppet:SetRelation("Ally")
			step(puppet, ctx, 2)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight?
			t.expect(accent == nil or accent.Enabled == false).toBe(true) -- in view: nothing
			puppet:SetAllyHidden(true)
			step(puppet, ctx, 1)
			local shown = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(shown.Enabled).toBe(true)
			t.expect(shown.Adornee).toBe(puppet.Mound)
			t.expect(shown.DepthMode).toBe(Enum.HighlightDepthMode.AlwaysOnTop)
			puppet:SetRelation("Enemy")
			step(puppet, ctx, 1)
			t.expect(shown.Enabled).toBe(false)
		end)

		t.it("teammates seen through walls show no fills; the local player keeps its glow without an outline", function()
			local ctx = context()
			puppet:SetSpecialReady(true)
			puppet:SetRelation("Ally")
			puppet:SetAllyHidden(true)
			step(puppet, ctx, 2)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.FillTransparency).toBe(1) -- no glow through the map
			puppet.Animator:SetSpawnProtected(true)
			step(puppet, ctx, 2)
			t.expect(accent.FillTransparency).toBe(1) -- no spawn flash through the map either
			puppet:SetRelation("Self")
			step(puppet, ctx, 2)
			t.expect(accent.Enabled).toBe(true)
			t.expect(accent.OutlineTransparency).toBe(1)
			t.expect(accent.DepthMode).toBe(Enum.HighlightDepthMode.Occluded)
			t.expect(accent.FillTransparency).toBeLessThan(1)
		end)

		t.it("the Highlight budget switches the Accent off and still reports that it is wanted", function()
			local ctx = context()
			puppet:SetRelation("Enemy")
			step(puppet, ctx, 1)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent.Enabled).toBe(true)
			puppet:SetHighlightAllowed(false)
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(false)
			t.expect(puppet.AccentWanted).toBe(true)
			puppet:SetHighlightAllowed(true)
			step(puppet, ctx, 1)
			t.expect(accent.Enabled).toBe(true)
			-- released to the pool: allowed again, nothing hidden
			puppet:SetHighlightAllowed(false)
			puppet:SetRelation("Ally")
			puppet:SetAllyHidden(true)
			puppet:Release()
			t.expect(puppet.HighlightAllowed).toBe(true)
			t.expect(puppet.AllyHidden).toBe(false)
			t.expect(puppet.Relation).toBe("None")
		end)

		t.it("uses the colour-blind palette when the setting is on", function()
			local ctx = context()
			local cb = TeamConfig.ColorblindPalette.Colors
			puppet:SetOutlinePalette(TeamOutline.palette(true))
			puppet:SetRelation("Enemy")
			step(puppet, ctx, 1)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight
			t.expect(accent.OutlineColor).toBe(cb[2])
			puppet:FlashHit()
			step(puppet, ctx, 1)
			t.expect(accent.FillColor).toBe(cb[2])
			puppet:SetRelation("Ally")
			puppet:SetAllyHidden(true)
			step(puppet, ctx, 1)
			t.expect(accent.OutlineColor).toBe(cb[1])
			-- and back
			puppet:SetOutlinePalette(TeamOutline.palette(false))
			step(puppet, ctx, 1)
			t.expect(accent.OutlineColor).toBe(CharacterVisualConfig.TeamOutline.AllyColor)
		end)

		t.it("keeps the weapon grip in the right hand when the placeholder weapon is hidden", function()
			local ctx = context()
			puppet:SetWeaponHidden(true)
			step(puppet, ctx, 2)
			local body = puppet.Weapon.Parts[puppet.Weapon.PartIndex.WeaponBody]
			t.expect(body.LocalTransparencyModifier).toBe(1)
			local placed = placedCFrame(ctx, body)
			t.expect(placed).never.toBeNil()
			local grip = puppet:GetAttachment(RigContract.Attachments.WeaponGrip) :: Attachment
			t.expect(grip.Parent).toBe(body)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			local hand = avatar.World[avatar.RightHand]
			local gripWorld = (placed :: CFrame) * grip.CFrame
			t.expect((gripWorld.Position - hand.Position).Magnitude).toBeLessThan(0.6)
		end)

		t.it("swaps avatars without recreating the HeadTop and Chest attachments", function()
			local headTop = puppet:GetAttachment(RigContract.Attachments.HeadTop) :: Attachment
			local chest = puppet:GetAttachment(RigContract.Attachments.Chest) :: Attachment
			local first = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(headTop.Parent).toBe(first:GetPart(first.Head))
			local other = Mannequin.build({ Shirt = Color3.fromRGB(200, 40, 40) })
			puppet:SetTemplate(other)
			local second = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(second.Template).toBe(other)
			t.expect(puppet:GetAttachment(RigContract.Attachments.HeadTop)).toBe(headTop)
			t.expect(puppet:GetAttachment(RigContract.Attachments.Chest)).toBe(chest)
			t.expect(headTop.Parent).toBe(second:GetPart(second.Head))
			t.expect(chest.Parent).toBe(second:GetPart(second.UpperTorso))
			t.expect(first.Model.Parent).toBeNil()
			puppet:SetTemplate(nil)
			t.expect(puppet.Avatar).toBeNil()
			t.expect(headTop.Parent).toBe(puppet.Tank.Parts[puppet.Tank.PartIndex.TankGlass])
			other:Destroy()
		end)

		t.it("refuses a model that is not an R15 avatar", function()
			local broken = Instance.new("Model")
			local part = Instance.new("Part")
			part.Name = "HumanoidRootPart"
			part.Parent = broken
			t.expect(puppet:SetTemplate(broken)).toBe(false)
			t.expect(puppet.Avatar).toBeNil()
			broken:Destroy()
		end)
	end)

	t.describe("Puppet parking (Chat 48)", function()
		t.it("Release(park) leaves the puppet hidden in the park folder, its avatar back in the cache", function()
			local template = Mannequin.build()
			local holder = Instance.new("Folder")
			local cache = AvatarKid.newCache(12, { Holder = holder :: Instance })
			local park = Instance.new("Folder")
			local stage = Instance.new("Folder")
			local puppet = Puppet.new(cache)
			puppet:Assign(5, ID.KidGround)
			puppet.Model.Name = "Puppet_5"
			puppet.Model.Parent = stage
			t.expect(puppet:SetTemplate(template)).toBe(true)
			local rig = ballRoot(FEET)
			puppet:SetCharacter(rig.Character, rig.Root)
			local ctx = context()
			step(puppet, ctx, 5)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar.Visible).toBe(true)
			puppet:Release(park)
			t.expect(puppet.Model.Parent).toBe(park)
			t.expect(puppet.Model.Name).toBe(RigContract.ModelNames.Puppet)
			t.expect(puppet.Avatar).toBeNil()
			t.expect(avatar.Model.Parent).toBe(holder) -- parked by the cache (a move, not an exit)
			t.expect(avatar.Visible).toBe(false)
			-- nothing of the parked puppet shows
			local shown: { string } = {}
			for _, part in puppet.Model:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 and part.LocalTransparencyModifier < 1 then
					table.insert(shown, part.Name)
				end
			end
			t.expect(shown).toEqual({})
			-- the next bind re-uses both
			puppet:Assign(6, ID.KidGround)
			puppet.Model.Parent = stage
			t.expect(puppet:SetTemplate(template)).toBe(true)
			t.expect(puppet.Avatar).toBe(avatar)
			t.expect(avatar.Model.Parent).toBe(puppet.Model)
			puppet:Release() -- no park: unparented as before
			t.expect(puppet.Model.Parent).toBeNil()
			puppet:Destroy()
			cache:Destroy()
			rig.Character:Destroy()
			for _, folder in { holder, park, stage } do
				folder:Destroy()
			end
			template:Destroy()
		end)
	end)

	t.describe("AvatarKid cache", function()
		t.it("reuses released clones of the same template and caps the idle list", function()
			local template = Mannequin.build()
			local cache = AvatarKid.newCache(2)
			local a = cache:Acquire(template) :: AvatarKid.AvatarKid
			local b = cache:Acquire(template) :: AvatarKid.AvatarKid
			local c = cache:Acquire(template) :: AvatarKid.AvatarKid
			t.expect(a ~= b and b ~= c).toBe(true)
			cache:Release(a)
			cache:Release(b)
			cache:Release(c)
			t.expect(cache:Count()).toBe(2)
			local again = cache:Acquire(template)
			t.expect(again == b or again == c).toBe(true)
			cache:Forget(template)
			t.expect(cache:Count()).toBe(0)
			cache:Destroy()
			template:Destroy()
		end)
	end)

	t.describe("PuppetPool", function()
		t.it("reuses released items and caps the idle list", function()
			local created, destroyed = 0, 0
			local pool = PuppetPool.new(function()
				created += 1
				return { Id = created }
			end, function() end, function()
				destroyed += 1
			end, 2)
			local items = {}
			for index = 1, 4 do
				items[index] = pool:Acquire()
			end
			t.expect(pool:GetStats()).toEqual({ Active = 4, Pooled = 0, Built = 4 })
			for index = 1, 4 do
				pool:Release(items[index])
			end
			t.expect(pool:GetStats()).toEqual({ Active = 0, Pooled = 2, Built = 4 })
			t.expect(destroyed).toBe(2)
			pool:Release(items[1]) -- double release is ignored
			t.expect(pool:GetStats().Pooled).toBe(2)
			pool:Acquire()
			pool:Acquire()
			t.expect(created).toBe(4) -- served from the idle list
			pool:Destroy()
		end)

		t.it("keeps instance counts stable over repeated spawn/despawn of 8 real avatar puppets", function()
			local template = Mannequin.build()
			local cache = AvatarKid.newCache(12)
			local pool = PuppetPool.new(function()
				return Puppet.new(cache)
			end, function(p: Puppet)
				p:Release()
			end, function(p: Puppet)
				p:Destroy()
			end, 12)
			local holder = Instance.new("Folder")
			local counts: { number } = {}
			for _ = 1, 5 do
				local live: { Puppet } = {}
				for index = 1, 8 do
					local p = pool:Acquire()
					p:Assign(index, ID.KidGround)
					p:SetTemplate(template)
					p.Model.Parent = holder
					table.insert(live, p)
				end
				table.insert(counts, #holder:GetDescendants())
				for _, p in live do
					pool:Release(p)
				end
				t.expect(#holder:GetChildren()).toBe(0)
			end
			for index = 2, #counts do
				t.expect(counts[index]).toBe(counts[1])
			end
			t.expect(pool:GetStats().Built).toBe(8)
			t.expect(cache:Count()).toBe(8) -- the 8 avatar clones are reused every cycle
			pool:Destroy()
			cache:Destroy()
			holder:Destroy()
			template:Destroy()
		end)
	end)
end
