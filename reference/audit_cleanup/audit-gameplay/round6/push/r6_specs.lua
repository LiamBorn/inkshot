-- audit-gameplay Round 6 (generated): creates the Round 6 specs in Tests.Audit.Gameplay (refuses if one exists).
local folder = game.ServerStorage.Tests.Audit.Gameplay
local SES = game:GetService("ScriptEditorService")
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return h end
local SPECS = {
	{ "QueryWatch.spec", 2472, 3208178671, [=====[--!strict
--[[
	Audit/Gameplay/QueryWatch (audit 2026-11-14, Round 6, client_gameplay#63; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 6"): WorldQuery.Watch keeps a query's exclusion list current from signals (WeaponController's muzzle
	line of sight refreshed it once a second before). The bot folder coming and going updates the list at once (the
	events run deferred here: one task.wait), the list is the one Refresh builds, and the stop disconnects it. Players
	cannot be added in Edit mode; their path (a Character set or cleared, a player joining) uses the same refresh.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery) :: any

local function excluded(query: any, instance: Instance): boolean
	return table.find(query._params.FilterDescendantsInstances, instance) ~= nil
end

return function(t: TestKit.Context)
	t.describe("WorldQuery.Watch (client_gameplay#63)", function()
		t.it("the bot folder joins and leaves the list as it comes and goes; the stop disconnects", function()
			local name = Keys.Instances.BotCharacters
			if Workspace:FindFirstChild(name) ~= nil then
				return -- a bot folder is here already (a playtest left one): Refresh lists it, nothing to add
			end
			local query = WorldQuery.new()
			local stop = query:Watch()
			local folder = Instance.new("Folder")
			folder.Name = name
			folder.Archivable = false
			local ok, problem = pcall(function()
				folder.Parent = Workspace
				task.wait()
				t.expect(excluded(query, folder)).toBe(true)
				folder.Parent = nil
				task.wait()
				t.expect(excluded(query, folder)).toBe(false)
				stop()
				folder.Parent = Workspace
				task.wait()
				t.expect(excluded(query, folder)).toBe(false) -- stopped: no refresh
			end)
			folder:Destroy()
			stop()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("keeps the list Refresh builds", function()
			local query = WorldQuery.new()
			local stop = query:Watch()
			local watched = table.clone(query._params.FilterDescendantsInstances)
			query:Refresh()
			t.expect(#query._params.FilterDescendantsInstances).toBe(#watched)
			for _, item in watched do
				t.expect(excluded(query, item)).toBe(true)
			end
			stop()
		end)
	end)
end
]=====] },
	{ "ModernApis.spec", 2338, 1073338999, [=====[--!strict
--[[
	Audit/Gameplay/ModernApis (audit 2026-11-14, Round 6, client_gameplay#69; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 6"): the superseded APIs swapped for identical ones. The font replacement gives the same font (a
	font set through FontFace is that enum font), and the four changed files no longer use the old fonts or
	RenderStepped (comments aside). IgnoreGuiInset stays: setting it true does not set ScreenInsets to None (checked in
	Studio 11-14), so ScreenInsets None is not proven the same layout.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

-- Source without its comments (the swaps' own notes name the old APIs).
local function code(module: Instance): string
	local src = (module :: any).Source :: string
	local out = {}
	local i = 1
	while true do
		local a, b, eq = string.find(src, "%-%-%[(=*)%[", i)
		if a == nil then
			table.insert(out, string.sub(src, i))
			break
		end
		table.insert(out, string.sub(src, i, a - 1))
		local _, d = string.find(src, "]" .. eq .. "]", b + 1, true)
		if d == nil then
			break
		end
		i = d + 1
	end
	return (string.gsub(table.concat(out), "%-%-[^\n]*", ""))
end

return function(t: TestKit.Context)
	t.describe("the replacements are the same (client_gameplay#69)", function()
		t.it("FontFace from an enum font is that font", function()
			for _, name in { "Gotham", "GothamBold", "GothamBlack", "Code" } do
				local font = (Enum.Font :: any)[name]
				local label = Instance.new("TextLabel")
				label.FontFace = Font.fromEnum(font)
				t.expect(label.Font).toBe(font)
				label:Destroy()
			end
		end)
	end)

	t.describe("the four changed files use them", function()
		t.it("no Font = Enum.Font or RenderStepped left in their code", function()
			for _, module in {
				Controllers.RankedController.RankedPanel,
				Controllers.MovementController.DebugOverlay,
				Controllers.MatchTripController,
				Controllers.MapController.MinimapView,
			} do
				local text = code(module)
				for _, old in { ".Font = Enum.Font", "RenderStepped" } do
					if string.find(text, old, 1, true) ~= nil then
						t.fail(module.Name .. " still uses " .. old)
					end
				end
			end
		end)
	end)
end
]=====] },
	{ "RequireCycles.spec", 9899, 775590772, [=====[--!strict
--[[
	Audit/Gameplay/RequireCycles (audit 2026-11-14, Round 6, client_gameplay#39; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 6"): the require graph of the client's start-up modules (Client, Shared, ReplicatedFirst), read
	from Source. A running client cannot read Source, so the check lives here: each run names every require cycle in ONE
	warning. The known cycles are each closed by a require inside a function (a lazy require), so the boot never loops:
	  CharacterVisualController <-> WeaponController (CVC's require is lazy)
	  EquipController <-> UIController (EquipController's require is lazy)
	  MatchmakingController <-> PartyController (both lazy)
	A new cycle fails, and so does a cycle with no lazy require (a top-level loop, which would fail the boot).
	Lazy = the require's line is indented (inside a block). Requires built at run time (38 of 2239 on 11-14) are not seen.
]]

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local function trim(s: string): string
	return (string.match(s, "^%s*(.-)%s*$")) :: string
end

-- Source with comments blanked (line breaks kept, so indentation still tells a top-level line from a nested one).
local function blankBlockComments(src: string): string
	local out = {}
	local i = 1
	while true do
		local a, b, eq = string.find(src, "%-%-%[(=*)%[", i)
		if a == nil then
			table.insert(out, string.sub(src, i))
			break
		end
		table.insert(out, string.sub(src, i, a - 1))
		local close = "]" .. eq .. "]"
		local c, d = string.find(src, close, b + 1, true)
		local body = string.sub(src, a, d or #src)
		table.insert(out, (string.gsub(body, "[^\n]", "")))
		if d == nil then
			break
		end
		i = d + 1
	end
	local text = table.concat(out)
	return (string.gsub(text, "%-%-[^\n]*", ""))
end

-- The expressions given to require, each with whether its line is indented (inside a block: a lazy require).
local function requiresIn(src: string): { { Expr: string, Lazy: boolean } }
	local found = {}
	local text = blankBlockComments(src)
	local i = 1
	while true do
		local a, b = string.find(text, "require%s*%(", i)
		if a == nil then
			break
		end
		-- the identifier must not continue a longer name (e.g. "_require(")
		local before = if a > 1 then string.sub(text, a - 1, a - 1) else ""
		local depth, j = 1, b + 1
		while j <= #text and depth > 0 do
			local ch = string.sub(text, j, j)
			if ch == "(" then
				depth += 1
			elseif ch == ")" then
				depth -= 1
			end
			j += 1
		end
		if not string.match(before, "[%w_%.:]") then
			local lineStart = a
			while lineStart > 1 and string.sub(text, lineStart - 1, lineStart - 1) ~= "\n" do
				lineStart -= 1
			end
			local indent = string.match(string.sub(text, lineStart, a - 1), "^[ \t]+") ~= nil
			table.insert(found, { Expr = string.sub(text, b + 1, j - 2), Lazy = indent })
		end
		i = j
	end
	return found
end

-- `local NAME = <path expression>` (first definition wins), for resolving aliases such as Controllers or Shared.
local function aliasesIn(src: string): { [string]: string }
	local aliases: { [string]: string } = {}
	local text = blankBlockComments(src)
	for name, expr in string.gmatch(text, "local%s+([%a_][%w_]*)%s*[:%w_%.%s<>{}%[%]]-=%s*([^\n]+)") do
		if aliases[name] == nil and not string.find(expr, "require", 1, true) then
			aliases[name] = expr
		end
	end
	return aliases
end

local SERVICES = {
	ReplicatedStorage = true, ReplicatedFirst = true, StarterPlayer = true, Players = true, ServerStorage = true,
	ServerScriptService = true, Workspace = true, StarterGui = true,
}

local function resolveExpr(expr: string, module: Instance, aliases: { [string]: string }, depth: number): Instance?
	if depth > 8 then
		return nil
	end
	expr = trim((string.gsub(expr, "%s*::%s*[%w_%.]+", "")))
	while string.match(expr, "^%b()$") do
		expr = trim(string.sub(expr, 2, -2))
	end
	-- `a and a:FindFirstChild("B")`: the right-hand operand is the module
	local last = string.match(expr, ".*%sand%s+(.+)$")
	if last ~= nil then
		expr = trim(last)
	end
	local base, rest = string.match(expr, "^([%a_][%w_]*)(.*)$")
	if base == nil then
		return nil
	end
	local node: Instance?
	if base == "script" then
		node = module
	elseif base == "game" then
		node = game
	elseif aliases[base] ~= nil then
		node = resolveExpr(aliases[base], module, aliases, depth + 1)
	elseif SERVICES[base] then
		node = game:GetService(base)
	else
		return nil
	end
	rest = trim(rest :: string)
	while node ~= nil and rest ~= "" do
		local name, after = string.match(rest, "^%.([%a_][%w_]*)(.*)$")
		if name ~= nil then
			if name == "Parent" then
				node = (node :: Instance).Parent
			else
				node = (node :: Instance):FindFirstChild(name)
			end
		else
			local method, arg, tail = string.match(rest, "^:(%a+)%(%s*[\"']([^\"']+)[\"'][^%)]*%)(.*)$")
			if method == "WaitForChild" or method == "FindFirstChild" then
				node = (node :: Instance):FindFirstChild(arg)
				after = tail
			elseif method == "GetService" then
				local ok, service = pcall(game.GetService, game, arg)
				node = if ok then service else nil
				after = tail
			else
				local key, tail2 = string.match(rest, "^%[%s*[\"']([^\"']+)[\"']%s*%](.*)$")
				if key == nil then
					return nil
				end
				node = (node :: Instance):FindFirstChild(key)
				after = tail2
			end
		end
		rest = trim(after or "")
	end
	return node
end

type Cycle = { Members: { string }, Edges: { string } }

-- Every require cycle among the ModuleScripts under `roots` (by full name without "game."), sorted.
local function cycles(roots: { Instance }): ({ Cycle }, { [string]: number })
	local modules: { ModuleScript } = {}
	local index: { [Instance]: number } = {}
	for _, root in roots do
		for _, item in root:GetDescendants() do
			if item:IsA("ModuleScript") then
				table.insert(modules, item)
				index[item] = #modules
			end
		end
	end
	local edges: { { number } } = {}
	local lazy: { [string]: boolean } = {}
	local stats = { Modules = #modules, Requires = 0, Resolved = 0, InScope = 0 }
	for i, module in modules do
		edges[i] = {}
		local src = (module :: any).Source :: string
		local aliases = aliasesIn(src)
		for _, req in requiresIn(src) do
			stats.Requires += 1
			local target = resolveExpr(req.Expr, module, aliases, 0)
			if target ~= nil then
				stats.Resolved += 1
				local j = index[target]
				if j ~= nil then
					stats.InScope += 1
					table.insert(edges[i], j)
					local key = i .. ">" .. j
					lazy[key] = (lazy[key] ~= false) and req.Lazy -- lazy only if every require of the pair is
				end
			end
		end
	end
	-- Tarjan's strongly connected components
	local counter, stack, onStack = 0, {}, {}
	local low, num = {}, {}
	local found: { { number } } = {}
	local function connect(v: number)
		counter += 1
		num[v], low[v] = counter, counter
		table.insert(stack, v)
		onStack[v] = true
		for _, w in edges[v] do
			if num[w] == nil then
				connect(w)
				low[v] = math.min(low[v], low[w])
			elseif onStack[w] then
				low[v] = math.min(low[v], num[w])
			end
		end
		if low[v] == num[v] then
			local group = {}
			repeat
				local w = table.remove(stack) :: number
				onStack[w] = nil
				table.insert(group, w)
			until w == v
			local selfLoop = false
			for _, w in edges[v] do
				if w == v then
					selfLoop = true
				end
			end
			if #group > 1 or selfLoop then
				table.insert(found, group)
			end
		end
	end
	for v = 1, #modules do
		if num[v] == nil then
			connect(v)
		end
	end
	local function label(i: number): string
		return (string.gsub(modules[i]:GetFullName(), "^StarterPlayer%.StarterPlayerScripts%.", ""))
	end
	local result: { Cycle } = {}
	for _, group in found do
		local inGroup = {}
		for _, v in group do
			inGroup[v] = true
		end
		local members, edgeList = {}, {}
		for _, v in group do
			table.insert(members, label(v))
			local seen = {}
			for _, w in edges[v] do
				if inGroup[w] and not seen[w] then
					seen[w] = true
					table.insert(edgeList, label(v) .. " -> " .. label(w) .. (if lazy[v .. ">" .. w] then " (lazy)" else ""))
				end
			end
		end
		table.sort(members)
		table.sort(edgeList)
		table.insert(result, { Members = members, Edges = edgeList })
	end
	table.sort(result, function(a, b)
		return table.concat(a.Members, ",") < table.concat(b.Members, ",")
	end)
	return result, stats
end


local KNOWN: { [string]: boolean } = {
	["Client.Controllers.CharacterVisualController | Client.Controllers.WeaponController"] = true,
	["Client.Controllers.EquipController | Client.Controllers.UIController"] = true,
	["Client.Controllers.MatchmakingController | Client.Controllers.PartyController"] = true,
}

return function(t: TestKit.Context)
	t.describe("require cycles at start-up (client_gameplay#39)", function()
		t.it("names every cycle in one warning: only the known ones, each closed by a lazy require", function()
			local found = cycles({ game.StarterPlayer.StarterPlayerScripts.Client, game.ReplicatedStorage.Shared, game.ReplicatedFirst })
			local lines = {}
			local seen: { [string]: boolean } = {}
			for _, cycle in found do
				local key = table.concat(cycle.Members, " | ")
				seen[key] = true
				table.insert(lines, key .. "  [" .. table.concat(cycle.Edges, "; ") .. "]")
				local lazy = false
				for _, edge in cycle.Edges do
					if string.find(edge, "(lazy)", 1, true) ~= nil then
						lazy = true
					end
				end
				if not lazy then
					t.fail("a require cycle with no lazy require (the boot would fail): " .. key)
				end
				if not KNOWN[key] then
					t.fail("a new require cycle: " .. key .. " (break it, or add it to KNOWN and to CHANGES with a reason)")
				end
			end
			for key in KNOWN do
				if not seen[key] then
					table.insert(lines, "gone (drop it from KNOWN): " .. key)
				end
			end
			if #lines > 0 then
				warn(string.format("[RequireCycles] %d require cycle(s) at start-up:\n  %s", #found, table.concat(lines, "\n  ")))
			end
		end)
	end)
end
]=====] },
}
for _, s in SPECS do
	assert(folder:FindFirstChild(s[1]) == nil, s[1] .. " already exists")
end
local lines = {}
for _, s in SPECS do
	local m = Instance.new("ModuleScript")
	m.Name = s[1]
	m.Parent = folder
	SES:UpdateSourceAsync(m, function() return s[4] end)
	table.insert(lines, string.format("%s %d B %d (want %d / %d)", s[1], #m.Source, sum(m.Source), s[2], s[3]))
end
return table.concat(lines, "\n")
