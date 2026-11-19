local v = game:GetService("ServerStorage").DevTools:FindFirstChild("AuditServerUpload_undo_37")
assert(v ~= nil, "nothing uploaded")
local s = v.Value
local h = 0
for k = 1, #s do h = (h * 31 + string.byte(s, k)) % 4294967296 end
assert(#s == 52299 and h == 739597471, string.format("upload mismatch: %d bytes %d (want 52299 739597471)", #s, h))
local fn, err = loadstring(s)
assert(fn ~= nil, "does not compile: " .. tostring(err))
return fn()
