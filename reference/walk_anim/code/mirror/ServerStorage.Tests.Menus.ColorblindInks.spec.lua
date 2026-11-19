--!strict
-- (Chat 27B) ColorblindInks: the setting (SETTINGS > ACCESSIBILITY) and InkPalette, the client-side
-- remap of the replicated palette (PaintOwners Color3Values + Teams "Color" attributes) that every
-- ink consumer reads. Runs on a scratch root shaped like ReplicatedStorage, so nothing real changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Client = StarterPlayer.StarterPlayerScripts.Client
local InkPalette = require(Client.Rendering.PaintRenderer.InkPalette)
local SettingsLayout = require(Client.Controllers.UIController.Menus.Model.SettingsLayout)

local SUN = TeamConfig.ColorblindPalette.Colors[1]
local SEA = TeamConfig.ColorblindPalette.Colors[2]
local TANGERINE = Color3.fromHex("#ff8a14")
local COBALT = Color3.fromHex("#2f5bff")
local MINT = Color3.fromHex("#18d48c")

type World = {
	Root: Folder,
	Owners: Folder,
	Teams: Folder,
	Combatants: Folder,
	Player: Folder, -- stands in for the local Player (CombatantId attribute)
	Record: Folder,
}

local function close(a: Color3?, b: Color3): boolean
	if a == nil then
		return false
	end
	return math.abs(a.R - b.R) < 1e-3 and math.abs(a.G - b.G) < 1e-3 and math.abs(a.B - b.B) < 1e-3
end

local function world(localOwner: number?): World
	local root = Instance.new("Folder")
	root.Name = "InkPaletteSpecRoot"
	local owners = Instance.new("Folder")
	owners.Name = Keys.Instances.PaintOwnersFolder
	owners.Parent = root
	for id, color in { TANGERINE, COBALT } do
		local value = Instance.new("Color3Value")
		value.Name = tostring(id)
		value.Value = color
		value.Parent = owners
	end
	local teams = Instance.new("Folder")
	teams.Name = Keys.Instances.TeamsFolder
	teams.Parent = root
	for id, color in { TANGERINE, COBALT } do
		local team = Instance.new("Folder")
		team.Name = tostring(id)
		team:SetAttribute(Keys.TeamAttributes.Color, color)
		team:SetAttribute(Keys.TeamAttributes.DisplayName, if id == 1 then "Tangerine" else "Cobalt")
		team.Parent = teams
	end
	local combatants = Instance.new("Folder")
	combatants.Name = Keys.Instances.CombatantsFolder
	combatants.Parent = root
	local record = Instance.new("Folder")
	record.Name = "7"
	record:SetAttribute(Keys.CombatantAttributes.PaintOwnerId, localOwner or 0)
	record.Parent = combatants
	local player = Instance.new("Folder")
	player.Name = "LocalPlayerStandIn"
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 7)
	return { Root = root, Owners = owners, Teams = teams, Combatants = combatants, Player = player, Record = record }
end

local function owner(w: World, id: number): Color3Value
	return w.Owners:FindFirstChild(tostring(id)) :: Color3Value
end

local function teamColor(w: World, id: number): Color3?
	local team = w.Teams:FindFirstChild(tostring(id))
	return if team ~= nil then team:GetAttribute(Keys.TeamAttributes.Color) :: Color3? else nil
end

local function destroy(w: World)
	w.Root:Destroy()
	w.Player:Destroy()
end

return function(t: TestKit.Context)
	t.describe("ColorblindInks setting", function()
		t.it("is an ACCESSIBILITY toggle, off by default", function()
			local field = SettingsConfig.Fields.ColorblindInks
			t.expect(field.Kind).toBe("boolean")
			t.expect(field.Default).toBe(false)
			local row = SettingsLayout.findRow("ColorblindInks") :: SettingsLayout.Row
			t.expect(row).never.toBeNil()
			t.expect(row.Kind).toBe("Toggle")
			local accessibility = SettingsLayout.Groups[5]
			local found = false
			for _, candidate in accessibility.Rows do
				found = found or candidate.Key == "ColorblindInks"
			end
			t.expect(found).toBe(true)
		end)

		t.it("maps your ink to Sun and every other owner to Sea (spectators: odd / even)", function()
			t.expect(InkPalette.colorFor(2, 2)).toBe(SUN)
			t.expect(InkPalette.colorFor(1, 2)).toBe(SEA)
			t.expect(InkPalette.colorFor(5, 2)).toBe(SEA) -- free-for-all rivals
			t.expect(InkPalette.colorFor(1, nil)).toBe(SUN)
			t.expect(InkPalette.colorFor(2, nil)).toBe(SEA)
			t.expect(InkPalette.colorFor(3, 0)).toBe(SUN)
			t.expect(InkPalette.colorFor(0, 1)).toBeNil() -- neutral is never remapped
		end)
	end)

	t.describe("InkPalette", function()
		t.it("leaves the palette alone while off", function()
			local w = world(2)
			local palette = InkPalette.new({ Root = w.Root, Player = w.Player, Enabled = false })
			t.expect(owner(w, 1).Value).toBe(TANGERINE)
			t.expect(teamColor(w, 2)).toBe(COBALT)
			t.expect(palette:GetStats().Owners).toBe(2)
			t.expect(palette:GetStats().Teams).toBe(2)
			t.expect(palette:GetStats().LocalOwner).toBe(2)
			palette:Destroy()
			destroy(w)
		end)

		t.it("remaps owners and team colours live, then restores the server's colours", function()
			local w = world(2)
			local changes = 0
			local palette = InkPalette.new({
				Root = w.Root,
				Player = w.Player,
				Enabled = false,
				OnChanged = function()
					changes += 1
				end,
			})
			palette:SetEnabled(true)
			t.expect(close(owner(w, 2).Value, SUN)).toBe(true) -- mine
			t.expect(close(owner(w, 1).Value, SEA)).toBe(true)
			t.expect(close(teamColor(w, 2), SUN)).toBe(true)
			t.expect(close(teamColor(w, 1), SEA)).toBe(true)
			t.expect(changes).toBeGreaterThan(0)
			t.expect(palette:GetServerColor(owner(w, 1))).toBe(TANGERINE)
			palette:SetEnabled(false)
			t.expect(owner(w, 1).Value).toBe(TANGERINE)
			t.expect(owner(w, 2).Value).toBe(COBALT)
			t.expect(teamColor(w, 1)).toBe(TANGERINE)
			t.expect(teamColor(w, 2)).toBe(COBALT)
			palette:Destroy()
			destroy(w)
		end)

		t.it("follows server palette changes, new owners and a team switch while on", function()
			local w = world(1)
			local palette = InkPalette.new({ Root = w.Root, Player = w.Player, Enabled = true })
			t.expect(close(owner(w, 1).Value, SUN)).toBe(true)
			-- The server replicates a new match palette: recorded and remapped again.
			owner(w, 2).Value = MINT
			task.wait()
			t.expect(close(owner(w, 2).Value, SEA)).toBe(true)
			t.expect(palette:GetServerColor(owner(w, 2))).toBe(MINT)
			-- A free-for-all owner slot appears.
			local third = Instance.new("Color3Value")
			third.Name = "3"
			third.Value = MINT
			third.Parent = w.Owners
			task.wait()
			t.expect(close(third.Value, SEA)).toBe(true)
			-- The local combatant moves to team 2: mine and theirs swap.
			w.Record:SetAttribute(Keys.CombatantAttributes.PaintOwnerId, 2)
			task.wait()
			t.expect(close(owner(w, 2).Value, SUN)).toBe(true)
			t.expect(close(owner(w, 1).Value, SEA)).toBe(true)
			-- Off: every server colour comes back, including the one that changed meanwhile.
			palette:SetEnabled(false)
			t.expect(owner(w, 2).Value).toBe(MINT)
			t.expect(owner(w, 1).Value).toBe(TANGERINE)
			t.expect(third.Value).toBe(MINT)
			palette:Destroy()
			destroy(w)
		end)

		t.it("Destroy restores what it overrode", function()
			local w = world(1)
			local palette = InkPalette.new({ Root = w.Root, Player = w.Player, Enabled = true })
			t.expect(close(owner(w, 2).Value, SEA)).toBe(true)
			palette:Destroy()
			t.expect(owner(w, 2).Value).toBe(COBALT)
			t.expect(teamColor(w, 1)).toBe(TANGERINE)
			destroy(w)
		end)
	end)
end
