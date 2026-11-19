-- Walk anim polish push (2026-10-11). loadstring(GetAsync(".../push.lua"))(mode): mode "dry" checks everything and
-- changes nothing; "apply" pushes. For each manifest entry: the served file must match its checksum and compile;
-- an existing script's live source must still be the mirrored "before" (never overwrite a peer's edit); a new
-- script must not exist yet. Specs (ServerStorage.Tests) are only updated, never created here.
local mode = ...
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:8851/"

local function ck(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function resolve(segments: { string }): Instance?
	local current: Instance? = game
	for _, name in segments do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "manifest.json", true))
local plan, problems = {}, {}
for _, item in manifest do
	local src = HS:GetAsync(BASE .. item.File, true)
	if #src ~= item.Len or ck(src) ~= item.New then
		table.insert(problems, item.Name .. ": download mismatch")
		continue
	end
	local fn, err = loadstring(src)
	if not fn then
		table.insert(problems, item.Name .. ": compile " .. tostring(err))
		continue
	end
	local parent = resolve(item.Parent)
	if parent == nil then
		table.insert(problems, item.Name .. ": parent missing")
		continue
	end
	local existing = parent:FindFirstChild(item.Name)
	if item.Create then
		if existing ~= nil then
			table.insert(problems, item.Name .. ": already exists")
			continue
		end
	else
		if existing == nil or not existing:IsA("LuaSourceContainer") then
			table.insert(problems, item.Name .. ": script missing")
			continue
		end
		local live = (existing :: any).Source
		if ck(live) ~= item.Before then
			table.insert(problems, string.format("%s: live source changed (%d, expected %d)", item.Name, ck(live), item.Before))
			continue
		end
	end
	table.insert(plan, { Item = item, Parent = parent, Existing = existing, Source = src })
end
if #problems > 0 or mode ~= "apply" then
	return string.format("%s: %d ok, problems: %s", tostring(mode), #plan, if #problems > 0 then table.concat(problems, " | ") else "none")
end

local done = {}
for _, step in plan do
	local script = step.Existing
	if script == nil then
		local module = Instance.new("ModuleScript")
		module.Name = step.Item.Name
		module.Parent = step.Parent
		script = module
	end
	SES:UpdateSourceAsync(script, function()
		return step.Source
	end)
	local after = ck((script :: any).Source)
	table.insert(done, string.format("%s=%d%s", step.Item.Name, after, if after == step.Item.New then "" else " MISMATCH"))
end
return "applied: " .. table.concat(done, ", ")
