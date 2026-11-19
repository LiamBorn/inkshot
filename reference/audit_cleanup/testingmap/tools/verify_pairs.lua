-- testingmap round 4, the lead's conditions 1 + 2 + 3 (READ ONLY; Edit, under .studio_lock, in task.spawn):
--   1. each parked copy (ServerStorage.AuditRollback.TestingMap) vs its twin in TestingMap.Geometry: EVERY readable
--      property (ReflectionService when available, else a long curated list, exact %.17g values), attributes, tags,
--      and every child (class, name, all properties, attributes, tags, grandchildren), recursively;
--   2. the full description of each copy for before.json, compact: the properties all 6 copies share ("Common") once,
--      then each copy's own values, attributes, tags and children ("PerCopy");
--   3. every script's GetTagged / GetInstanceAddedSignal / GetInstanceRemovedSignal call, grouped by its argument;
--      the full line for any argument that names paint / surfaces or is a bare variable (could be any tag).
-- Result: JSON in the non-Archivable StringValue ServerStorage.DevTools.TestingMapVerify (read it in a later call).
local SS = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local holder = SS.DevTools:FindFirstChild("TestingMapVerify")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapVerify"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
holder.Value = "RUNNING"

-- the 6 moved copies (after-state positions, rollback.lua's ENTRIES)
local IDS = {
	{ "D1", Vector3.new(-592.7822265625, 132.89918518066406, 30.176315307617188) },
	{ "D2", Vector3.new(-583.8074340820312, 126.91600036621094, 30.176315307617188) },
	{ "D3", Vector3.new(-601.7570190429688, 126.91600036621094, 30.176315307617188) },
	{ "D4", Vector3.new(-568.8494262695312, 141.8739776611328, 30.176315307617188) },
	{ "D5", Vector3.new(-586.7990112304688, 165.80674743652344, 30.176315307617188) },
	{ "D6", Vector3.new(-473.11834716796875, 149.3529815673828, -179.23550415039062) },
}

local CURATED = {
	"Name", "Archivable", "Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "CollisionGroup", "Color",
	"BrickColor", "CustomPhysicalProperties", "EnableFluidForces", "Locked", "Massless", "Material", "MaterialVariant",
	"Reflectance", "RootPriority", "Transparency", "Shape", "Size", "CFrame", "PivotOffset", "AssemblyLinearVelocity",
	"AssemblyAngularVelocity", "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface",
	"RightSurface", "AudioCanCollide", "Mass", "AssemblyMass", "ResizeIncrement", "ResizeableFaces",
	-- Texture / Decal / SurfaceAppearance / attachments
	"Face", "Texture", "TextureContent", "ColorMapContent", "Color3", "ZIndex", "StudsPerTileU", "StudsPerTileV",
	"OffsetStudsU", "OffsetStudsV", "Enabled", "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap", "AlphaMode",
	"Visible", "Value",
}
local SKIP = { Parent = true, UniqueId = true, HistoryId = true, ClassName = true }

local reflection
do
	local ok, service = pcall(function()
		return game:GetService("ReflectionService")
	end)
	if ok then
		reflection = service
	end
end
local propCache = {}
local function propNames(className: string): ({ string }, string)
	if propCache[className] then
		return propCache[className][1], propCache[className][2]
	end
	local names, source = nil, "curated"
	if reflection then
		local ok, list = pcall(function()
			return reflection:GetPropertiesOfClass(className)
		end)
		if ok and type(list) == "table" and #list > 0 then
			names = {}
			for _, p in list do
				local name = if type(p) == "string" then p elseif type(p) == "table" then p.Name else nil
				if type(name) == "string" then
					table.insert(names, name)
				end
			end
			source = "reflection"
		end
	end
	names = names or CURATED
	propCache[className] = { names, source }
	return names, source
end

local function enc(v: any, self: Instance): string
	local t = typeof(v)
	if t == "number" then
		return string.format("%.17g", v)
	elseif t == "CFrame" then
		local c = { v:GetComponents() }
		for i, x in c do
			c[i] = string.format("%.17g", x)
		end
		return "CFrame(" .. table.concat(c, ",") .. ")"
	elseif t == "Vector3" then
		return string.format("Vector3(%.17g,%.17g,%.17g)", v.X, v.Y, v.Z)
	elseif t == "Color3" then
		return string.format("Color3(%.17g,%.17g,%.17g)", v.R, v.G, v.B)
	elseif t == "Instance" then
		return if v == self then "Instance(self)" else "Instance(" .. v:GetFullName() .. ")"
	elseif t == "nil" then
		return "nil"
	elseif t == "string" then
		return v
	end
	return t .. "(" .. tostring(v) .. ")"
end

local function props(inst: Instance): ({ [string]: string }, string)
	local names, source = propNames(inst.ClassName)
	local out = {}
	for _, name in names do
		if not SKIP[name] then
			local ok, value = pcall(function()
				return (inst :: any)[name]
			end)
			if ok then
				out[name] = enc(value, inst)
			end
		end
	end
	return out, source
end

local function attrs(inst: Instance): { [string]: string }
	local out = {}
	for k, v in inst:GetAttributes() do
		out[k] = typeof(v) .. ":" .. enc(v, inst)
	end
	return out
end

local function tags(inst: Instance): { string }
	local t = inst:GetTags()
	table.sort(t)
	return t
end

local function childKey(c: Instance): string
	local face = ""
	pcall(function()
		face = tostring((c :: any).Face)
	end)
	return c.ClassName .. "|" .. c.Name .. "|" .. face
end

-- full description (properties, attributes, tags, children recursively)
local function describe(inst: Instance)
	local p, source = props(inst)
	local kids = {}
	for _, c in inst:GetChildren() do
		table.insert(kids, describe(c))
	end
	table.sort(kids, function(a, b)
		return a.Key < b.Key
	end)
	return { Key = childKey(inst), Class = inst.ClassName, Props = p, PropSource = source, Attributes = attrs(inst), Tags = tags(inst), Children = kids }
end

local function countProps(d): number
	local n = 0
	for _ in d.Props do
		n += 1
	end
	for _, c in d.Children do
		n += countProps(c)
	end
	return n
end

-- differences between two descriptions (Instance(self) refs compare equal by construction)
local function diff(a, b, path: string, out: { string })
	if a.Class ~= b.Class then
		table.insert(out, path .. " class " .. a.Class .. " vs " .. b.Class)
		return
	end
	for k, v in a.Props do
		if b.Props[k] ~= v then
			table.insert(out, path .. "." .. k .. ": " .. v .. " vs " .. tostring(b.Props[k]))
		end
	end
	for k, v in b.Props do
		if a.Props[k] == nil then
			table.insert(out, path .. "." .. k .. ": (missing) vs " .. v)
		end
	end
	for k, v in a.Attributes do
		if b.Attributes[k] ~= v then
			table.insert(out, path .. " attribute " .. k .. ": " .. v .. " vs " .. tostring(b.Attributes[k]))
		end
	end
	for k, v in b.Attributes do
		if a.Attributes[k] == nil then
			table.insert(out, path .. " attribute " .. k .. ": (missing) vs " .. v)
		end
	end
	if table.concat(a.Tags, ",") ~= table.concat(b.Tags, ",") then
		table.insert(out, path .. " tags " .. table.concat(a.Tags, ",") .. " vs " .. table.concat(b.Tags, ","))
	end
	if #a.Children ~= #b.Children then
		table.insert(out, string.format("%s children %d vs %d", path, #a.Children, #b.Children))
		return
	end
	for i, ca in a.Children do
		diff(ca, b.Children[i], path .. "/" .. ca.Key, out)
	end
end

task.spawn(function()
	local result = {}
	local ok, err = pcall(function()
		local park = SS.AuditRollback.TestingMap
		local geo = SS.Maps.TestingMap.Geometry
		result.ParkChildren = #park:GetChildren()
		result.GeometryChildren = #geo:GetChildren()
		result.ParkArchivable = park.Archivable
		result.Pairs = {}
		local descs = {}
		for _, copy in park:GetChildren() do
			local id = "?"
			if copy:IsA("BasePart") then
				for _, e in IDS do
					if (copy.Position - e[2]).Magnitude < 0.01 then
						id = e[1]
					end
				end
			end
			local entry = { Id = id, Class = copy.ClassName }
			local twins = {}
			if copy:IsA("BasePart") then
				for _, c in geo:GetChildren() do
					if c.ClassName == copy.ClassName and (c.Position - copy.Position).Magnitude < 1e-3 and (c.Size - copy.Size).Magnitude < 1e-3 then
						table.insert(twins, c)
					end
				end
			end
			entry.Twins = #twins
			local da = describe(copy)
			descs[id] = da
			entry.PropSource = da.PropSource
			entry.PropsCompared = countProps(da)
			entry.Children = #da.Children
			if #twins == 1 then
				local d = {}
				diff(da, describe(twins[1]), id, d)
				entry.Differences = d
				entry.TwinIndex = table.find(geo:GetChildren(), twins[1])
			end
			table.insert(result.Pairs, entry)
			task.wait()
		end
		-- condition 2: compact full description of the 6 copies
		local common
		for _, d in descs do
			if common == nil then
				common = table.clone(d.Props)
			else
				for k, v in common do
					if d.Props[k] ~= v then
						common[k] = nil
					end
				end
			end
		end
		common = common or {}
		local perCopy = {}
		for id, d in descs do
			local own = {}
			for k, v in d.Props do
				if common[k] == nil then
					own[k] = v
				end
			end
			perCopy[id] = { Own = own, Attributes = d.Attributes, Tags = d.Tags, Children = d.Children }
		end
		result.Common = common
		result.PerCopy = perCopy

		-- condition 3: who finds tagged instances how (grouped by call + argument)
		local FNS = { "GetTagged", "GetInstanceAddedSignal", "GetInstanceRemovedSignal" }
		local byKey, order, detail = {}, {}, {}
		local scanned, hitLines = 0, 0
		local function wantDetail(arg: string): boolean
			local a = string.lower(arg)
			return string.find(a, "paint", 1, true) ~= nil or string.find(a, "surface", 1, true) ~= nil or string.find(arg, "[%.\"'%[]") == nil
		end
		local roots = {}
		for _, name in { "ServerScriptService", "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui", "StarterPack", "ServerStorage", "Workspace", "Lighting", "Teams", "SoundService" } do
			local okS, svc = pcall(function()
				return game:GetService(name)
			end)
			if okS and svc then
				table.insert(roots, svc)
			end
		end
		for _, root in roots do
			for _, d in root:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					scanned += 1
					local okSrc, src = pcall(function()
						return (d :: any).Source
					end)
					if okSrc and type(src) == "string" and (string.find(src, "GetTagged", 1, true) or string.find(src, "GetInstanceAddedSignal", 1, true) or string.find(src, "GetInstanceRemovedSignal", 1, true)) then
						local n = 0
						for line in string.gmatch(src .. "\n", "([^\n]*)\n") do
							n += 1
							local any = false
							for _, fn in FNS do
								if string.find(line, fn, 1, true) then
									any = true
								end
							end
							if any then
								hitLines += 1
								local loc = d:GetFullName() .. ":" .. n
								local text = string.sub((string.gsub(line, "^%s+", "")), 1, 170)
								local parsed, detailed = false, false
								for _, fn in FNS do
									for arg in string.gmatch(line, fn .. "%s*%(%s*([^%)]*)%)") do
										parsed = true
										local key = fn .. "(" .. arg .. ")"
										local e = byKey[key]
										if e == nil then
											e = { Key = key, Count = 0, First = loc }
											byKey[key] = e
											table.insert(order, key)
										end
										e.Count += 1
										if wantDetail(arg) then
											detailed = true
										end
									end
								end
								if not parsed then
									local key = "(no argument on the line)"
									local e = byKey[key]
									if e == nil then
										e = { Key = key, Count = 0, First = loc }
										byKey[key] = e
										table.insert(order, key)
									end
									e.Count += 1
									detailed = true
								end
								if detailed then
									table.insert(detail, loc .. ": " .. text)
								end
							end
						end
					end
					if scanned % 40 == 0 then
						task.wait()
					end
				end
			end
		end
		table.sort(order)
		local groups = {}
		for _, key in order do
			local e = byKey[key]
			table.insert(groups, string.format("%dx %s  first %s", e.Count, e.Key, e.First))
		end
		result.Scan = { Scanned = scanned, HitLines = hitLines, Groups = groups, Detail = detail }
	end)
	result.Ok = ok
	result.Error = if ok then nil else tostring(err)
	holder.Value = HttpService:JSONEncode(result)
end)
return "started"
