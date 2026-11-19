# client_ui_lobby#31, round 4 perf (2026-11-13): call() keeps the first two results of its pcall without a table
# (the frame step calls the binder every frame). The PerfProbe.Wrap on the step stays.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController'
HUNKS = [
    ('\tlocal result = table.pack(pcall(fn, target, ...))\n\tif not result[1] then\n\t\twarnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result[2]))\n\t\treturn nil\n\tend\n\treturn result[2]\n', '\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the first two results without a table (the frame step calls\n\t-- this every frame): the same pcall, the same warning, the same result\n\tlocal ok, result = pcall(fn, target, ...)\n\tif not ok then\n\t\twarnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result))\n\t\treturn nil\n\tend\n\treturn result\n'),
]
