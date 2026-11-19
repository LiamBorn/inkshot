-- C3 installer (copy of B1's; port 8866) (run via execute_luau with loadstring(HttpService:GetAsync(".../install.lua"))()(files, expected)).
-- files = { { parentPath, name, className, url } }; expected = { [fullName] = checksum } guards (nil = must not exist or any)
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function checksum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path, create)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		local child = node:FindFirstChild(part)
		if child == nil then
			if not create then
				return nil
			end
			child = Instance.new("Folder")
			child.Name = part
			child.Parent = node
		end
		node = child
	end
	return node
end
return function(files, expected, base)
	local out = {}
	for _, f in files do
		local parentPath, name, className, url = f[1], f[2], f[3], f[4]
		local parent = resolve(parentPath, true)
		local existing = parent:FindFirstChild(name)
		local full = parentPath .. "." .. name
		local src = Http:GetAsync(base .. url .. "?n=" .. tostring(os.clock()), true)
		if existing then
			local before = checksum(existing.Source)
			local want = expected and expected[full]
			if want ~= nil and want ~= before then
				table.insert(out, "SKIP (changed by someone else) " .. full .. " live=" .. before .. " expected=" .. tostring(want))
				continue
			end
			if existing.Source == src then
				table.insert(out, "same " .. full .. " " .. before)
				continue
			end
			SES:UpdateSourceAsync(existing, function()
				return src
			end)
			table.insert(out, "updated " .. full .. " " .. before .. " -> " .. checksum(existing.Source))
		else
			local m = Instance.new(className)
			m.Name = name
			m.Parent = parent
			SES:UpdateSourceAsync(m, function()
				return src
			end)
			table.insert(out, "created " .. full .. " " .. checksum(m.Source))
		end
	end
	return table.concat(out, "\n")
end
