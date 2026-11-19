# Round 4 (2026-11-13) perf pass, step 2 (look and behaviour identical): see the comments in the hunks.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestController'
HUNKS = [
    ('local function onStep(dt: number)\n\tlocal banner = toast -- (2026-10-11, quest banner)\n\tif banner ~= nil then\n\t\tlocal ok, err = pcall(function()\n\t\t\tbanner:Step(toastClock or os.clock())\n\t\tend)\n', "-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the banner's and the panel's steps are functions made once (they\n-- were two new closures every Heartbeat); each pcall still covers the same calls (the panel's arguments included)\nlocal function stepBanner(banner: any)\n\tbanner:Step(toastClock or os.clock())\nend\n\nlocal function stepPanel(current: any, dt: number)\n\tcurrent:Step(dt, serverNow(), isShowing())\nend\n\nlocal function onStep(dt: number)\n\tlocal banner = toast -- (2026-10-11, quest banner)\n\tif banner ~= nil then\n\t\tlocal ok, err = pcall(stepBanner, banner)\n"),
    ('\tlocal ok, err = pcall(function()\n\t\tcurrent:Step(dt, serverNow(), isShowing())\n\tend)\n', '\tlocal ok, err = pcall(stepPanel, current, dt)\n'),
]
