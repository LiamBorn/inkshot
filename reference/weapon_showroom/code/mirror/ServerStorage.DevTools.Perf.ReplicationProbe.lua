--!strict
--[[
	ReplicationProbe — counts what the server changes in the replicated world during a perf window,
	to explain Stats.DataSendKbps beyond the remotes (Net's traffic meter covers those):
	  * script property writes on bot characters (Workspace.BotCharacters descendants, .Changed by
	    Class.Property; physics motion does not fire Changed, script writes do and replicate);
	  * attribute writes on the combatant records (ReplicatedStorage.Combatants/*), on ReplicatedStorage
	    itself and on bot character models;
	  * instance churn in Workspace (DescendantAdded / DescendantRemoving by class).
	Counts only (bytes depend on Roblox's encoding and compression); pair with DataSendKbps.

		local probe = ReplicationProbe.new(); probe:Begin() ... local lines = probe:Finish(seconds)
	Owner: Chat 25 (DevTools/Perf, Studio only).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local TOP = 12 -- rows per section

export type ReplicationProbe = {
	Begin: (self: ReplicationProbe) -> (),
	Finish: (self: ReplicationProbe, seconds: number) -> { string },
}

local ReplicationProbe = {}

local function bump(map: { [string]: number }, key: string)
	map[key] = (map[key] or 0) + 1
end

local function top(map: { [string]: number }, seconds: number): string
	local rows: { { Key: string, Count: number } } = {}
	local total = 0
	for key, count in map do
		table.insert(rows, { Key = key, Count = count })
		total += count
	end
	table.sort(rows, function(a, b)
		if a.Count ~= b.Count then
			return a.Count > b.Count
		end
		return a.Key < b.Key
	end)
	local parts: { string } = {}
	for index, row in rows do
		if index > TOP then
			break
		end
		table.insert(parts, string.format("%s %.1f", row.Key, row.Count / seconds))
	end
	return string.format("%.1f/s total: %s", total / seconds, if #parts > 0 then table.concat(parts, ", ") else "-")
end

function ReplicationProbe.new(): ReplicationProbe
	local connections: { RBXScriptConnection } = {}
	local watched: { [Instance]: boolean } = {}
	local properties: { [string]: number } = {}
	local attributes: { [string]: number } = {}
	local added: { [string]: number } = {}
	local removed: { [string]: number } = {}

	local function watchProperties(instance: Instance)
		if watched[instance] then
			return
		end
		watched[instance] = true
		local className = instance.ClassName
		table.insert(
			connections,
			instance.Changed:Connect(function(property: string)
				bump(properties, className .. "." .. property)
			end)
		)
		if instance:IsA("Model") then
			table.insert(
				connections,
				instance.AttributeChanged:Connect(function(name: string)
					bump(attributes, "Character." .. name)
				end)
			)
		end
	end

	local function watchRecord(record: Instance)
		table.insert(
			connections,
			record.AttributeChanged:Connect(function(name: string)
				bump(attributes, "Record." .. name)
			end)
		)
	end

	local probe = {} :: ReplicationProbe

	function probe.Begin(_self: ReplicationProbe)
		local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
		if bots ~= nil then
			for _, descendant in bots:GetDescendants() do
				watchProperties(descendant)
			end
			table.insert(connections, bots.DescendantAdded:Connect(watchProperties))
		end
		local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		if records ~= nil then
			for _, record in records:GetChildren() do
				watchRecord(record)
			end
			table.insert(connections, records.ChildAdded:Connect(watchRecord))
		end
		table.insert(
			connections,
			ReplicatedStorage.AttributeChanged:Connect(function(name: string)
				bump(attributes, "ReplicatedStorage." .. name)
			end)
		)
		table.insert(
			connections,
			Workspace.DescendantAdded:Connect(function(instance: Instance)
				bump(added, instance.ClassName)
			end)
		)
		table.insert(
			connections,
			Workspace.DescendantRemoving:Connect(function(instance: Instance)
				bump(removed, instance.ClassName)
			end)
		)
	end

	function probe.Finish(_self: ReplicationProbe, seconds: number): { string }
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		table.clear(watched)
		local window = math.max(seconds, 1e-3)
		return {
			"bot character property writes " .. top(properties, window),
			"attribute writes " .. top(attributes, window),
			"workspace instances added " .. top(added, window),
			"workspace instances removed " .. top(removed, window),
		}
	end

	return probe
end

return ReplicationProbe
