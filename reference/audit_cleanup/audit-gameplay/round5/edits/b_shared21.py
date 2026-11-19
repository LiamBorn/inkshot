# shared#21 (Low): require-time work moves into the first call. Same results; a missing paint message name now fails at
# the first live transport instead of taking PaintService / PaintController's require down. KeyBinds line 734
# (`published = current()`) stays: it records the keys in force at load, the baseline Changed compares against, which a
# deferred read could not reproduce; it is one table pick, no loop.
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Paint.PaintTransport', [
        ('''for _, name in MESSAGES do
<T>assert(Remotes[name] ~= nil, "PaintTransport: message " .. name .. " is missing from Remotes")
end
''', '''-- (audit 2026-11-13, Round 5, shared#21) checked by the first live transport, not at require time: a name missing from
-- Remotes still fails loudly, without taking PaintService / PaintController's require down with it
local messagesChecked = false
local function checkMessages()
<T>if messagesChecked then
<T><T>return
<T>end
<T>for _, name in MESSAGES do
<T><T>assert(Remotes[name] ~= nil, "PaintTransport: message " .. name .. " is missing from Remotes")
<T>end
<T>messagesChecked = true
end
'''),
        ('''function PaintTransport.Server(): ServerTransport
<T>local server = Net.Server
''', '''function PaintTransport.Server(): ServerTransport
<T>checkMessages()
<T>local server = Net.Server
'''),
        ('''function PaintTransport.Client(): ClientTransport
<T>local client = Net.Client
''', '''function PaintTransport.Client(): ClientTransport
<T>checkMessages()
<T>local client = Net.Client
'''),
    ]),
    (S + 'Networking.RequestSchemas', [
        ('''<T>Shared/Config/TitleConfig id (TITLE_ID_LENGTH); TitleService checks it is a title the player owns, and Developer.
]]
local TITLE_ID_LENGTH = (function(): number
<T>local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
<T>local longest = 1
<T>for _, entry in TitleConfig.List do
<T><T>longest = math.max(longest, #entry.Id)
<T>end
<T>return longest
end)()
''', '''<T>Shared/Config/TitleConfig id; TitleService checks it is a title the player owns, and Developer.
<T>(audit 2026-11-13, Round 5, shared#21) The longest id is read on the first check, not at require time.
]]
local equipTitleSchema: Validator? = nil
local function equipTitle(value: any): (boolean, string?)
<T>local schema = equipTitleSchema
<T>if schema == nil then
<T><T>local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
<T><T>local longest = 1
<T><T>for _, entry in TitleConfig.List do
<T><T><T>longest = math.max(longest, #entry.Id)
<T><T>end
<T><T>schema = Schema.table({ TitleId = Schema.string({ minLength = 0, maxLength = longest }) })
<T><T>equipTitleSchema = schema
<T>end
<T>return (schema :: Validator)(value)
end
'''),
        ('''<T>RequestEquipTitle = Schema.table({ TitleId = Schema.string({ minLength = 0, maxLength = TITLE_ID_LENGTH }) }),
''', '''<T>RequestEquipTitle = equipTitle, -- (audit 2026-11-13, shared#21) the same schema, built on the first check
'''),
    ]),
    (S + 'Input.KeyBinds', [
        ('''-- Keyboard KeyCodes only: no Unknown, no pad buttons / sticks / d-pad (1000 and up), no legacy World keys.
local KEYS: { [string]: Enum.KeyCode } = {}
for _, item in Enum.KeyCode:GetEnumItems() do
<T>local name = item.Name
<T>if item.Value > 0 and item.Value < 1000 and string.sub(name, 1, 5) ~= "World" then
<T><T>KEYS[name] = item
<T>end
end
''', '''-- Keyboard KeyCodes only: no Unknown, no pad buttons / sticks / d-pad (1000 and up), no legacy World keys.
-- (audit 2026-11-13, Round 5, shared#21) built on the first lookup, not at require time
local keyTable: { [string]: Enum.KeyCode }? = nil
local function keys(): { [string]: Enum.KeyCode }
<T>local found = keyTable
<T>if found == nil then
<T><T>local built: { [string]: Enum.KeyCode } = {}
<T><T>for _, item in Enum.KeyCode:GetEnumItems() do
<T><T><T>local name = item.Name
<T><T><T>if item.Value > 0 and item.Value < 1000 and string.sub(name, 1, 5) ~= "World" then
<T><T><T><T>built[name] = item
<T><T><T>end
<T><T>end
<T><T>keyTable = built
<T><T>found = built
<T>end
<T>return found :: { [string]: Enum.KeyCode }
end
'''),
        ('<T>return type(name) == "string" and (KEYS[name] ~= nil or MOUSE[name] ~= nil)',
         '<T>return type(name) == "string" and (keys()[name] ~= nil or MOUSE[name] ~= nil)'),
        ('<T>return KEYS[name] or MOUSE[name]', '<T>return keys()[name] or MOUSE[name]'),
        ('<T><T>return if KEYS[name] ~= nil then name else nil', '<T><T>return if keys()[name] ~= nil then name else nil'),
        ('<T><T><T>local key = KEYS[name]', '<T><T><T>local key = keys()[name]'),
        ('<T><T><T><T><T>table.insert(entry.Keys, KEYS[name])', '<T><T><T><T><T>table.insert(entry.Keys, keys()[name])'),
    ]),
]
