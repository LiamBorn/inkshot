-- path: ServerScriptService.Server.Services.QuestService.QuestTracker
-- server_meta#13: an admin "complete" then "reroll" paid the same slot again and again; a paid quest never rerolls.
return {
	{ [==[⇥⇥if pay ~= nil and (current.Paid == true or current.Progress >= current.Target) then
⇥⇥⇥result = "AlreadyDone"
⇥⇥⇥return
⇥⇥end]==], [==[⇥⇥-- (audit 2026-11-12, server_meta#13) a paid quest is never rerolled, by an admin either (complete then reroll paid
⇥⇥-- the slot again and again); the Quest Reroll consumable also skips a finished one
⇥⇥if current.Paid == true or (pay ~= nil and current.Progress >= current.Target) then
⇥⇥⇥result = "AlreadyDone"
⇥⇥⇥return
⇥⇥end]==] },
}
