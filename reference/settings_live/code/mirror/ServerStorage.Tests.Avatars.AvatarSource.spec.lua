--!strict
-- Tests for CharacterVisualController/AvatarSource (Chat 18B): which template a combatant's kid
-- form uses (own -> Default -> none), completeness of replicated templates, change notifications.
-- Plain folders and models, Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AvatarSource = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.AvatarSource)

local ATTR = RigContract.TemplateAttributes

-- Lets deferred events (Workspace.SignalBehavior) run before checking notifications.
local function flush()
	task.wait()
end

local function template(name: string, parts: number, announced: number?, ready: boolean?, userId: number?): Model
	local model = Instance.new("Model")
	model.Name = name
	for index = 1, parts do
		local part = Instance.new("Part")
		part.Name = "P" .. index
		part.Parent = model
	end
	model:SetAttribute(ATTR.PartCount, announced or parts)
	model:SetAttribute(ATTR.UserId, userId or 0)
	if ready ~= false then
		model:SetAttribute(ATTR.Ready, true)
	end
	return model
end

return function(t: TestKit.Context)
	t.describe("AvatarSource", function()
		local root: Folder
		local source: AvatarSource.AvatarSource
		local changes: { string }
		t.beforeEach(function()
			root = Instance.new("Folder")
			source = AvatarSource.new(root)
			changes = {}
			source.Changed:Connect(function(name: string)
				table.insert(changes, name)
			end)
		end)
		t.afterEach(function()
			source:Destroy()
			root:Destroy()
		end)

		t.it("has nothing before the Avatars folder replicates, then follows it", function()
			local template0, selection0 = source:Get(5)
			t.expect(template0).toBeNil()
			t.expect(selection0).toBe("None")
			local folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			template(RigContract.DefaultTemplateName, 2).Parent = folder
			folder.Parent = root
			local found, selection = source:Get(5)
			t.expect(found).toBe(folder:FindFirstChild(RigContract.DefaultTemplateName))
			t.expect(selection).toBe("Default")
			flush()
			t.expect(changes).toContain(RigContract.DefaultTemplateName)
			t.expect(source:GetFolder()).toBe(folder)
		end)

		t.it("prefers the combatant's own complete template and falls back to Default", function()
			local folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			folder.Parent = root
			local default = template(RigContract.DefaultTemplateName, 2)
			default.Parent = folder
			local own = template("5", 3, nil, false)
			own.Parent = folder
			local found, selection = source:Get(5)
			t.expect(found).toBe(default) -- not Ready yet
			t.expect(selection).toBe("Default")
			own:SetAttribute(ATTR.Ready, true)
			flush()
			t.expect(changes).toContain("5")
			found, selection = source:Get(5)
			t.expect(found).toBe(own)
			t.expect(selection).toBe("Own")
			-- another combatant without a template still gets Default
			found, selection = source:Get(6)
			t.expect(found).toBe(default)
			t.expect(selection).toBe("Default")
			-- removal falls back and notifies
			table.clear(changes)
			own:Destroy()
			flush()
			t.expect(changes).toContain("5")
			found, selection = source:Get(5)
			t.expect(found).toBe(default)
		end)

		t.it("waits until every announced part of a template has replicated", function()
			local folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			folder.Parent = root
			local partial = template("7", 2, 3) -- Ready, but 1 of 3 parts still missing
			partial.Parent = folder
			local found, selection = source:Get(7)
			t.expect(found).toBeNil()
			t.expect(selection).toBe("None")
			t.expect(AvatarSource.isComplete(partial)).toBe(false)
			local late = Instance.new("Part")
			late.Parent = partial
			flush()
			t.expect(changes).toContain("7")
			found, selection = source:Get(7)
			t.expect(found).toBe(partial)
			t.expect(selection).toBe("Own")
		end)

		t.it("reports template instances: ready (prebuilt looks too) and gone; a rename fires neither (Chat 48)", function()
			local ready: { Instance } = {}
			local gone: { Instance } = {}
			source.TemplateReady:Connect(function(template: Instance)
				table.insert(ready, template)
			end)
			source.TemplateGone:Connect(function(template: Instance)
				table.insert(gone, template)
			end)
			local folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			folder.Parent = root
			local staged = template("Staged3", 2)
			staged.Parent = folder
			local partial = template("Staged4", 1, 2) -- still replicating
			partial.Parent = folder
			flush()
			t.expect(ready).toEqual({ staged })
			t.expect(changes).toContain("Staged3") -- Changed still names it (the controller ignores names)
			-- a bot takes the prebuilt look: the same instance renamed to its CombatantId
			table.clear(changes)
			staged.Name = "42"
			flush()
			t.expect(#ready).toBe(1)
			t.expect(#gone).toBe(0)
			t.expect(changes).toEqual({})
			local found, selection = source:Get(42)
			t.expect(found).toBe(staged)
			t.expect(selection).toBe("Own")
			-- the late part completes the other one
			local late = Instance.new("Part")
			late.Parent = partial
			flush()
			t.expect(ready[2]).toBe(partial)
			-- leaving the folder (complete or not) reports the instance
			staged:Destroy()
			flush()
			t.expect(gone).toEqual({ staged })
			local unfinished = template("Staged5", 1, 3)
			unfinished.Parent = folder
			flush()
			unfinished.Parent = nil
			flush()
			t.expect(gone[2]).toBe(unfinished)
			t.expect(#ready).toBe(2) -- the unfinished one was never ready
		end)

		t.it("finds a template by UserId (display puppets)", function()
			local folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			folder.Parent = root
			local mine = template("3", 1, nil, true, 2353469988)
			mine.Parent = folder
			template("4", 1, nil, true, 77).Parent = folder
			t.expect(source:FindByUserId(2353469988)).toBe(mine)
			t.expect(source:FindByUserId(12345)).toBeNil()
			t.expect(source:FindByUserId(0)).toBeNil()
		end)
	end)
end
