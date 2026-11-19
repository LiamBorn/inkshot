--!strict
--[[
	LookStage — prebuilt ("staged") looks for the bots that register next (private helper of AvatarService,
	Chat 44; user request 2026-10-04: "each round, the bots should have new usernames — and also new
	avatars"). Every rotation round starts with new bots; their looks are built while the previous round
	shows its results and the vote, so the new bots wear their real avatar from the round's Intro instead
	of the Default look. Pure bookkeeping (no Instances, no yields): AvatarService runs the builds and owns
	the templates.

	  * Target: how many looks to keep prebuilt (ready + building). RotationService asks for the next
	    round's bots when a round ends, for none once the next round's bots took them, and for a few
	    spares while a round plays (the bot that takes a leaver's slot appears with its look at once).
	  * Builds: CanStart while ready + building < Target and fewer than `maxBuilding` run. NextSource keeps
	    about Share of the target friends' looks (Wardrobe.target: round(share x target)) while a friend's
	    look is ready, else random looks.
	  * Take hands out the oldest ready look. Trim removes the newest ready looks beyond the target (the
	    target dropped). Remove takes out the ready looks a predicate rejects (e.g. the avatar of a player
	    who joined the server meanwhile).
	  * Begin / Finish count the builds in flight; a finished build goes to a bot still waiting for its look
	    first (AvatarService), else Add puts it in the stock while HasRoom, else it is discarded.

		LookStage.new() -> stage
		stage:SetTarget(count)  :GetTarget()  :CanStart(maxBuilding)  :NextSource(share, friendReady)
		stage:Begin(source) -> serial  :Finish(serial)  :HasRoom()  :Add(look)  :Take() -> Look?
		stage:Trim() -> { Look }  :Remove(reject) -> { Look }  :Counts() -> Counts
]]

local Wardrobe = require(script.Parent.Wardrobe)

export type Source = "Friend" | "Random"

-- A finished prebuilt look; Item is AvatarService's (the template and the look it was built from).
export type Look = { Serial: number, Source: string, Item: any }

export type Counts = {
	Target: number,
	Ready: number,
	Building: number,
	Friends: number, -- friends' looks ready or being built
}

export type Stage = {
	SetTarget: (self: Stage, count: number) -> (),
	GetTarget: (self: Stage) -> number,
	CanStart: (self: Stage, maxBuilding: number) -> boolean,
	NextSource: (self: Stage, share: number, friendReady: boolean) -> Source,
	Begin: (self: Stage, source: Source) -> number,
	Finish: (self: Stage, serial: number) -> (),
	HasRoom: (self: Stage) -> boolean,
	Add: (self: Stage, look: Look) -> (),
	Take: (self: Stage) -> Look?,
	Trim: (self: Stage) -> { Look },
	Remove: (self: Stage, reject: (look: Look) -> boolean) -> { Look },
	Counts: (self: Stage) -> Counts,
}

local LookStage = {}

function LookStage.new(): Stage
	local target = 0
	local serial = 0
	local ready: { Look } = {}
	local building: { [number]: Source } = {}
	local buildingCount = 0

	local stage = {} :: Stage

	local function friends(): number
		local count = 0
		for _, look in ready do
			if look.Source == "Friend" then
				count += 1
			end
		end
		for _, source in building do
			if source == "Friend" then
				count += 1
			end
		end
		return count
	end

	-- How many looks to keep prebuilt (ready + building).
	function stage.SetTarget(_self: Stage, count: number)
		if type(count) ~= "number" or count ~= count or count < 0 or count % 1 ~= 0 then
			error("LookStage:SetTarget: count must be an integer >= 0", 2)
		end
		target = count
	end

	function stage.GetTarget(_self: Stage): number
		return target
	end

	-- True while another build may start: below the target and below `maxBuilding` builds in flight.
	function stage.CanStart(_self: Stage, maxBuilding: number): boolean
		return buildingCount < maxBuilding and #ready + buildingCount < target
	end

	-- The source the next build should take: a friend's look while the staged friends are below the share.
	function stage.NextSource(_self: Stage, share: number, friendReady: boolean): Source
		if friendReady and friends() < Wardrobe.target(target, share) then
			return "Friend"
		end
		return "Random"
	end

	-- A build starts; its serial names the look (and Finish ends it).
	function stage.Begin(_self: Stage, source: Source): number
		serial += 1
		building[serial] = source
		buildingCount += 1
		return serial
	end

	-- The build `key` ended (built or not).
	function stage.Finish(_self: Stage, key: number)
		if building[key] ~= nil then
			building[key] = nil
			buildingCount -= 1
		end
	end

	-- A finished look may join the stock (fewer ready looks than the target).
	function stage.HasRoom(_self: Stage): boolean
		return #ready < target
	end

	function stage.Add(_self: Stage, look: Look)
		table.insert(ready, look)
	end

	-- The oldest ready look (it has been on the clients the longest), or nil.
	function stage.Take(_self: Stage): Look?
		if #ready == 0 then
			return nil
		end
		return table.remove(ready, 1)
	end

	-- The ready looks beyond the target, newest first, out of the stock.
	function stage.Trim(_self: Stage): { Look }
		local removed: { Look } = {}
		while #ready > target do
			table.insert(removed, table.remove(ready) :: Look)
		end
		return removed
	end

	-- The ready looks `reject` refuses, out of the stock (order kept for the others).
	function stage.Remove(_self: Stage, reject: (look: Look) -> boolean): { Look }
		local removed: { Look } = {}
		for index = #ready, 1, -1 do
			if reject(ready[index]) then
				table.insert(removed, table.remove(ready, index) :: Look)
			end
		end
		return removed
	end

	function stage.Counts(_self: Stage): Counts
		return { Target = target, Ready = #ready, Building = buildingCount, Friends = friends() }
	end

	return stage
end

return table.freeze(LookStage)
