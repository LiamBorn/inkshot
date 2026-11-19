--!strict
-- TeamService core: layouts, balancing, free-for-all owner slots, hostility, ink relation, colours
-- and the replicated Teams / PaintOwners folders (built under a scratch root, never in the place).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TeamManager = require(ServerScriptService.Server.Services.TeamService.TeamManager)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local TEAM = Keys.TeamAttributes

type Change = { Id: number, TeamId: number, OwnerId: number }

local function palette(id: string): TeamConfig.Palette
	for _, entry in TeamConfig.Palettes do
		if entry.Id == id then
			return entry
		end
	end
	error("no palette " .. id)
end

return function(t: TestKit.Context)
	local root: Folder
	local changes: { Change }
	local manager: TeamManager.TeamManager

	t.beforeEach(function()
		root = Instance.new("Folder")
		root.Name = "TeamManagerSpecRoot"
		changes = {}
		manager = TeamManager.new({
			Root = root :: Instance,
			OnAssignmentChanged = function(changed: any, teamId: number, ownerId: number)
				changed.TeamId = teamId
				changed.PaintOwnerId = ownerId
				table.insert(changes, { Id = changed.Id, TeamId = teamId, OwnerId = ownerId })
			end,
		})
	end)

	t.afterEach(function()
		manager:Destroy()
		root:Destroy()
	end)

	t.describe("default setup", function()
		t.it("starts as two teams with the default palette and replicates them", function()
			local config = manager:GetConfiguration()
			t.expect(config).toEqual({ TeamType = "Teams", TeamCount = 2, PaletteId = TeamConfig.DefaultPaletteId })
			local default = palette(TeamConfig.DefaultPaletteId)
			local teams = root:FindFirstChild(Keys.Instances.TeamsFolder)
			local owners = root:FindFirstChild(Keys.Instances.PaintOwnersFolder)
			assert(teams and owners, "replication folders expected")
			t.expect(#teams:GetChildren()).toBe(2)
			for teamId = 1, 2 do
				local folder = teams:FindFirstChild(tostring(teamId)) :: Instance
				t.expect(folder:GetAttribute(TEAM.TeamId)).toBe(teamId)
				t.expect(folder:GetAttribute(TEAM.DisplayName)).toBe(default.Names[teamId])
				t.expect(folder:GetAttribute(TEAM.Color)).toBe(default.Colors[teamId])
				local value = owners:FindFirstChild(tostring(teamId)) :: Color3Value
				t.expect(value.ClassName).toBe("Color3Value")
				t.expect(value.Value).toBe(default.Colors[teamId])
			end
		end)

		t.it("auto-balances tracked combatants, alternating teams", function()
			for id = 1, 5 do
				manager:Track(combatant(id))
			end
			t.expect({ manager:GetTeam(1), manager:GetTeam(2), manager:GetTeam(3), manager:GetTeam(4), manager:GetTeam(5) }).toEqual({ 1, 2, 1, 2, 1 })
			t.expect(manager:GetPaintOwnerId(4)).toBe(2)
			t.expect(#changes).toBe(5)
		end)

		t.it("knows nothing about untracked combatants", function()
			t.expect(manager:GetTeam(42)).toBe(0)
			t.expect(manager:GetPaintOwnerId(42)).toBe(0)
			t.expect(manager:AreHostile(42, 43)).toBe(false)
			t.expect(function()
				manager:SetTeam(42, 1)
			end).toThrow("unknown combatant 42")
		end)
	end)

	t.describe("AssignTeams", function()
		t.it("balances humans first, then bots, deterministically by Id", function()
			local list = { combatant(7, "Bot"), combatant(3), combatant(5, "Bot"), combatant(1), combatant(2), combatant(8, "Bot") }
			manager:AssignTeams(list, nil)
			t.expect({ manager:GetTeam(1), manager:GetTeam(2), manager:GetTeam(3) }).toEqual({ 1, 2, 1 })
			t.expect({ manager:GetTeam(5), manager:GetTeam(7), manager:GetTeam(8) }).toEqual({ 2, 1, 2 })
		end)

		t.it("applies explicit UserId -> TeamId assignments first and balances the rest around them", function()
			local list = { combatant(1, "Player", 111), combatant(2, "Player", 222), combatant(3, "Player", 333), combatant(4, "Bot") }
			manager:AssignTeams(list, { [111] = 2, [222] = 2, [999] = 1 })
			t.expect(manager:GetTeam(1)).toBe(2)
			t.expect(manager:GetTeam(2)).toBe(2)
			t.expect(manager:GetTeam(3)).toBe(1)
			t.expect(manager:GetTeam(4)).toBe(1)
		end)

		t.it("ignores assignments to teams that do not exist", function()
			manager:AssignTeams({ combatant(1, "Player", 111) }, { [111] = 5 })
			t.expect(manager:GetTeam(1)).toBe(1)
		end)

		t.it("counts combatants already on teams when balancing a newcomer", function()
			manager:AssignTeams({ combatant(1), combatant(2), combatant(3) }, nil)
			manager:AssignTeams({ combatant(4) }, nil)
			t.expect(manager:GetTeam(4)).toBe(2)
		end)

		-- Chat 28 (handoff 09b §7): the balancer counts only the match roster.
		t.it("balances only among the roster: spectators stacked on one side never skew the teams", function()
			manager:Track(combatant(10))
			manager:Track(combatant(11))
			manager:SetTeam(10, 1)
			manager:SetTeam(11, 1)
			manager:AssignTeams({ combatant(1), combatant(2), combatant(3), combatant(4) }, nil)
			t.expect({ manager:GetTeam(1), manager:GetTeam(2), manager:GetTeam(3), manager:GetTeam(4) }).toEqual({ 1, 2, 1, 2 })
			t.expect({ manager:GetTeam(10), manager:GetTeam(11) }).toEqual({ 1, 1 }) -- spectators untouched
		end)

		t.it("balances a newcomer against the roster it is given: benched quitters and spectators do not count", function()
			local members = { combatant(1), combatant(2), combatant(3), combatant(4) }
			manager:AssignTeams(members, nil, members) -- 1, 3 -> team 1; 2, 4 -> team 2
			manager:Track(combatant(10))
			manager:SetTeam(10, 2) -- a spectator on team 2
			-- Combatant 2 (team 2) quit: still tracked on team 2, no longer in the roster.
			local newcomer = combatant(5)
			manager:AssignTeams({ newcomer }, nil, { members[1], members[3], members[4], newcomer })
			t.expect(manager:GetTeam(5)).toBe(2)
			t.expect(manager:GetTeam(2)).toBe(2) -- the quitter keeps its team
		end)

		t.it("starts every configuration without a roster", function()
			manager:AssignTeams({ combatant(1), combatant(2) }, nil)
			manager:Configure("Teams", 2, nil)
			manager:SetTeam(1, 1) -- lobby stragglers from the last match, both on team 1
			manager:SetTeam(2, 1)
			manager:AssignTeams({ combatant(3), combatant(4) }, nil)
			t.expect({ manager:GetTeam(3), manager:GetTeam(4) }).toEqual({ 1, 2 })
		end)

		t.it("validates its input", function()
			t.expect(function()
				manager:AssignTeams("everyone" :: any, nil)
			end).toThrow("combatants must be an array of Combatants")
			t.expect(function()
				manager:AssignTeams({ { Name = "no id" } :: any }, nil)
			end).toThrow("expected a Combatant")
			t.expect(function()
				manager:AssignTeams({}, nil, "everyone" :: any)
			end).toThrow("roster must be an array of Combatants")
			t.expect(function()
				manager:AssignTeams({}, nil, { { Name = "no id" } :: any })
			end).toThrow("expected a Combatant")
		end)
	end)

	t.describe("free-for-all", function()
		t.it("gives each combatant TeamId 0 and its own paint owner slot and colour", function()
			for id = 1, 3 do
				manager:Track(combatant(id))
			end
			manager:Configure("FreeForAll", 0, nil)
			t.expect({ manager:GetTeam(1), manager:GetTeam(2), manager:GetTeam(3) }).toEqual({ 0, 0, 0 })
			t.expect({ manager:GetPaintOwnerId(1), manager:GetPaintOwnerId(2), manager:GetPaintOwnerId(3) }).toEqual({ 1, 2, 3 })
			local owner2 = manager:GetCombatantByPaintOwner(2)
			t.expect(owner2 and owner2.Id).toBe(2)
			t.expect(manager:GetOwnerColor(2)).toBe(TeamConfig.FreeForAllColors[2])
			local teams = root:FindFirstChild(Keys.Instances.TeamsFolder) :: Instance
			local owners = root:FindFirstChild(Keys.Instances.PaintOwnersFolder) :: Instance
			t.expect(#teams:GetChildren()).toBe(0)
			t.expect(#owners:GetChildren()).toBe(3)
			t.expect((owners:FindFirstChild("3") :: Color3Value).Value).toBe(TeamConfig.FreeForAllColors[3])
		end)

		t.it("never reuses a slot within a configuration (old ink never turns friendly)", function()
			manager:Configure("FreeForAll", 0, nil)
			manager:Track(combatant(1))
			manager:Track(combatant(2))
			manager:Untrack(1)
			manager:Track(combatant(3))
			t.expect(manager:GetPaintOwnerId(3)).toBe(3)
			t.expect(manager:GetCombatantByPaintOwner(1)).toBeNil()
			t.expect(manager:GetInkRelation(3, 1)).toBe("Hostile")
		end)

		t.it("cycles colours when there are more owners than colours", function()
			manager:Configure("FreeForAll", 0, nil)
			local count = #TeamConfig.FreeForAllColors + 1
			for id = 1, count do
				manager:Track(combatant(id))
			end
			t.expect(manager:GetOwnerColor(count)).toBe(TeamConfig.FreeForAllColors[1])
		end)

		t.it("SetTeam only accepts 0 in free-for-all", function()
			manager:Configure("FreeForAll", 0, nil)
			manager:Track(combatant(1))
			manager:SetTeam(1, 0)
			t.expect(manager:GetPaintOwnerId(1)).toBe(1)
			t.expect(function()
				manager:SetTeam(1, 2)
			end).toThrow("free-for-all combatants have TeamId 0")
		end)
	end)

	t.describe("relations", function()
		t.it("AreHostile: enemies on different teams, never self, teammates or the unassigned", function()
			manager:AssignTeams({ combatant(1), combatant(2), combatant(3) }, nil)
			manager:Track(combatant(4))
			manager:SetTeam(4, 0)
			t.expect(manager:AreHostile(1, 2)).toBe(true)
			t.expect(manager:AreHostile(2, 1)).toBe(true)
			t.expect(manager:AreHostile(1, 3)).toBe(false)
			t.expect(manager:AreHostile(1, 1)).toBe(false)
			t.expect(manager:AreHostile(1, 4)).toBe(false)
			t.expect(function()
				manager:AreHostile("1" :: any, 2)
			end).toThrow("a must be an integer")
		end)

		t.it("AreHostile in free-for-all: everyone else is an enemy", function()
			manager:Configure("FreeForAll", 0, nil)
			manager:AssignTeams({ combatant(1), combatant(2), combatant(3) }, nil)
			t.expect(manager:AreHostile(1, 2)).toBe(true)
			t.expect(manager:AreHostile(3, 1)).toBe(true)
			t.expect(manager:AreHostile(2, 2)).toBe(false)
		end)

		t.it("GetInkRelation: 0 is neutral, your owner id is friendly, anything else is hostile", function()
			manager:AssignTeams({ combatant(1), combatant(2) }, nil)
			t.expect(manager:GetInkRelation(1, 0)).toBe("Neutral")
			t.expect(manager:GetInkRelation(1, 1)).toBe("Friendly")
			t.expect(manager:GetInkRelation(1, 2)).toBe("Hostile")
			t.expect(manager:GetInkRelation(2, 2)).toBe("Friendly")
			t.expect(manager:GetInkRelation(1, 200)).toBe("Hostile")
			t.expect(function()
				manager:GetInkRelation(1, 1.5)
			end).toThrow("ownerId must be an integer")
		end)

		t.it("CanDamage: enemies always, teammates only with friendly fire, never yourself", function()
			manager:AssignTeams({ combatant(1), combatant(2), combatant(3) }, nil)
			t.expect(manager:CanDamage(1, 2)).toBe(true)
			t.expect(manager:CanDamage(1, 3)).toBe(false)
			manager:SetFriendlyFire(true)
			t.expect(manager:IsFriendlyFireEnabled()).toBe(true)
			t.expect(manager:CanDamage(1, 3)).toBe(true)
			t.expect(manager:CanDamage(1, 1)).toBe(false)
			t.expect(function()
				manager:SetFriendlyFire("on" :: any)
			end).toThrow("enabled must be a boolean")
		end)
	end)

	t.describe("colours, names and members", function()
		t.it("maps owners to palette colours, neutral and unknown colours", function()
			manager:Configure("Teams", 2, "LimeMagenta")
			local lime = palette("LimeMagenta")
			t.expect(manager:GetOwnerColor(1)).toBe(lime.Colors[1])
			t.expect(manager:GetOwnerColor(2)).toBe(lime.Colors[2])
			t.expect(manager:GetOwnerColor(0)).toBe(TeamConfig.NeutralColor)
			t.expect(manager:GetOwnerColor(9)).toBe(TeamConfig.UnknownOwnerColor)
			t.expect(manager:GetTeamDisplayName(1)).toBe("Lime")
			t.expect(manager:GetTeamDisplayName(0)).toBe("")
		end)

		t.it("lists team members ordered by Id", function()
			manager:AssignTeams({ combatant(5), combatant(1), combatant(3), combatant(2) }, nil)
			local ids = {}
			for _, member in manager:GetTeamMembers(1) do
				table.insert(ids, member.Id)
			end
			t.expect(ids).toEqual({ 1, 3 })
		end)
	end)

	t.describe("changes and replication", function()
		t.it("reports only real changes and SetTeam moves between teams", function()
			local c1 = combatant(1)
			manager:Track(c1)
			table.clear(changes)
			manager:SetTeam(1, 1)
			t.expect(#changes).toBe(0)
			manager:SetTeam(1, 2)
			t.expect(changes).toEqual({ { Id = 1, TeamId = 2, OwnerId = 2 } })
			t.expect(c1.TeamId).toBe(2)
			t.expect(function()
				manager:SetTeam(1, 3)
			end).toThrow("teamId must be 0..2")
		end)

		t.it("reconfiguring rebuilds the replicated folders in place with no stale children", function()
			local teams = root:FindFirstChild(Keys.Instances.TeamsFolder) :: Instance
			local owners = root:FindFirstChild(Keys.Instances.PaintOwnersFolder) :: Instance
			local alphaFolder = teams:FindFirstChild("1")
			local alphaValue = owners:FindFirstChild("1") :: Color3Value
			manager:Configure("Teams", 2, "AquaCherry")
			t.expect(teams:FindFirstChild("1")).toBe(alphaFolder) -- same instance, updated
			t.expect(owners:FindFirstChild("1")).toBe(alphaValue)
			t.expect(alphaValue.Value).toBe(palette("AquaCherry").Colors[1])
			manager:Configure("FreeForAll", 0, nil)
			t.expect(#teams:GetChildren()).toBe(0)
			t.expect(#owners:GetChildren()).toBe(0)
			manager:Configure("Teams", 2, nil)
			t.expect(#teams:GetChildren()).toBe(2)
			t.expect(#owners:GetChildren()).toBe(2)
			t.expect(root:FindFirstChild(Keys.Instances.TeamsFolder)).toBe(teams)
		end)

		t.it("validates configurations", function()
			t.expect(function()
				manager:Configure("Squads" :: any, 2, nil)
			end).toThrow('teamType must be "Teams" or "FreeForAll"')
			t.expect(function()
				manager:Configure("Teams", 3, nil)
			end).toThrow("teamCount must be 2..2 for Teams")
			t.expect(function()
				manager:Configure("FreeForAll", 2, nil)
			end).toThrow("teamCount must be 0 for FreeForAll")
			t.expect(function()
				manager:Configure("Teams", 2, "Rainbow")
			end).toThrow("unknown palette Rainbow")
		end)

		t.it("Destroy removes the replicated folders", function()
			manager:Destroy()
			t.expect(root:FindFirstChild(Keys.Instances.TeamsFolder)).toBeNil()
			t.expect(root:FindFirstChild(Keys.Instances.PaintOwnersFolder)).toBeNil()
		end)
	end)
end
