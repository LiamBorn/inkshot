-- Runs the NEW ShotVfx.spec against the NEW ShotVfxConfig / ShotVfx from temporary copies (Workspace.MuzzleStaged,
-- not Archivable), so nothing live changes before the push. Sources come from server.py (<work>/new).
local PORT = 8861
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local old = workspace:FindFirstChild("MuzzleStaged")
if old then
	old:Destroy()
end
local staged = Instance.new("Folder")
staged.Name = "MuzzleStaged"
staged.Archivable = false
staged.Parent = workspace

local function stage(file: string, name: string, patches: { { string } }): ModuleScript
	local source = Http:GetAsync(("http://127.0.0.1:%d/%s.lua"):format(PORT, file), true)
	for _, pair in patches do
		local a, b = pair[1], pair[2]
		local at = string.find(source, a, 1, true)
		assert(at ~= nil, file .. ": staging anchor missing: " .. a)
		source = string.sub(source, 1, at - 1) .. b .. string.sub(source, at + #a)
	end
	local module = Instance.new("ModuleScript")
	module.Name = name
	module.Parent = staged
	SES:UpdateSourceAsync(module, function()
		return source
	end)
	return module
end

stage("ShotVfxConfig", "ShotVfxConfig", {
	{ "require(script.Parent.Parent.Core.Immutable)", "require(game:GetService(\"ReplicatedStorage\").Shared.Core.Immutable)" },
})
stage("ShotVfx", "ShotVfx", { { "require(ReplicatedStorage.Shared.Config.ShotVfxConfig)", "require(script.Parent.ShotVfxConfig)" } })
stage("ShotVfxSpec", "ShotVfx.spec", {
	{ "require(ReplicatedStorage.Shared.Config.ShotVfxConfig)", "require(script.Parent.ShotVfxConfig)" },
	{ "require(script.Parent.Parent.Parent.DevTools.TestKit)", "require(game:GetService(\"ServerStorage\").DevTools.TestKit)" },
	{ "require(StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx)", "require(script.Parent.ShotVfx)" },
})

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local result = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Roots = { staged } })
staged:Destroy()
local first = string.match(result.Report or "", "^[^\n]*") or "?"
local failures = {}
for index, failure in result.Failures or {} do
	if index > 12 then
		break
	end
	table.insert(failures, typeof(failure) == "table" and (tostring(failure.Name or failure.Test) .. ": " .. tostring(failure.Message or failure.Error)) or tostring(failure))
end
return first .. "\n" .. table.concat(failures, "\n")
