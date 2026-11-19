-- Loads build/feed/code/*.lua into the ServerStorage.FeedSandbox_tmp copy of Client (not the live scripts).
local Http = game:GetService("HttpService")
local box = game.ServerStorage:FindFirstChild("FeedSandbox_tmp")
assert(box, "no sandbox")
local client = box:FindFirstChild("Client")
local mh = client.Controllers.UIController.MatchHud
local gs = mh.Screens.GameplayScreen
local function fetch(name)
	return Http:GetAsync("http://127.0.0.1:8869/code/" .. name .. "?t=" .. os.clock(), true)
end
local out = {}
local function put(parent, name, file)
	local src = fetch(file)
	local inst = parent:FindFirstChild(name)
	if inst == nil then
		inst = Instance.new("ModuleScript")
		inst.Name = name
		inst.Parent = parent
	end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return src
	end)
	local fn, err = loadstring(src)
	table.insert(out, name .. " " .. #src .. (if fn then " ok" else (" ERR " .. tostring(err))))
end
put(mh.Screens, "GameplayScreen", "GameplayScreen.lua")
put(gs, "StripFeed", "StripFeed.lua")
put(mh.Models, "FeedModel", "FeedModel.lua")
put(mh.Parent, "MatchHud", "MatchHud.lua")
return table.concat(out, "\n")
