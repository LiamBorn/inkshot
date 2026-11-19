--!nocheck
--[[
	C_prep/apply_registry.lua — the Equip frame's registry patch (reference/equip_frame/build, prepared 2026-10-13).
	Run it with execute_luau, datamodel "Edit" (no playtest running), the whole file as `code`.

	It does, in one ChangeHistory recording, all or nothing:
	  1. StarterGui.UI.Drafts.EquipScreen  ->  StarterGui.UI.EquipScreen      (refused if UI.EquipScreen exists)
	  2. Keys.UiScreens        + EquipScreen = "EquipScreen" (dated comment)   ReplicatedStorage.Shared.Types.Keys
	  3. ScreenPolicy.SCREENS  + EquipScreen = { Layer = "Popup", Order = 7, Transition = "None", FreeCursor = true,
	                             OpenSound = false, CloseSound = false }  + a line in the header's layer list
	  4. Tests.UIKit["UiScreens.spec"]                     t.expect(#SCREEN_NAMES).toBe(OLD -> NEW) + its titles
	  5. Tests.UIKit["Contracts.spec"]                     t.expect(screens).toBe(OLD -> NEW)
	  6. Tests.UIKit.Integration["UiTemplatesLive.spec"]   report.Screens >= LIVE_OLD -> NEW + its header
	Edits are exact strings (ScriptEditorService:UpdateSourceAsync). Before anything is written every anchor must be
	found exactly once, every new source must compile (loadstring), the patched Keys / ScreenPolicy are evaluated
	(FreshRequire-style, nothing is created) and DisplayOrder Popup + ORDER must be free and below the quest banner
	(55), the old menu dim (56) and InkSplatterScreen (70) — UiScreens.spec's rules. A failure writes nothing; a
	failure while writing restores what was already written (sources and the template's parent).
	Titles / header comments can carry a stale number (UiScreens.spec said "the 20 Keys.UiScreens screens" while
	its expect said 19): they are found by a pattern, the exact current text is then replaced (the number found is
	printed). The expects themselves must say exactly OLD_COUNT (LIVE_OLD for the >= check).

	Parameters: set OLD_COUNT / NEW_COUNT to the screen count right before this runs (2026-10-13: 20 today; the
	Weapons session made it 19, the Inventory session is expected to make it 20 again, so most likely 20 -> 21).
	The dry run prints the numbers it finds ("probe"), so run it once as is first.
	  DRY_RUN = true   validate + compile + print, write nothing (default)
	  REVERT = true    the reverse patch: removes exactly what this added and moves the template back to Drafts
	                   (then OLD_COUNT / NEW_COUNT still mean "before / after the Equip frame": NEW -> OLD)
	  REQUIRE_ALL      false: a title / comment anchor that is not found is skipped with a NOTE instead of aborting
	  EXPECT           optional pinned checksums of the current sources, e.g. { Keys = 2335212834 } (nil = not checked)
	Output: one report, with before -> after checksums ((h*31+byte) mod 2^32) of every script it touches.
]]

local OLD_COUNT = 20
local NEW_COUNT = 21
local LIVE_OLD: number? = nil -- UiTemplatesLive's `report.Screens >= N` today (nil = OLD_COUNT)
local DRY_RUN = true
local REVERT = false
local REQUIRE_ALL = true
local POPUP_ORDER = 7
local EXPECT: { [string]: number } = {}

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local report: { string } = {}
local function say(fmt: string, ...: any)
	table.insert(report, string.format(fmt, ...))
end
local function finish(): string
	return table.concat(report, "\n")
end

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function occurrences(hay: string, needle: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(hay, needle, from, true)
		if a == nil then
			return n
		end
		n += 1
		from = b + 1
	end
end

local function replaceOnce(hay: string, needle: string, with: string): string
	local a, b = string.find(hay, needle, 1, true)
	assert(a ~= nil, "anchor vanished")
	return string.sub(hay, 1, a - 1) .. with .. string.sub(hay, b + 1)
end

local function child(parent: Instance?, name: string): Instance?
	return if parent ~= nil then parent:FindFirstChild(name) else nil
end

------------------------------------------------------------------------------------------------
-- Targets
------------------------------------------------------------------------------------------------

local Controllers = child(child(child(StarterPlayer, "StarterPlayerScripts"), "Client"), "Controllers")
local Tests = child(ServerStorage, "Tests")
local UIKit = child(Tests, "UIKit")
local TARGETS: { { Key: string, Script: Instance? } } = {
	{ Key = "Keys", Script = child(child(child(ReplicatedStorage, "Shared"), "Types"), "Keys") },
	{ Key = "ScreenPolicy", Script = child(child(Controllers, "UiScreens"), "ScreenPolicy") },
	{ Key = "UiScreens.spec", Script = child(UIKit, "UiScreens.spec") },
	{ Key = "Contracts.spec", Script = child(UIKit, "Contracts.spec") },
	{ Key = "UiTemplatesLive.spec", Script = child(child(UIKit, "Integration"), "UiTemplatesLive.spec") },
}

local mode = if REVERT then "REVERT" else "APPLY"
say("Equip frame registry patch — %s%s, screens %d -> %d, Popup order %d", mode, if DRY_RUN then " (DRY RUN)" else "", OLD_COUNT, NEW_COUNT, POPUP_ORDER)

local sources: { [string]: string } = {}
local scripts: { [string]: Instance } = {}
for _, target in TARGETS do
	local s = target.Script
	if s == nil or not s:IsA("ModuleScript") then
		say("ABORT: %s not found", target.Key)
		return finish()
	end
	scripts[target.Key] = s
	sources[target.Key] = (s :: ModuleScript).Source
	local sum = checksum(sources[target.Key])
	say("  %-22s %6d bytes  checksum %d  (%s)", target.Key, #sources[target.Key], sum, s:GetFullName())
	if EXPECT[target.Key] ~= nil and EXPECT[target.Key] ~= sum then
		say("ABORT: %s checksum %d, EXPECT says %d (someone changed it since)", target.Key, sum, EXPECT[target.Key])
		return finish()
	end
end

-- the template
local UI = child(StarterGui, "UI")
local Drafts = child(UI, "Drafts")
local draft = child(Drafts, "EquipScreen")
local live = child(UI, "EquipScreen")
if UI == nil or Drafts == nil then
	say("ABORT: StarterGui.UI / UI.Drafts not found")
	return finish()
end
if not REVERT then
	if live ~= nil then
		say("ABORT: StarterGui.UI.EquipScreen already exists (%s) — refusing to replace it", live.ClassName)
		return finish()
	end
	if draft == nil or not draft:IsA("ScreenGui") then
		say("ABORT: StarterGui.UI.Drafts.EquipScreen (ScreenGui) not found")
		return finish()
	end
	if type(draft:GetAttribute("DesignWidth")) ~= "number" or type(draft:GetAttribute("DesignHeight")) ~= "number" then
		say("ABORT: Drafts.EquipScreen has no DesignWidth / DesignHeight (UiScreens.spec needs them)")
		return finish()
	end
	local root = draft:FindFirstChild("Screen")
	if root == nil or not root:IsA("GuiObject") then
		say("ABORT: Drafts.EquipScreen has no Screen root")
		return finish()
	end
	say("  template: Drafts.EquipScreen, %d descendants, %d x %d", #draft:GetDescendants(), draft:GetAttribute("DesignWidth"), draft:GetAttribute("DesignHeight"))
else
	if live == nil or not live:IsA("ScreenGui") then
		say("ABORT (revert): StarterGui.UI.EquipScreen not found")
		return finish()
	end
	if draft ~= nil then
		say("ABORT (revert): Drafts already holds an EquipScreen")
		return finish()
	end
end
local liveScreens = 0
for _, c in UI:GetChildren() do
	if c:IsA("ScreenGui") then
		liveScreens += 1
	end
end
say("  probe: StarterGui.UI holds %d ScreenGuis now", liveScreens)

------------------------------------------------------------------------------------------------
-- Probes (what the sources say today)
------------------------------------------------------------------------------------------------

-- Keys.UiScreens entries, read from the text (the block between "\tUiScreens = {" and its "\t},")
local function keysScreens(src: string): ({ string }?, string?)
	local a, b = string.find(src, "\n\tUiScreens = {\n", 1, true)
	if a == nil then
		return nil, "no \"\\tUiScreens = {\" block"
	end
	local close = string.find(src, "\n\t},", b, true)
	if close == nil then
		return nil, "UiScreens block not closed"
	end
	local block = string.sub(src, b + 1, close)
	local names: { string } = {}
	for line in string.gmatch(block, "[^\n]+") do
		local k, v = string.match(line, "^\t\t([%w_]+)%s*=%s*\"([%w_]+)\",")
		if k ~= nil then
			if k ~= v then
				return nil, "entry " .. k .. " ~= " .. v
			end
			table.insert(names, k)
		end
	end
	table.sort(names)
	return names, nil
end

local beforeNames, why = keysScreens(sources.Keys)
if beforeNames == nil then
	say("ABORT: Keys: %s", tostring(why))
	return finish()
end
say("  probe: Keys.UiScreens has %d entries", #beforeNames)
local function num(src: string, pattern: string): string
	local found = {}
	for n in string.gmatch(src, pattern) do
		table.insert(found, n)
	end
	return if #found == 0 then "none" else table.concat(found, ",")
end
say("  probe: UiScreens.spec #SCREEN_NAMES).toBe(%s); Contracts.spec screens).toBe(%s); UiTemplatesLive report.Screens >= %s",
	num(sources["UiScreens.spec"], "#SCREEN_NAMES%)%.toBe%((%d+)%)"),
	num(sources["Contracts.spec"], "t%.expect%(screens%)%.toBe%((%d+)%)"),
	num(sources["UiTemplatesLive.spec"], "report%.Screens >= (%d+)"))

local expectedBefore = if REVERT then NEW_COUNT else OLD_COUNT
if #beforeNames ~= expectedBefore then
	say("ABORT: Keys.UiScreens has %d entries but %s expects %d (set OLD_COUNT / NEW_COUNT to today's numbers)", #beforeNames, mode, expectedBefore)
	return finish()
end
local hasEquip = table.find(beforeNames, "EquipScreen") ~= nil
if hasEquip ~= REVERT then
	say("ABORT: Keys.UiScreens %s EquipScreen already", if hasEquip then "has" else "lacks")
	return finish()
end
if (occurrences(sources.ScreenPolicy, "EquipScreen") > 0) ~= REVERT then
	say("ABORT: ScreenPolicy %s EquipScreen already", if REVERT then "lacks" else "mentions")
	return finish()
end

------------------------------------------------------------------------------------------------
-- Evaluate a (patched) module source without the require cache and without creating anything
------------------------------------------------------------------------------------------------

local freshSource = child(child(ServerStorage, "DevTools"), "FreshRequire")
local Fresh = if freshSource ~= nil then loadstring((freshSource :: ModuleScript).Source)() else nil
local function evaluate(module: Instance, src: string): (boolean, any)
	local chunk, compileError = loadstring(src, "=" .. module:GetFullName() .. " (patched)")
	if chunk == nil then
		return false, "compile: " .. tostring(compileError)
	end
	local loader = if Fresh ~= nil then Fresh.new() else nil
	setfenv(chunk, setmetatable({
		script = module,
		require = function(target: any): any
			if loader ~= nil and typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = getfenv(0) }))
	return pcall(chunk)
end

local policyNow = nil
do
	local ok, result = evaluate(scripts.ScreenPolicy, sources.ScreenPolicy)
	if not ok or type(result) ~= "table" or type(result.Layers) ~= "table" then
		say("ABORT: the current ScreenPolicy does not evaluate: %s", tostring(result))
		return finish()
	end
	policyNow = result
end
local popup = policyNow.Layers.Popup
if popup == nil then
	say("ABORT: ScreenPolicy has no Popup layer")
	return finish()
end
local DISPLAY = popup.DisplayOrder + POPUP_ORDER
say("  probe: Popup base %d + Order %d = DisplayOrder %d", popup.DisplayOrder, POPUP_ORDER, DISPLAY)

------------------------------------------------------------------------------------------------
-- The edits
------------------------------------------------------------------------------------------------

local O, N = tostring(OLD_COUNT), tostring(NEW_COUNT)
local LO = tostring(LIVE_OLD or OLD_COUNT)
local DATE = "2026-10-13"

type Edit = {
	Target: string,
	Label: string,
	Comment: boolean?, -- a title / comment: may be skipped when REQUIRE_ALL = false
	Find: string?, -- exact text (APPLY)
	Replace: string?, -- exact text it becomes (APPLY); REVERT swaps them
	Pattern: string?, -- titles: finds the number there now
	Make: ((n: string) -> string)?,
}

local EDITS: { Edit } = {
	{
		Target = "Keys",
		Label = "Keys.UiScreens.EquipScreen",
		Find = "\t},\n\n\t-- (wave H, Chat 30) Designer attributes on the authored screens",
		Replace = "\t\t-- (" .. DATE .. ", Equip frame; reference/equip_frame/PLAN.md) the loadout picker on respawn and at the lobby\n"
			.. "\t\t-- SPAWN (Controllers.EquipController; ScreenPolicy \"Popup\" Order " .. POPUP_ORDER .. ")\n"
			.. "\t\tEquipScreen = \"EquipScreen\",\n"
			.. "\t},\n\n\t-- (wave H, Chat 30) Designer attributes on the authored screens",
	},
	{
		Target = "ScreenPolicy",
		Label = "ScreenPolicy.SCREENS.EquipScreen",
		Find = "\tInkSplatterScreen = { Layer = \"Transition\", Order = 0, Transition = \"None\" },\n",
		Replace = "\t-- (" .. DATE .. ", Equip frame; reference/equip_frame) the loadout picker (EquipController animates it): over the\n"
			.. "\t-- death card on respawn, over the lobby at SPAWN (its own backdrop); DisplayOrder " .. DISPLAY .. ": above the results,\n"
			.. "\t-- under the quest banner; no transition, no sound, no open wipe\n"
			.. "\tEquipScreen       = { Layer = \"Popup\", Order = " .. POPUP_ORDER .. ", Transition = \"None\", FreeCursor = true, OpenSound = false, CloseSound = false },\n"
			.. "\tInkSplatterScreen = { Layer = \"Transition\", Order = 0, Transition = \"None\" },\n",
	},
	{
		Target = "ScreenPolicy",
		Label = "ScreenPolicy header layer list",
		Comment = true,
		Find = "\t  Popup 46      MonetizationPackScreen (the bundle card)            over the menus without hiding them\n"
			.. "\t                                                                    (not exclusive), modal, frees the cursor\n",
		Replace = "\t  Popup 46      MonetizationPackScreen (the bundle card)            over the menus without hiding them\n"
			.. "\t                                                                    (not exclusive), modal, frees the cursor\n"
			.. "\t                EquipScreen (" .. DATE .. ": the Equip frame, Order " .. POPUP_ORDER .. " = " .. DISPLAY .. ", over the death card and\n"
			.. "\t                the lobby; EquipController)\n",
	},
	{
		Target = "UiScreens.spec",
		Label = "UiScreens.spec #SCREEN_NAMES expect",
		Find = "\t\t\tt.expect(#SCREEN_NAMES).toBe(" .. O .. ")\n",
		Replace = "\t\t\t-- (" .. DATE .. ", reference/equip_frame) + EquipScreen\n\t\t\tt.expect(#SCREEN_NAMES).toBe(" .. N .. ")\n",
	},
	{
		Target = "UiScreens.spec",
		Label = "UiScreens.spec rule test title",
		Comment = true,
		Pattern = "has a rule for each of the (%d+) screens with unique display orders",
		Make = function(n: string): string
			return "has a rule for each of the " .. n .. " screens with unique display orders"
		end,
	},
	{
		Target = "UiScreens.spec",
		Label = "UiScreens.spec header",
		Comment = true,
		Pattern = "transition policy of the (%d+) designer screens",
		Make = function(n: string): string
			return "transition policy of the " .. n .. " designer screens"
		end,
	},
	{
		Target = "UiScreens.spec",
		Label = "UiScreens.spec authored-templates title",
		Comment = true,
		Pattern = "include the (%d+) Keys%.UiScreens screens",
		Make = function(n: string): string
			return "include the " .. n .. " Keys.UiScreens screens"
		end,
	},
	{
		Target = "UiScreens.spec",
		Label = "UiScreens.spec authored-templates comment",
		Comment = true,
		Pattern = "appeared%): the (%d+) screens the game binds",
		Make = function(n: string): string
			return "appeared): the " .. n .. " screens the game binds"
		end,
	},
	{
		Target = "Contracts.spec",
		Label = "Contracts.spec screens expect",
		Find = "\t\t\tt.expect(screens).toBe(" .. O .. ")\n",
		Replace = "\t\t\t-- (" .. DATE .. ", reference/equip_frame) + EquipScreen\n\t\t\tt.expect(screens).toBe(" .. N .. ")\n",
	},
	{
		Target = "UiTemplatesLive.spec",
		Label = "UiTemplatesLive.spec >= check",
		Find = "\t\tt.expect(report.Screens >= " .. LO .. ").toBe(true)",
		Replace = "\t\t-- (" .. DATE .. ", reference/equip_frame) + EquipScreen\n\t\tt.expect(report.Screens >= " .. N .. ").toBe(true)",
	},
	{
		Target = "UiTemplatesLive.spec",
		Label = "UiTemplatesLive.spec header",
		Comment = true,
		Pattern = "at boot: the (%d+) screens, no",
		Make = function(n: string): string
			return "at boot: the " .. n .. " screens, no"
		end,
	},
}

local newSources: { [string]: string } = table.clone(sources)
local failures = 0
for _, edit in EDITS do
	local src = newSources[edit.Target]
	local find: string?, replace: string? = nil, nil
	if edit.Pattern ~= nil then
		local found: { string } = {}
		for n in string.gmatch(src, edit.Pattern) do
			table.insert(found, n)
		end
		if #found == 1 then
			local target = if REVERT then O else N
			if found[1] == target then
				say("  NOTE %-44s already says %s (left as it is)", edit.Label, target)
			else
				find = (edit.Make :: any)(found[1])
				replace = (edit.Make :: any)(target)
				if found[1] ~= (if REVERT then N else O) then
					say("  NOTE %-44s said %s (stale), becomes %s", edit.Label, found[1], target)
				end
			end
		else
			find = nil
			if #found > 1 or REQUIRE_ALL then
				failures += 1
				say("  FAIL %-44s pattern found %d times", edit.Label, #found)
			else
				say("  SKIP %-44s pattern not found", edit.Label)
			end
		end
	else
		find = if REVERT then edit.Replace else edit.Find
		replace = if REVERT then edit.Find else edit.Replace
	end
	if find ~= nil and replace ~= nil then
		local n = occurrences(src, find)
		if n == 1 then
			newSources[edit.Target] = replaceOnce(src, find, replace)
			say("  ok   %-44s (anchor checksum %d)", edit.Label, checksum(find))
		elseif n == 0 and edit.Comment and not REQUIRE_ALL then
			say("  SKIP %-44s anchor not found", edit.Label)
		else
			failures += 1
			say("  FAIL %-44s anchor found %d times (needs exactly 1): %q", edit.Label, n, string.sub(find, 1, 90))
		end
	end
end
if failures > 0 then
	say("ABORT: %d anchor(s) failed — nothing was changed", failures)
	return finish()
end

------------------------------------------------------------------------------------------------
-- Checks on the patched sources
------------------------------------------------------------------------------------------------

for _, target in TARGETS do
	local chunk, compileError = loadstring(newSources[target.Key], "=" .. target.Key)
	if chunk == nil then
		say("ABORT: patched %s does not compile: %s", target.Key, tostring(compileError))
		return finish()
	end
end
say("  compile: all %d patched sources compile", #TARGETS)

local afterNames, why2 = keysScreens(newSources.Keys)
local expectedAfter = if REVERT then OLD_COUNT else NEW_COUNT
if afterNames == nil or #afterNames ~= expectedAfter or (table.find(afterNames, "EquipScreen") ~= nil) == REVERT then
	say("ABORT: patched Keys.UiScreens: %s (%d entries, expected %d)", tostring(why2), if afterNames then #afterNames else -1, expectedAfter)
	return finish()
end
do
	local ok, keys = evaluate(scripts.Keys, newSources.Keys)
	if ok and type(keys) == "table" and type(keys.UiScreens) == "table" then
		local n = 0
		for _ in keys.UiScreens do
			n += 1
		end
		if n ~= expectedAfter or (keys.UiScreens.EquipScreen == "EquipScreen") == REVERT then
			say("ABORT: patched Keys evaluates to %d screens (EquipScreen %s)", n, tostring(keys.UiScreens.EquipScreen))
			return finish()
		end
		say("  eval: patched Keys.UiScreens = %d screens", n)
	else
		say("  WARN: patched Keys did not evaluate here (%s); the text check above passed", tostring(keys))
	end
end
do
	local ok, policy = evaluate(scripts.ScreenPolicy, newSources.ScreenPolicy)
	if not ok or type(policy) ~= "table" or type(policy.displayOrder) ~= "function" then
		say("ABORT: patched ScreenPolicy does not evaluate: %s", tostring(policy))
		return finish()
	end
	if not REVERT then
		local rule = policy.Screens.EquipScreen
		if rule == nil or rule.Layer ~= "Popup" or rule.Order ~= POPUP_ORDER or rule.Transition ~= "None" or rule.FreeCursor ~= true
			or rule.OpenSound ~= false or rule.CloseSound ~= false or rule.OpenWipe == true then
			say("ABORT: patched ScreenPolicy rule for EquipScreen is not the expected one")
			return finish()
		end
	end
	-- UiScreens.spec's rules over the patched Keys list. Problems with EquipScreen abort; other sessions' screens
	-- that would fail the spec anyway (no rule, a shared order) are only reported.
	local seen: { [number]: string } = {}
	local problems: { string } = {}
	for _, name in afterNames :: { string } do
		local rule = policy.Screens[name]
		if rule == nil then
			say("  WARN: %s has no ScreenPolicy rule (not this patch's screen; UiScreens.spec will fail on it)", name)
			continue
		end
		local order = policy.displayOrder(name)
		if seen[order] ~= nil then
			local text = string.format("%s and %s share DisplayOrder %d", name, seen[order], order)
			if name == "EquipScreen" or seen[order] == "EquipScreen" then
				table.insert(problems, text)
			else
				say("  WARN: %s (not this patch's screens)", text)
			end
		end
		seen[order] = name
	end
	local taken: { number } = {}
	for order in seen do
		table.insert(taken, order)
	end
	table.sort(taken)
	if not REVERT then
		local mine = policy.displayOrder("EquipScreen")
		local banner = if policy.Screens.QuestCompletedScreen ~= nil then policy.displayOrder("QuestCompletedScreen") else math.huge
		local splatter = policy.displayOrder("InkSplatterScreen")
		if not (mine < banner and mine < 56 and mine < splatter) then
			table.insert(problems, string.format("EquipScreen %d is not below the quest banner %s, 56 and InkSplatterScreen %d", mine, tostring(banner), splatter))
		end
		if mine ~= DISPLAY then
			table.insert(problems, string.format("EquipScreen DisplayOrder %d ~= %d", mine, DISPLAY))
		end
		say("  eval: EquipScreen DisplayOrder %d (quest banner %s, InkSplatter %d); orders in use: %s", mine,
			tostring(banner), splatter, table.concat(taken, ","))
	end
	if #problems > 0 then
		for _, p in problems do
			say("  PROBLEM: %s", p)
		end
		say("ABORT: the patched policy would fail UiScreens.spec")
		return finish()
	end
end

if DRY_RUN then
	for _, target in TARGETS do
		say("  would write %-22s %d -> %d", target.Key, checksum(sources[target.Key]), checksum(newSources[target.Key]))
	end
	say("  would move %s", if REVERT then "UI.EquipScreen -> UI.Drafts" else "UI.Drafts.EquipScreen -> UI")
	say("DRY RUN: every check passed, nothing was changed. Set DRY_RUN = false to apply.")
	return finish()
end

------------------------------------------------------------------------------------------------
-- Write (all or nothing)
------------------------------------------------------------------------------------------------

local recording: string? = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("Equip frame registry (" .. mode .. ")")
end)
say("  recording: %s", tostring(recording))

local written: { string } = {}
local moved = false
local okWrite, problem = pcall(function()
	if REVERT then
		(live :: Instance).Parent = Drafts
	else
		(draft :: Instance).Parent = UI
	end
	moved = true
	for _, target in TARGETS do
		local key = target.Key
		if newSources[key] ~= sources[key] then
			local expectedOld = sources[key]
			ScriptEditorService:UpdateSourceAsync(scripts[key], function(current: string): string
				if current ~= expectedOld then
					error(key .. " changed between the checks and the write", 0)
				end
				return newSources[key]
			end)
			table.insert(written, key)
			if (scripts[key] :: ModuleScript).Source ~= newSources[key] then
				error(key .. ": the source after the write is not the patched one", 0)
			end
		end
	end
end)

if not okWrite then
	say("FAILED while writing: %s — restoring", tostring(problem))
	for i = #written, 1, -1 do
		local key = written[i]
		local ok, err = pcall(function()
			ScriptEditorService:UpdateSourceAsync(scripts[key], function(): string
				return sources[key]
			end)
		end)
		say("  restore %-22s %s", key, if ok then "ok (" .. checksum((scripts[key] :: ModuleScript).Source) .. ")" else tostring(err))
	end
	if moved then
		pcall(function()
			if REVERT then
				(live :: Instance).Parent = UI
			else
				(draft :: Instance).Parent = Drafts
			end
		end)
		say("  template moved back")
	end
end
if recording ~= nil then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording :: string, Enum.FinishRecordingOperation.Commit)
	end)
end
if not okWrite then
	return finish()
end

for _, target in TARGETS do
	local key = target.Key
	say("  wrote %-22s %d -> %d", key, checksum(sources[key]), checksum((scripts[key] :: ModuleScript).Source))
end
say("  template: %s", if REVERT then "UI.EquipScreen -> UI.Drafts.EquipScreen" else "UI.Drafts.EquipScreen -> UI.EquipScreen")
say("DONE (%s). Next: the UIKit specs (UiScreens, Contracts, OpenWipe), then a client boot (UiScreens binds EquipScreen).", mode)
return finish()
