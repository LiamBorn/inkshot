--!strict
--[[
	ArgTypes: every admin argument type, { [TypeName]: ArgType }. Each type is a child ModuleScript of this
	one; the child `Support` holds their shared helpers and is not a type.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5 (+ the clarifications there).

	ArgType = {
		Prompt: string,                                        -- default prompt label
		Rest: boolean,                                         -- true: takes the rest of the typed line (Text)
		Suggest: (text, def, env) -> { Row },                  -- client: every candidate, in base order
		Encode: (value, def, slots?) -> (wire?, reason?),      -- client: Row.Value -> wire value(s), or nil + why
		Parse: (raw, def, env) -> (boolean, any),              -- server: (true, value) | (false, reason)
	}
	Row = { Label, Value, Dim?, Reason?, Aliases? }. Suggest does not filter by `text` (PanelModel ranks);
	types built from the typed text (Number, Duration, Text, User, typed ids) add a row for it.
	Pure and frozen: requiring this has no side effects, and every lookup comes from `env`.
]]

local Support = require(script.Support)

local ArgTypes: { [string]: Support.ArgType } = {
	Player = require(script.Player),
	Players = require(script.Players),
	Number = require(script.Number),
	Duration = require(script.Duration),
	Text = require(script.Text),
	Choice = require(script.Choice),
	Item = require(script.Item),
	Weapon = require(script.Weapon),
	Map = require(script.Map),
	Mode = require(script.Mode),
	Team = require(script.Team),
	User = require(script.User),
	Confirm = require(script.Confirm),
}

return table.freeze(ArgTypes)
