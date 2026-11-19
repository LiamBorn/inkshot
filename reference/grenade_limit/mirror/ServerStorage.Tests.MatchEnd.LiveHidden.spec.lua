--!strict
-- MatchEnd/LiveHidden (match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8):
-- CharacterVisualController:SetLiveHidden. The API (booleans only; GetAttachment gives nil while hidden, so tags, bars
-- and FX leave the live puppets), and the way it hides them, on real Edit-mode puppets (the code-built Mannequin on a
-- fake gameplay root, as in Characters/Puppet): a live puppet stepped with the hidden frame context (its camera at
-- LiveHiddenEye) places nothing and shows nothing yet keeps animating; one splatted mid-swell disappears at once and
-- is still gone when shown again after the pop; a living one comes back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controller = StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local AvatarKid = require(Controller.AvatarKid)
local Puppet = require(Controller.Puppet)
local CharacterVisualController = require(Controller)

type Puppet = Puppet.Puppet

local ID = CharacterState.Id
local DT = 1 / 60
local FEET = Vector3.new(0, 200, 0)

local function context(eye: Vector3): Puppet.FrameContext
	return { CameraPosition = eye, QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
end

local function visible(): Puppet.FrameContext
	return context(FEET + Vector3.new(0, 3, 10))
end

-- The controller's own hidden context: its camera at LiveHiddenEye.
local function hidden(): Puppet.FrameContext
	return context(CharacterVisualController.LiveHiddenEye)
end

-- Steps `frames` frames; returns the parts placed in the last one and every event seen.
local function step(puppet: Puppet, ctx: Puppet.FrameContext, frames: number, events: { string }?): number
	for _ = 1, frames do
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		for _, event in puppet:Step(DT, ctx) do
			if events ~= nil then
				table.insert(events, event)
			end
		end
	end
	return ctx.Count
end

return function(t: TestKit.Context)
	t.describe("CharacterVisualController:SetLiveHidden", function()
		t.it("takes booleans, reports its state, and hides the live puppets' attachments while on", function()
			t.expect(CharacterVisualController:IsLiveHidden()).toBe(false)
			t.expect(typeof(CharacterVisualController.LiveHiddenEye)).toBe("Vector3")
			t.expect(CharacterVisualController.LiveHiddenEye.Magnitude).toBeGreaterThan(CharacterVisualConfig.Lod.CullDistance * 100)
			local ok, problem = pcall(function()
				CharacterVisualController:SetLiveHidden(true)
				t.expect(CharacterVisualController:IsLiveHidden()).toBe(true)
				t.expect(CharacterVisualController:GetAttachment(1, "HeadTop")).toBeNil()
				CharacterVisualController:SetLiveHidden(true) -- idempotent
				t.expect(CharacterVisualController:IsLiveHidden()).toBe(true)
				CharacterVisualController:SetLiveHidden(false)
				t.expect(CharacterVisualController:IsLiveHidden()).toBe(false)
				t.expect(function()
					CharacterVisualController:SetLiveHidden("yes" :: any)
				end).toThrow("boolean")
			end)
			CharacterVisualController:SetLiveHidden(false)
			if not ok then
				t.fail(tostring(problem))
			end
		end)
	end)

	t.describe("a live puppet stepped hidden", function()
		local puppet: Puppet
		local template: Model
		local character: Model
		t.beforeEach(function()
			template = Mannequin.build()
			character = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Shape = Enum.PartType.Ball
			root.Size = CharacterRig.GetColliderSize()
			root.CFrame = CFrame.new(FEET + Vector3.new(0, CharacterRig.GetFeetOffset(), 0))
			root.Anchored = true
			root.Parent = character
			puppet = Puppet.new()
			puppet:Assign(42, ID.KidGround)
			puppet:SetTemplate(template)
			puppet:SetCharacter(character, root)
			puppet.StateId = ID.KidGround
			puppet:SetRelation("Enemy") -- an outlined puppet
		end)
		t.afterEach(function()
			puppet:Destroy()
			character:Destroy()
			template:Destroy()
		end)

		t.it("places nothing and shows nothing: culled, avatar hidden, no outline", function()
			t.expect(step(puppet, visible(), 3)).toBeGreaterThan(10)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar.Visible).toBe(true)
			t.expect(step(puppet, hidden(), 2)).toBe(0)
			t.expect(puppet.Culled).toBe(true)
			t.expect(avatar.Visible).toBe(false)
			local accent = puppet.Model:FindFirstChild("Accent") :: Highlight?
			t.expect(accent == nil or accent.Enabled == false).toBe(true)
			t.expect(puppet.Mound.LocalTransparencyModifier).toBe(1)
		end)

		t.it("hides a puppet splatted mid-swell at once; shown again after the pop it stays gone", function()
			step(puppet, visible(), 3)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			puppet.StateId = ID.Dead
			step(puppet, visible(), 1) -- the swell has begun: the body is still there
			t.expect(avatar.Visible).toBe(true)
			local events: { string } = {}
			local swell = (CharacterVisualConfig :: any).Death.SwellTime
			t.expect(step(puppet, hidden(), 1, events)).toBe(0)
			t.expect(avatar.Visible).toBe(false)
			step(puppet, hidden(), math.ceil(swell / DT) + 2, events)
			t.expect(table.find(events, "Died")).never.toBeNil() -- the animator kept running: the pop happened
			t.expect(step(puppet, visible(), 3)).toBe(0) -- shown again: no body
			t.expect(avatar.Visible).toBe(false)
			t.expect(puppet.Animator.Hidden).toBe(true)
		end)

		t.it("brings a living puppet back when shown again", function()
			step(puppet, visible(), 2)
			step(puppet, hidden(), 30)
			local avatar = puppet.Avatar :: AvatarKid.AvatarKid
			t.expect(avatar.Visible).toBe(false)
			t.expect(step(puppet, visible(), 1)).toBeGreaterThan(10)
			t.expect(avatar.Visible).toBe(true)
			t.expect(puppet.Culled).toBe(false)
		end)
	end)
end
