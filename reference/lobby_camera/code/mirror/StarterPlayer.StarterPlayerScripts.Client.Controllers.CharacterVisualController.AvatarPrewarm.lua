--!strict
--[[
	AvatarPrewarm — which avatar templates this client clones ahead, and when (Chat 48; user request
	2026-10-05: "preload the bots' avatars during the vote, which removes a small stutter at round start").

	The server's AvatarService prebuilds the next round's bot looks during the results and the vote as
	templates named `<Prefix><n>` ("Staged1", "Staged2", ...) in ReplicatedStorage.Avatars (two spares also
	while a round plays); a bot that registers takes the oldest and the SAME instance is renamed to its
	CombatantId, so a clone built from the prebuilt template is the clone its puppet needs.
	Offer(template) (AvatarSource.TemplateReady) queues a prebuilt template; Withdraw(template)
	(AvatarSource.TemplateGone) drops it; Next() hands out the oldest queued template that is still wanted
	(IsWanted: in the folder, complete, no clone cached, no puppet showing it) at most once per Interval
	seconds. Pure: the checks and the clock are injected, so specs drive it with fakes. Owner: Chat 48.
]]

export type Options = {
	Prefix: string, -- prebuilt look names: Prefix followed by digits
	Interval: number, -- seconds between two templates handed out
	IsWanted: (template: Model) -> boolean,
	Clock: (() -> number)?, -- default os.clock
	Enabled: boolean?, -- default true
}

export type Prewarm = {
	IsPrebuilt: (self: Prewarm, name: string) -> boolean,
	Offer: (self: Prewarm, template: Instance) -> boolean,
	Withdraw: (self: Prewarm, template: Instance) -> (),
	Next: (self: Prewarm) -> Model?,
	Size: (self: Prewarm) -> number,
	SetEnabled: (self: Prewarm, enabled: boolean) -> (),
	IsEnabled: (self: Prewarm) -> boolean,
	Clear: (self: Prewarm) -> (),
}

local AvatarPrewarm = {}

function AvatarPrewarm.new(options: Options): Prewarm
	assert(type(options) == "table", "AvatarPrewarm.new: options required")
	assert(type(options.Prefix) == "string" and options.Prefix ~= "", "AvatarPrewarm.new: Prefix must be a non-empty string")
	assert(type(options.Interval) == "number" and options.Interval >= 0, "AvatarPrewarm.new: Interval must be >= 0")
	assert(type(options.IsWanted) == "function", "AvatarPrewarm.new: IsWanted must be a function")
	local pattern = "^" .. string.gsub(options.Prefix, "%p", "%%%0") .. "%d+$"
	local interval = options.Interval
	local isWanted = options.IsWanted
	local clock = options.Clock or os.clock
	local enabled = options.Enabled ~= false
	local queue: { Model } = {}
	local queued: { [Model]: boolean } = {}
	local nextAt = -math.huge

	local self = {} :: Prewarm

	function self.IsPrebuilt(_self: Prewarm, name: string): boolean
		return type(name) == "string" and string.match(name, pattern) ~= nil
	end

	-- A template became complete: queued when it is a prebuilt look (true), ignored otherwise.
	function self.Offer(_self: Prewarm, template: Instance): boolean
		if not template:IsA("Model") or not self:IsPrebuilt(template.Name) then
			return false
		end
		local model = template :: Model
		if queued[model] then
			return false
		end
		queued[model] = true
		table.insert(queue, model)
		return true
	end

	function self.Withdraw(_self: Prewarm, template: Instance)
		if not template:IsA("Model") then
			return
		end
		local model = template :: Model
		if not queued[model] then
			return
		end
		queued[model] = nil
		local index = table.find(queue, model)
		if index ~= nil then
			table.remove(queue, index)
		end
	end

	function self.Next(_self: Prewarm): Model?
		if not enabled or #queue == 0 or clock() < nextAt then
			return nil
		end
		while #queue > 0 do
			local template = table.remove(queue, 1) :: Model
			queued[template] = nil
			if isWanted(template) then
				nextAt = clock() + interval
				return template
			end
		end
		return nil
	end

	function self.Size(_self: Prewarm): number
		return #queue
	end

	function self.SetEnabled(_self: Prewarm, on: boolean)
		enabled = on == true
	end

	function self.IsEnabled(_self: Prewarm): boolean
		return enabled
	end

	function self.Clear(_self: Prewarm)
		table.clear(queue)
		table.clear(queued)
	end

	return self
end

return AvatarPrewarm
