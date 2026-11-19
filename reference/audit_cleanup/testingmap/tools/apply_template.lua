-- TestingMap round 4 APPLY (session "testingmap", 2026-11-13). Edit mode, under .studio_lock. All or none:
--   1. every planned part must hold exactly its before.json values (CFrame, Size, tags) and the spec its before
--      checksum, with the ratchet hunk found once and the new source compiling to the expected checksum;
--   2. the 21 part changes are made, each checked against after.json; any mismatch puts every part back;
--   3. the spec's ratchet hunk is swapped (ScriptEditorService), checked by checksum.
--@@LIB@@
--@@ENTRIES@@
local SS = game:GetService("ServerStorage")
local map = SS.Maps.TestingMap
local geo = map.Geometry
local EPS = 1e-4
local SPEC_BEFORE, SPEC_AFTER = 4270595210, 1608043993
local SPEC_OLD = [==[--@@SPEC_OLD@@]==]
local SPEC_NEW = [==[--@@SPEC_NEW@@]==]

local function sameCF(cf: CFrame, t): boolean
	local c = { cf:GetComponents() }
	for i = 1, 12 do
		if math.abs(c[i] - t[i]) > EPS then
			return false
		end
	end
	return true
end
local function sameV(v: Vector3, t): boolean
	return math.abs(v.X - t[1]) <= EPS and math.abs(v.Y - t[2]) <= EPS and math.abs(v.Z - t[3]) <= EPS
end
local function sameTags(p: Instance, list): boolean
	local have = p:GetTags()
	if #have ~= #list then
		return false
	end
	for _, tag in list do
		if not p:HasTag(tag) then
			return false
		end
	end
	return true
end
local function cks(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

-- 1. preconditions
local problems = {}
assert(#ENTRIES == #L.PLAN, "plan / entries length")
local targets = {}
for i, step in L.PLAN do
	local e = ENTRIES[i]
	assert(e.Id == step.Id, "plan order " .. step.Id .. " vs " .. e.Id)
	local ok, err = pcall(function()
		local part, upper
		if step.Kind == "cylinder" then
			local found = {}
			for _, child in geo:GetChildren() do
				if child:IsA("Part") and child.Shape == Enum.PartType.Cylinder and child:HasTag(L.TAG_PAINT) then
					table.insert(found, child)
				end
			end
			assert(#found == 1, "cylinder count " .. #found)
			part = found[1]
		elseif step.Kind == "trim" then
			part = L.pick(geo, step.Pos, step.Size, 1)
			upper = L.pick(geo, step.UpperPos, step.UpperSize, 1)
		else
			part = L.pick(geo, step.Pos, step.Size, step.Count or 1)
		end
		assert(part.ClassName == e.Class, "class")
		assert(sameCF(part.CFrame, e.Before.CF) and sameV(part.Size, e.Before.Size) and sameTags(part, e.Before.Tags), "not at its before values")
		targets[i] = { Part = part, Upper = upper }
	end)
	if not ok then
		table.insert(problems, step.Id .. ": " .. tostring(err))
	end
end
local spec = SS.Tests.Maps:FindFirstChild("TidewaterPlaza.spec")
local specNew
if spec == nil then
	table.insert(problems, "spec missing")
else
	local src = spec.Source
	if cks(src) ~= SPEC_BEFORE then
		table.insert(problems, "spec checksum " .. cks(src) .. " is not " .. SPEC_BEFORE)
	else
		local i, j = string.find(src, SPEC_OLD, 1, true)
		if i == nil or string.find(src, SPEC_OLD, j + 1, true) ~= nil then
			table.insert(problems, "spec ratchet hunk not found exactly once")
		else
			specNew = string.sub(src, 1, i - 1) .. SPEC_NEW .. string.sub(src, j + 1)
			if cks(specNew) ~= SPEC_AFTER then
				table.insert(problems, "new spec checksum " .. cks(specNew))
			elseif loadstring(specNew) == nil then
				table.insert(problems, "new spec does not compile")
			end
		end
	end
end
if #problems > 0 then
	return "APPLY REFUSED, nothing changed:\n" .. table.concat(problems, "\n")
end

-- 2. the part changes
local root = SS:FindFirstChild("AuditRollback")
if root == nil then
	root = Instance.new("Folder")
	root.Name = "AuditRollback"
	root.Parent = SS
end
local park = root:FindFirstChild("TestingMap")
if park == nil then
	park = Instance.new("Folder")
	park.Name = "TestingMap"
	park.Archivable = true
	park:SetAttribute("Note", "testingmap round 4 (2026-11-13): the 6 exact duplicate parts taken out of ServerStorage.Maps.TestingMap.Geometry; testingmap/rollback.lua puts them back")
	park.Parent = root
end
local done = {}
local function putBack()
	for i in done do
		local e, p = ENTRIES[i], targets[i].Part
		p.Size = Vector3.new(table.unpack(e.Before.Size))
		p.CFrame = CFrame.new(table.unpack(e.Before.CF))
		for _, tag in p:GetTags() do
			if not table.find(e.Before.Tags, tag) then
				p:RemoveTag(tag)
			end
		end
		for _, tag in e.Before.Tags do
			p:AddTag(tag)
		end
		p.Parent = geo
	end
end
local okApply, errApply = pcall(function()
	for i, step in L.PLAN do
		local t, e = targets[i], ENTRIES[i]
		local p = t.Part
		done[i] = true
		if step.Kind == "bury" then
			L.bury(p)
		elseif step.Kind == "narrowFace" then
			L.narrowFace(p, step.Sign)
		elseif step.Kind == "trim" then
			L.trim(p, t.Upper)
		elseif step.Kind == "cylinder" then
			L.swapTag(p)
		elseif step.Kind == "moveout" then
			p.Parent = park
		end
		assert(sameCF(p.CFrame, e.After.CF) and sameV(p.Size, e.After.Size) and sameTags(p, e.After.Tags), step.Id .. " is not at its after values")
		assert(p.Parent == (if e.Parked then park else geo), step.Id .. " parent")
	end
end)
if not okApply then
	putBack()
	return "APPLY FAILED and was put back: " .. tostring(errApply)
end

-- 3. the spec
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return specNew
end)
local specNow = cks(spec.Source)
return string.format("APPLIED %d parts (%d moved to %s); spec %d -> %d%s", #ENTRIES, #park:GetChildren(), park:GetFullName(), SPEC_BEFORE, specNow, if specNow == SPEC_AFTER then " OK" else " MISMATCH")
