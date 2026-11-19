local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#15 (Medium): MapPaint read PaintFaces case-sensitively and dropped the whole part on an unknown name, while
-- the runtime (Paint.SurfaceMapping.readPaintFaces) takes any case and skips only the unknown name; bots' navigation
-- (Bots.NavBuilder) reads MapPaint, so a "top,front" wall was paintable but not climbable for bots
return "ReplicatedStorage.Shared.Maps.MapPaint", 2999807389, {
{ [==[    TurfGridService (Chat 04) is the authority at runtime; this mirrors its documented rules.
    Owner: Chat 16.]==], [==[    TurfGridService (Chat 04) is the authority at runtime; this mirrors its documented rules.
    (audit 2026-11-12, shared#15) PaintFaces is read like Paint.SurfaceMapping reads it: names in any case, an unknown
    name (or a value that is not a string) skipped and reported, the other faces kept.
    Owner: Chat 16.]==] },
{ [==[local VALID_FACES: { [string]: boolean } = {}
for _, name in MapConventions.Paint.FaceNames do
    VALID_FACES[name] = true
end

--[[
    Parses a PaintFaces attribute ("Top,Front,Back"). Returns the set of face names, or nil and the
    offending token. Whitespace around names is ignored; an empty string means "no faces".
]]
function MapPaint.parseFaceList(value: string): ({ [string]: boolean }?, string?)
    local set: { [string]: boolean } = {}
    for _, token in string.split(value, ",") do
        local name = string.match(token, "^%s*(.-)%s*$") or ""
        if name ~= "" then
            if not VALID_FACES[name] then
                return nil, name
            end
            set[name] = true
        end
    end
    return set, nil
end]==], [==[local FACE_BY_LOWER: { [string]: string } = {} -- (audit 2026-11-12) "top" -> "Top", as SurfaceMapping reads it
for _, name in MapConventions.Paint.FaceNames do
    FACE_BY_LOWER[string.lower(name)] = name
end

--[[
    Parses a PaintFaces attribute ("Top,Front,Back"). Returns the set of face names and the first unknown token, if
    any (skipped, as the runtime skips it). Names in any case; whitespace around names is ignored; an empty string
    means "no faces".
]]
function MapPaint.parseFaceList(value: string): ({ [string]: boolean }?, string?)
    local set: { [string]: boolean } = {}
    local bad: string? = nil
    for _, token in string.split(value, ",") do
        local name = string.match(token, "^%s*(.-)%s*$") or ""
        if name ~= "" then
            local canonical = FACE_BY_LOWER[string.lower(name)]
            if canonical == nil then
                bad = bad or name
            else
                set[canonical] = true
            end
        end
    end
    return set, bad
end]==] },
{ [==[    Returns the list and, when the PaintFaces attribute is malformed, the offending token (the
    list is then empty, matching a registration that rejects the part).]==], [==[    Returns the list and, when the PaintFaces attribute is malformed, the offending token. (audit 2026-11-12) The list
    is what the runtime registers then: a non-string PaintFaces is ignored (every face), an unknown name is skipped.]==] },
{ [==[    local allowed: { [string]: boolean }? = nil
    local attribute = part:GetAttribute(PAINT.PaintFaces)
    if attribute ~= nil then
        if type(attribute) ~= "string" then
            return result, tostring(attribute)
        end
        local parsed, bad = MapPaint.parseFaceList(attribute)
        if parsed == nil then
            return result, bad
        end
        allowed = parsed
    end]==], [==[    local allowed: { [string]: boolean }? = nil
    local badToken: string? = nil
    local attribute = part:GetAttribute(PAINT.PaintFaces)
    if attribute ~= nil then
        if type(attribute) ~= "string" then
            badToken = tostring(attribute)
        else
            allowed, badToken = MapPaint.parseFaceList(attribute)
        end
    end]==] },
{ [==[        })
    end
    return result, nil
end]==], [==[        })
    end
    return result, badToken
end]==] },
}

end)()
return E(path, before, hunks, { Expect = 2714515250 })
