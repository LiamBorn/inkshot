--!strict
--[[
	GrateWorld — a deterministic MovementCore environment with grates and rails (Chat 06B specs; not a
	spec). Solid boxes are seen by every probe; grate boxes only by kid probes (the environment tracks
	the form through SetForm, like MovementEnvironment's collision groups); rails exist only for
	RailProbe (thin rails the footprint rays miss), through the same Grates.RailTopUnder math the game
	uses. Owner: Chat 06B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Grates = require(ReplicatedStorage.Shared.Movement.Grates)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local FakeWorld = require(script.Parent.Parent.Movement.FakeWorld)

type Rail = { CFrame: CFrame, Size: Vector3, Token: Instance }

export type GrateWorld = {
	Solid: FakeWorld.World,
	Grates: FakeWorld.World,
	Rails: { Rail },
	Form: MovementTypes.Form,
	SetFormCalls: number,
	AddRail: (self: GrateWorld, cframe: CFrame, size: Vector3) -> Instance,
	Environment: (self: GrateWorld) -> MovementTypes.Environment,
	Destroy: (self: GrateWorld) -> (),
}

local GrateWorld = {}

function GrateWorld.new(): GrateWorld
	local world = {
		Solid = FakeWorld.new(),
		Grates = FakeWorld.new(),
		Rails = {},
		Form = "Kid",
		SetFormCalls = 0,
	} :: any

	function world.AddRail(self: GrateWorld, cframe: CFrame, size: Vector3): Instance
		-- An unparented token identifies the rail in probe results (never enters the DataModel).
		local token: Instance = Instance.new("Folder")
		token.Name = "Rail" .. (#self.Rails + 1)
		local rail: Rail = { CFrame = cframe, Size = size, Token = token }
		table.insert(self.Rails, rail)
		return token
	end

	function world.Environment(self: GrateWorld): MovementTypes.Environment
		return {
			Raycast = function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
				local p1, n1, i1 = self.Solid:Raycast(origin, direction)
				if self.Form == "Squid" then
					return p1, n1, i1
				end
				local p2, n2, i2 = self.Grates:Raycast(origin, direction)
				if p2 == nil then
					return p1, n1, i1
				end
				if p1 == nil or (p2 - origin).Magnitude < (p1 - origin).Magnitude then
					return p2, n2, i2
				end
				return p1, n1, i1
			end,
			GroundRelation = nil,
			WallRelation = nil,
			SetForm = function(form: MovementTypes.Form)
				self.Form = form
				self.SetFormCalls += 1
			end,
			RailProbe = function(feet: Vector3, up: number, down: number, radius: number, out: MovementTypes.RailHit): boolean
				if self.Form == "Squid" then
					return false
				end
				local best = -math.huge
				local found = false
				for _, rail in self.Rails do
					local topY, normal, offset = Grates.RailTopUnder(rail.CFrame, rail.Size, feet, up, down, radius)
					if topY ~= nil and normal ~= nil and offset ~= nil and topY > best then
						best = topY
						found = true
						out.Position = Vector3.new(feet.X, topY, feet.Z)
						out.Normal = normal
						out.Instance = rail.Token
						out.Offset = offset
					end
				end
				return found
			end,
		}
	end

	function world.Destroy(self: GrateWorld)
		for _, rail in self.Rails do
			rail.Token:Destroy()
		end
		table.clear(self.Rails)
	end

	return world :: GrateWorld
end

return GrateWorld
