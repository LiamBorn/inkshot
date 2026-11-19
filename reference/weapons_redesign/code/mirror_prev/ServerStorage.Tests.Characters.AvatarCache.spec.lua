--!strict
--[[
	Tests for the avatar clone cache's pre-warm, holder and spread entry / exit (Chat 48; user request
	2026-10-05: "preload the bots' avatars during the vote, which removes a small stutter at round start").
	Edit mode: templates are the code-built Mannequin (a real R15), the holder is a plain Folder (the chunked
	steps are the same in or out of the Workspace), builds are counted through the injected Make and the
	clock is fake (every read advances it 1 ms, so a 2 ms frame budget moves about two children per Step).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controller = StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local AvatarKid = require(Controller.AvatarKid)

type AvatarKid = AvatarKid.AvatarKid

local PARK = CFrame.new(0, 4000, 0)

type Rig = {
	Cache: AvatarKid.Cache,
	Holder: Folder,
	Built: { Model }, -- templates in build order (Make calls)
}

local function fakeClock(): () -> number
	local now = 0
	return function(): number
		now += 0.001
		return now
	end
end

local function newRig(maxSize: number, warmSize: number, withHolder: boolean?): Rig
	local holder = Instance.new("Folder")
	holder.Name = "Parked"
	local built: { Model } = {}
	local cache = AvatarKid.newCache(maxSize, {
		Holder = if withHolder == false then nil else holder :: Instance,
		WarmSize = warmSize,
		FrameBudget = 0.002,
		Park = PARK,
		Clock = fakeClock(),
		Make = function(template: Model): (AvatarKid?, string?)
			table.insert(built, template)
			return AvatarKid.new(template)
		end,
	})
	return { Cache = cache, Holder = holder, Built = built }
end

-- Steps the cache until it has no chunked work left; returns the number of Steps (bounded).
local function drain(cache: AvatarKid.Cache): number
	local steps = 0
	while cache:IsBusy() and steps < 500 do
		cache:Step()
		steps += 1
	end
	return steps
end

local function complete(avatar: AvatarKid): boolean
	if avatar:IsAttaching() or avatar.Model.PrimaryPart ~= avatar.Skeleton.Parts[1] then
		return false
	end
	for _, part in avatar.Skeleton.Parts do
		if part.Parent ~= avatar.Model or part.CanCollide or part.CanQuery or part.CanTouch then
			return false
		end
	end
	return avatar.Model:FindFirstChildWhichIsA("Humanoid") ~= nil
end

return function(t: TestKit.Context)
	t.describe("AvatarKid cache: pre-warm (Chat 48)", function()
		t.it("builds a clone ahead that Acquire hands out without a new build, entering its holder in chunks", function()
			local rig = newRig(12, 12)
			local template = Mannequin.build()
			local ok, why = rig.Cache:Warm(template)
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			t.expect(#rig.Built).toBe(1)
			t.expect(rig.Cache:Has(template)).toBe(true)
			t.expect(rig.Cache:Count()).toBe(1)
			-- the empty clone waits in the holder; its children come in a few per Step
			local kid = rig.Holder:FindFirstChildWhichIsA("Model")
			t.expect(kid).never.toBeNil()
			t.expect(rig.Cache:IsBusy()).toBe(true)
			local stats = rig.Cache:GetStats()
			t.expect(stats.Warm).toBe(1)
			t.expect(stats.Entering).toBe(1)
			rig.Cache:Step()
			t.expect(rig.Cache:IsBusy()).toBe(true) -- 17 children, ~2 per 2 ms Step: not all at once
			local steps = drain(rig.Cache)
			t.expect(steps).toBeGreaterThan(2)
			t.expect(rig.Cache:IsBusy()).toBe(false)
			t.expect(rig.Cache:GetStats().Entering).toBe(0)
			-- parked far above the map, hidden, nothing interactive
			local root = (kid :: Model).PrimaryPart :: BasePart
			t.expect(root).never.toBeNil()
			t.expect(math.abs(root.Position.Y - PARK.Position.Y) < 50).toBe(true)

			local avatar = rig.Cache:Acquire(template) :: AvatarKid
			t.expect(avatar).never.toBeNil()
			t.expect(avatar.Model).toBe(kid)
			t.expect(#rig.Built).toBe(1) -- no build at the Acquire
			t.expect(complete(avatar)).toBe(true)
			t.expect(avatar.Visible).toBe(false)
			stats = rig.Cache:GetStats()
			t.expect(stats.WarmHits).toBe(1)
			t.expect(stats.Misses).toBe(0)
			t.expect(stats.Warm).toBe(0)
			rig.Cache:Destroy()
			template:Destroy()
		end)

		t.it("an Acquire during the chunked entry completes it at once", function()
			local rig = newRig(12, 12)
			local template = Mannequin.build()
			rig.Cache:Warm(template)
			rig.Cache:Step() -- part of the children only
			local avatar = rig.Cache:Acquire(template) :: AvatarKid
			t.expect(complete(avatar)).toBe(true)
			t.expect(rig.Cache:IsBusy()).toBe(false)
			t.expect(#rig.Built).toBe(1)
			rig.Cache:Destroy()
			template:Destroy()
		end)

		t.it("never builds twice for one template; at WarmSize the oldest warm clone makes room", function()
			local rig = newRig(12, 2)
			local a, b, c = Mannequin.build(), Mannequin.build(), Mannequin.build()
			t.expect((rig.Cache:Warm(a))).toBe(true)
			local again, whyAgain = rig.Cache:Warm(a)
			t.expect(again).toBe(false)
			t.expect(whyAgain).toBe("Cached")
			t.expect((rig.Cache:Warm(b))).toBe(true)
			drain(rig.Cache)
			-- a lobby player never streams this round's bots in: the next round's looks replace the oldest
			t.expect((rig.Cache:Warm(c))).toBe(true)
			t.expect(#rig.Built).toBe(3)
			t.expect(rig.Cache:Has(a)).toBe(false)
			t.expect(rig.Cache:Has(b)).toBe(true)
			t.expect(rig.Cache:Has(c)).toBe(true)
			local stats = rig.Cache:GetStats()
			t.expect(stats.Warm).toBe(2)
			t.expect(stats.Evicted).toBe(1)
			t.expect(stats.Doomed).toBe(1) -- it leaves in chunks
			drain(rig.Cache)
			t.expect(rig.Cache:GetStats().Destroyed).toBe(1)
			t.expect(#rig.Holder:GetChildren()).toBe(2)
			rig.Cache:Destroy()
			for _, template in { a, b, c } do
				template:Destroy()
			end
		end)

		t.it("is off with WarmSize 0", function()
			local rig = newRig(12, 0)
			local template = Mannequin.build()
			local ok, why = rig.Cache:Warm(template)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Disabled")
			t.expect(#rig.Built).toBe(0)
			rig.Cache:Destroy()
			template:Destroy()
		end)

		t.it("keeps warm clones when released ones overflow the LRU (the previous round's bots)", function()
			-- the vote: ten next-round looks warmed; then the old round's twelve clones are released
			local rig = newRig(12, 12)
			local fresh: { Model } = {}
			for index = 1, 10 do
				fresh[index] = Mannequin.build()
				rig.Cache:Warm(fresh[index])
			end
			drain(rig.Cache)
			local old: { Model } = {}
			local inUse: { AvatarKid } = {}
			for index = 1, 14 do
				old[index] = Mannequin.build()
				inUse[index] = rig.Cache:Acquire(old[index]) :: AvatarKid
			end
			for _, avatar in inUse do
				rig.Cache:Release(avatar)
			end
			local stats = rig.Cache:GetStats()
			t.expect(stats.Idle).toBe(12)
			t.expect(stats.Evicted).toBe(2)
			t.expect(stats.Warm).toBe(10)
			local builds = #rig.Built
			for index = 1, 10 do
				t.expect(rig.Cache:Acquire(fresh[index])).never.toBeNil()
			end
			t.expect(#rig.Built).toBe(builds) -- every new bot found its clone
			t.expect(rig.Cache:GetStats().WarmHits).toBe(10)
			rig.Cache:Destroy()
			for _, template in fresh do
				template:Destroy()
			end
			for _, template in old do
				template:Destroy()
			end
		end)
	end)

	t.describe("AvatarKid cache: holder and spread exits (Chat 48)", function()
		t.it("parks released clones in the holder and re-uses them (a respawn)", function()
			local rig = newRig(12, 12)
			local template = Mannequin.build()
			local avatar = rig.Cache:Acquire(template) :: AvatarKid
			local puppetModel = Instance.new("Model")
			avatar.Model.Parent = puppetModel
			avatar:SetVisible(true)
			rig.Cache:Release(avatar)
			t.expect(avatar.Model.Parent).toBe(rig.Holder)
			t.expect(avatar.Visible).toBe(false)
			t.expect(rig.Cache:Acquire(template)).toBe(avatar)
			t.expect(rig.Cache:GetStats().Hits).toBe(1)
			t.expect(#rig.Built).toBe(1)
			rig.Cache:Destroy()
			puppetModel:Destroy()
			template:Destroy()
		end)

		t.it("without a holder released clones are unparented and dropped at once (Chat 18B behaviour)", function()
			local rig = newRig(1, 12, false)
			local template = Mannequin.build()
			local a = rig.Cache:Acquire(template) :: AvatarKid
			local b = rig.Cache:Acquire(template) :: AvatarKid
			rig.Cache:Release(a)
			t.expect(a.Model.Parent).toBeNil()
			rig.Cache:Release(b) -- evicts a
			t.expect(rig.Cache:IsBusy()).toBe(false)
			t.expect(rig.Cache:GetStats().Destroyed).toBe(1)
			t.expect(rig.Cache:Count()).toBe(1)
			rig.Cache:Destroy()
			template:Destroy()
		end)

		t.it("Forget drops warm and idle clones a few children per Step, never at once", function()
			local rig = newRig(12, 12)
			local template = Mannequin.build()
			local other = Mannequin.build()
			rig.Cache:Warm(template)
			drain(rig.Cache)
			local avatar = rig.Cache:Acquire(other) :: AvatarKid
			rig.Cache:Release(avatar)
			t.expect(rig.Cache:GetStats().Warm).toBe(1)
			local kids = rig.Holder:GetChildren()
			t.expect(#kids).toBe(2)
			rig.Cache:Forget(template)
			rig.Cache:Forget(other)
			local stats = rig.Cache:GetStats()
			t.expect(stats.Warm).toBe(0)
			t.expect(stats.Idle).toBe(0)
			t.expect(stats.Doomed).toBe(2)
			t.expect(stats.Forgotten).toBe(2)
			t.expect(rig.Cache:Has(template)).toBe(false)
			rig.Cache:Step()
			t.expect(rig.Cache:IsBusy()).toBe(true) -- 34 children: more than one Step
			local steps = drain(rig.Cache)
			t.expect(steps).toBeGreaterThan(2)
			t.expect(#rig.Holder:GetChildren()).toBe(0)
			t.expect(rig.Cache:GetStats().Destroyed).toBe(2)
			-- a forgotten template is never warmed again
			local again, why = rig.Cache:Warm(template)
			t.expect(again).toBe(false)
			t.expect(why).toBe("Forgotten")
			rig.Cache:Destroy()
			template:Destroy()
			other:Destroy()
		end)

		t.it("a clone released after its template was forgotten is dropped, not kept", function()
			local rig = newRig(12, 12)
			local template = Mannequin.build()
			local avatar = rig.Cache:Acquire(template) :: AvatarKid -- a puppet shows it
			local puppetModel = Instance.new("Model")
			avatar.Model.Parent = puppetModel
			rig.Cache:Forget(template) -- the bot left: its template goes first
			rig.Cache:Release(avatar) -- then its puppet lets the clone go
			local stats = rig.Cache:GetStats()
			t.expect(stats.Idle).toBe(0)
			t.expect(stats.Doomed).toBe(1)
			t.expect(avatar.Model.Parent).toBe(rig.Holder) -- out of the puppet (a move), leaving in chunks
			drain(rig.Cache)
			t.expect(avatar.Model.Parent).toBeNil()
			t.expect(rig.Cache:GetStats().Destroyed).toBe(1)
			rig.Cache:Destroy()
			puppetModel:Destroy()
			template:Destroy()
		end)

		t.it("instance counts stay flat over rounds of warm, use, release and forget", function()
			local rig = newRig(12, 12)
			local counts: { number } = {}
			for _ = 1, 4 do
				local round: { Model } = {}
				for index = 1, 10 do
					round[index] = Mannequin.build()
					rig.Cache:Warm(round[index])
				end
				drain(rig.Cache)
				local shown: { AvatarKid } = {}
				for index = 1, 10 do
					shown[index] = rig.Cache:Acquire(round[index]) :: AvatarKid
				end
				for _, avatar in shown do
					rig.Cache:Release(avatar)
				end
				for _, template in round do
					rig.Cache:Forget(template)
					template:Destroy()
				end
				drain(rig.Cache)
				table.insert(counts, #rig.Holder:GetDescendants())
			end
			t.expect(counts).toEqual({ 0, 0, 0, 0 })
			local stats = rig.Cache:GetStats()
			t.expect(stats.Warmed).toBe(40)
			t.expect(stats.WarmHits).toBe(40)
			t.expect(stats.Misses).toBe(0)
			t.expect(stats.Destroyed).toBe(40)
			rig.Cache:Destroy()
		end)

		t.it("Destroy frees everything at once", function()
			local rig = newRig(12, 12)
			local a, b = Mannequin.build(), Mannequin.build()
			rig.Cache:Warm(a)
			local avatar = rig.Cache:Acquire(b) :: AvatarKid
			rig.Cache:Release(avatar)
			rig.Cache:Destroy()
			t.expect(#rig.Holder:GetChildren()).toBe(0)
			t.expect(rig.Cache:Count()).toBe(0)
			a:Destroy()
			b:Destroy()
		end)
	end)

	t.describe("CharacterVisualConfig.Avatar sizes (Chat 48)", function()
		t.it("holds a round's bots, the player and spares in the LRU and in the warm set", function()
			local wanted = 2 * RotationConfig.MinTeamSize + 2
			local avatar = CharacterVisualConfig.Avatar
			t.expect(avatar.CacheSize >= wanted).toBe(true)
			t.expect(avatar.Prewarm.WarmSize >= wanted).toBe(true)
			t.expect(CharacterVisualConfig.Pool.Prewarm >= wanted).toBe(true)
			t.expect(CharacterVisualConfig.Pool.MaxPooled >= CharacterVisualConfig.Pool.Prewarm).toBe(true)
			t.expect(avatar.Prewarm.FrameBudgetMs > 0 and avatar.Prewarm.FrameBudgetMs <= 4).toBe(true)
		end)
	end)
end
