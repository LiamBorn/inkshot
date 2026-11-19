--!strict
--[[
	Log — tagged, levelled logging. Game code uses this instead of raw print/warn.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (Log).

		local log = Log.new("PaintService")
		log:Info("registered %d surfaces", count)        -- print  "[PaintService] registered 12 surfaces"
		log:Warn("slow batch: %.1f ms", ms)               -- warn   "[PaintService] slow batch: 3.2 ms"
		log:Error("bad record %s", tostring(id))          -- warn + traceback; never throws
		log:Debug("cell %d", cell)                        -- hidden unless the level allows Debug

	* Messages use string.format semantics. With no extra arguments the text is used verbatim (a
	  literal "%" is fine), and a bad format never throws: the raw text and arguments are shown.
	* Levels, lowest to highest: "Debug" | "Info" | "Warn" | "Error" | "Off". A message is emitted
	  when its level is >= the effective level of its tag: Log.SetTagLevel(tag, level) if set,
	  otherwise Log.SetLevel(level) (default "Info"). "Off" silences everything.
	* Filtered messages are not formatted (cheap), but their arguments are still evaluated by the
	  caller: guard expensive debug output with `if log:IsEnabled("Debug") then ... end`.
	* Log.SetSink(fn) redirects every emitted message to fn(level, tag, message) instead of the
	  output (tests, tooling). State is per Luau VM (server and client are independent).
	* (audit 2026-11-13, shared#34) Outside Studio the starting level is this module's LiveLevel attribute ("Debug",
	  "Info", "Warn", "Error" or "Off"; unset = "Info", as before): set "Warn" for launch to keep Info lines out of live
	  servers' and players' consoles. Studio always starts at "Info". Log.liveLevel(attribute, isStudio) is the rule.
]]

export type Level = "Debug" | "Info" | "Warn" | "Error" | "Off"
export type Sink = (level: Level, tag: string, message: string) -> ()

export type Logger = {
	Tag: string,
	Debug: (self: Logger, format: string, ...any) -> (),
	Info: (self: Logger, format: string, ...any) -> (),
	Warn: (self: Logger, format: string, ...any) -> (),
	Error: (self: Logger, format: string, ...any) -> (),
	IsEnabled: (self: Logger, level: Level) -> boolean,
}

type LoggerState = { Tag: string }

local DEFAULT_LEVEL: Level = "Info"

local RANK: { [string]: number } = {
	Debug = 1,
	Info = 2,
	Warn = 3,
	Error = 4,
	Off = 5,
}

local LEVEL_BY_RANK: { Level } = { "Debug", "Info", "Warn", "Error", "Off" }

local Log = {}

local globalRank = RANK[DEFAULT_LEVEL]
local tagRanks: { [string]: number? } = {}
local sink: Sink? = nil

-- The rank of a level name, or nil for anything else.
local function rankOf(level: any): number?
	return if type(level) == "string" then RANK[level] else nil
end

-- (audit 2026-11-13, shared#34) The level a VM starts at: "Info" in Studio; outside it the LiveLevel attribute when it
-- names a level, else "Info".
function Log.liveLevel(attribute: any, isStudio: boolean): Level
	if isStudio or rankOf(attribute) == nil then
		return DEFAULT_LEVEL
	end
	return attribute :: Level
end

local startRank = RANK[Log.liveLevel(script:GetAttribute("LiveLevel"), game:GetService("RunService"):IsStudio())]
globalRank = startRank

-- Public functions raise with error(levelError(...), 2) themselves: error levels counted through small
-- local helpers are unreliable once the compiler inlines them.
local function levelError(fnName: string, level: any): string
	return string.format('%s: level must be "Debug", "Info", "Warn", "Error" or "Off" (got %s)', fnName, tostring(level))
end

local function isEnabled(tag: string, rank: number): boolean
	return rank >= (tagRanks[tag] or globalRank)
end

local function formatMessage(format: any, ...: any): string
	local argumentCount = select("#", ...)
	if argumentCount == 0 then
		return tostring(format)
	end
	local ok, result = pcall(string.format, format, ...)
	if ok then
		return result
	end
	local parts = table.create(argumentCount)
	for index = 1, argumentCount do
		parts[index] = tostring((select(index, ...)))
	end
	return string.format(
		"%s [format error: %s; args: %s]",
		tostring(format),
		tostring(result),
		table.concat(parts, ", ")
	)
end

local function emit(level: Level, tag: string, message: string, trace: string?)
	local currentSink = sink
	if currentSink ~= nil then
		currentSink(level, tag, message)
		return
	end
	local line = "[" .. tag .. "] " .. message
	if level == "Warn" then
		warn(line)
	elseif level == "Error" then
		warn(if trace then line .. "\n" .. trace else line)
	else
		print(line)
	end
end

local LoggerMethods = {}
LoggerMethods.__index = LoggerMethods

function LoggerMethods.Debug(self: LoggerState, format: string, ...: any)
	if isEnabled(self.Tag, RANK.Debug) then
		emit("Debug", self.Tag, formatMessage(format, ...))
	end
end

function LoggerMethods.Info(self: LoggerState, format: string, ...: any)
	if isEnabled(self.Tag, RANK.Info) then
		emit("Info", self.Tag, formatMessage(format, ...))
	end
end

function LoggerMethods.Warn(self: LoggerState, format: string, ...: any)
	if isEnabled(self.Tag, RANK.Warn) then
		emit("Warn", self.Tag, formatMessage(format, ...))
	end
end

-- Logs with warn plus the caller's traceback. Never throws.
function LoggerMethods.Error(self: LoggerState, format: string, ...: any)
	if isEnabled(self.Tag, RANK.Error) then
		emit("Error", self.Tag, formatMessage(format, ...), debug.traceback("Traceback:", 2))
	end
end

-- True if a message at `level` from this logger would currently be emitted.
function LoggerMethods.IsEnabled(self: LoggerState, level: Level): boolean
	local rank = rankOf(level)
	if rank == nil then
		error(levelError("Logger:IsEnabled", level), 2)
	end
	return rank < RANK.Off and isEnabled(self.Tag, rank)
end

--[[
	Creates a logger whose lines are prefixed with "[tag] ".
]]
function Log.new(tag: string): Logger
	if type(tag) ~= "string" or tag == "" then
		error(string.format("Log.new: tag must be a non-empty string (got %s)", tostring(tag)), 2)
	end
	local state: LoggerState = { Tag = tag }
	return setmetatable(state :: any, LoggerMethods) :: any
end

-- Sets the level for every tag without its own override.
function Log.SetLevel(level: Level)
	local rank = rankOf(level)
	if rank == nil then
		error(levelError("Log.SetLevel", level), 2)
	end
	globalRank = rank
end

-- Overrides the level for one tag; nil removes the override.
function Log.SetTagLevel(tag: string, level: Level?)
	if type(tag) ~= "string" or tag == "" then
		error("Log.SetTagLevel: tag must be a non-empty string", 2)
	end
	if level == nil then
		tagRanks[tag] = nil
		return
	end
	local rank = rankOf(level)
	if rank == nil then
		error(levelError("Log.SetTagLevel", level), 2)
	end
	tagRanks[tag] = rank
end

-- The effective level for `tag` (or the global level when tag is nil).
function Log.GetLevel(tag: string?): Level
	local rank = if tag ~= nil then tagRanks[tag] or globalRank else globalRank
	return LEVEL_BY_RANK[rank]
end

-- Redirects every emitted message to `newSink` (nil restores print/warn output).
function Log.SetSink(newSink: Sink?)
	if newSink ~= nil and type(newSink) ~= "function" then
		error("Log.SetSink: sink must be a function or nil", 2)
	end
	sink = newSink
end

-- Restores the defaults: level "Info", no tag overrides, output to print/warn.
function Log.Reset()
	globalRank = startRank -- (audit 2026-11-13, shared#34) "Info", or the live switch's level outside Studio
	table.clear(tagRanks)
	sink = nil
end

return Log
