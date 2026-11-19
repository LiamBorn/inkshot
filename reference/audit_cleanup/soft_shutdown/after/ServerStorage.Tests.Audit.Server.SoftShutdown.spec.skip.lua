--!strict
-- (soft-shutdown rollback) the soft shutdown this spec pinned was rolled back (ShutdownChain and Bootstrap restored);
-- kept as a skip (no deletions). SoftShutdown itself stays, unused.
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
	t.skip("SoftShutdown.spec: the soft shutdown was rolled back", function() end)
end
