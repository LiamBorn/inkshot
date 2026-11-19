# shared#27 (Low): the four paint-code guards. No live case reaches them (the callers check first); valid input gives
# the same results. DecodeSnapshotOwners checks its arguments (it promises never to throw); ApplySnapshot leaves the
# grid untouched on EVERY failure (a copy of the owners goes back in when the loaded hash does not match: one buffer
# copy per snapshot, a reload only on a mismatch); FaceToCell clamps NaN like any other out-of-range value; ApplyRecord
# refuses a non-finite position like its other bad fields.
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Paint.PaintCodec', [
        ('''-- Decodes the owner runs into a new buffer of `totalCells` bytes. Never throws.
function PaintCodec.DecodeSnapshotOwners(data: buffer, totalCells: number): (buffer?, string?)
<T>local length = buffer.len(data)
''', '''-- Decodes the owner runs into a new buffer of `totalCells` bytes. Never throws.
function PaintCodec.DecodeSnapshotOwners(data: buffer, totalCells: number): (buffer?, string?)
<T>-- (audit 2026-11-13, Round 5, shared#27) the arguments are checked too (a cell count is an integer a buffer can hold)
<T>if typeof(data) ~= "buffer" then
<T><T>return nil, "snapshot is not a buffer"
<T>end
<T>if type(totalCells) ~= "number" or not (totalCells >= 0 and totalCells <= MAX_SNAPSHOT_CELLS) or totalCells % 1 ~= 0 then
<T><T>return nil, "cell count out of range"
<T>end
<T>local length = buffer.len(data)
'''),
        ('''local SNAPSHOT_HEADER = 17
''', '''local SNAPSHOT_HEADER = 17
local MAX_SNAPSHOT_CELLS = 2 ^ 26 -- (audit 2026-11-13, shared#27) a 64 MB owner buffer: far above any real map
'''),
        ('''<T>Loads a snapshot into `grid` after checking that it was taken from the same layout. On success the
<T>grid's owners, coverage counts and hash equal the sender's. Returns (false, reason) otherwise; the
<T>grid is left untouched unless the final hash check fails.
]]''', '''<T>Loads a snapshot into `grid` after checking that it was taken from the same layout. On success the
<T>grid's owners, coverage counts and hash equal the sender's. Returns (false, reason) otherwise; the
<T>grid is left untouched (audit 2026-11-13, shared#27: also when the final hash check fails, which put the
<T>previous owners back).
]]'''),
        ('''<T>grid:LoadOwners(owners)
<T>if grid:GetHash() ~= header.GridHash then
<T><T>return false, "grid hash mismatch after load"
<T>end
''', '''<T>-- (audit 2026-11-13, Round 5, shared#27) keep a copy of the owners in force, put back on a hash mismatch
<T>local previous = buffer.create(math.max(1, header.TotalCells))
<T>buffer.copy(previous, 0, grid:GetOwnersBuffer(), 0, header.TotalCells)
<T>grid:LoadOwners(owners)
<T>if grid:GetHash() ~= header.GridHash then
<T><T>grid:LoadOwners(previous)
<T><T>return false, "grid hash mismatch after load"
<T>end
'''),
    ]),
    (S + 'Paint.SurfaceMapping', [
        ('''-- Cell containing face coordinates (u, v), clamped to the grid (INKWAVE sample semantics).
function SurfaceMapping.FaceToCell(def: SurfaceDef, u: number, v: number): (number, number)
<T>local i = floor(u * def.InvCellU)
<T>local j = floor(v * def.InvCellV)
<T>if i < 0 then
<T><T>i = 0
<T>elseif i >= def.CellsU then
<T><T>i = def.CellsU - 1
<T>end
<T>if j < 0 then
<T><T>j = 0
''', '''-- Cell containing face coordinates (u, v), clamped to the grid (INKWAVE sample semantics).
-- (audit 2026-11-13, Round 5, shared#27) NaN clamps to 0 like any other out-of-range value (`not (x >= 0)`).
function SurfaceMapping.FaceToCell(def: SurfaceDef, u: number, v: number): (number, number)
<T>local i = floor(u * def.InvCellU)
<T>local j = floor(v * def.InvCellV)
<T>if not (i >= 0) then
<T><T>i = 0
<T>elseif i >= def.CellsU then
<T><T>i = def.CellsU - 1
<T>end
<T>if not (j >= 0) then
<T><T>j = 0
'''),
    ]),
    (S + 'Paint.TurfGrid', [
        ('''<T>local position = record.Position
<T>if typeof(position) ~= "Vector3" then
<T><T>error("TurfGrid:ApplyRecord: Position must be a Vector3", 3)
<T>end
''', '''<T>local position = record.Position
<T>if typeof(position) ~= "Vector3" then
<T><T>error("TurfGrid:ApplyRecord: Position must be a Vector3", 3)
<T>end
<T>-- (audit 2026-11-13, Round 5, shared#27) and finite, like Radius: NaN or infinity would reach the cell maths
<T>local px, py, pz = position.X, position.Y, position.Z
<T>if not (px > -math.huge and px < math.huge and py > -math.huge and py < math.huge and pz > -math.huge and pz < math.huge) then
<T><T>error("TurfGrid:ApplyRecord: Position must be a finite Vector3", 3)
<T>end
'''),
    ]),
]
