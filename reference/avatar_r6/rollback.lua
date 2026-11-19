-- Avatar R6 rollback (2026-11-08). Paste into the Studio command bar in Edit mode.
--
-- The quick rollback is one line: in ReplicatedStorage.Shared.Config.AvatarConfig set Rig.Enabled = false.
-- Everyone goes back to R15 (the look before 2026-11-08) and the AVATAR TYPE row disappears.
--
-- This script is the full rollback: it restores every edited script from ServerStorage.AvatarR6_Rollback
-- and removes the new modules and the spec.

local ServerStorage = game:GetService("ServerStorage")
local folder = ServerStorage:FindFirstChild("AvatarR6_Rollback")
assert(folder, "ServerStorage.AvatarR6_Rollback is missing")

local function resolve(path)
	local node = game
	for name in string.gmatch(path, "[^.]+") do
		if node == game and name == game.Name then
			continue
		end
		node = node:FindFirstChild(name)
		assert(node, "missing " .. path)
	end
	return node
end

for _, copy in folder:GetChildren() do
	local target = resolve(copy:GetAttribute("Path"))
	target.Source = copy.Source
	print("restored", target:GetFullName())
end

local choice = game.ReplicatedStorage.Shared.Characters:FindFirstChild("RigChoice")
if choice then
	choice:Destroy()
end
local spec = ServerStorage.Tests.Avatars:FindFirstChild("AvatarRigR6.spec")
if spec then
	spec:Destroy()
end
print("Avatar R6 rolled back. Two spec list edits stay (SettingsFinal.spec, InputCamera/Settings.spec): remove AvatarRig from them.")
