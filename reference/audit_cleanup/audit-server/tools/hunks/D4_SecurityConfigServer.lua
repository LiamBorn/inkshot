-- path: ReplicatedStorage.Shared.Config.SecurityConfig
-- (applied to a COPY: tools/make_security_config.py writes after/ServerScriptService.Server.Services.SecurityService.SecurityConfig.lua)
-- D4 (shared#2, server_meta#7): the server-only copy under SecurityService, and a kick needs two kinds of evidence.
return {
	{ [==[⇥SecurityConfig — suspicion scoring and graded actions for SecurityService (server only in effect;
⇥it lives in Shared/Config with the other configs).]==], [==[⇥SecurityConfig — suspicion scoring and graded actions for SecurityService.
⇥(audit 2026-11-12, D4 / shared#2) SERVER ONLY: it moved from ReplicatedStorage.Shared.Config to
⇥ServerScriptService.Server.Services.SecurityService.SecurityConfig, so clients no longer read the scoring rules (which
⇥behaviour is never punished, the kick thresholds, the validation slacks). Every reader is a server module.]==] },
	{ [==[⇥  total score AND this evidence score, so latency artefacts alone can never kick anyone.]==], [==[⇥  total score AND this evidence score, so latency artefacts alone can never kick anyone.
⇥* (audit 2026-11-12, D4 / server_meta#7) Two kinds of evidence: Kick's MinHardCategories = 2 evidence categories, each
⇥  with at least HardCategoryMin of (decayed) evidence, unless one of CertainCategories has that much (a server->client
⇥  remote fired, a debug command from a non-admin: the shipped client never does either). One rule's reports alone (a
⇥  mashed button's rate limit promoted to a flood, one buggy payload, a teleport) stop at Ignore.]==] },
	{ [==[local Immutable = require(script.Parent.Parent.Core.Immutable)]==], [==[local Immutable = require(game:GetService("ReplicatedStorage").Shared.Core.Immutable)]==] },
	{ [==[⇥MinHard: number?, -- ... when the evidence score is at least this too]==], [==[⇥MinHard: number?, -- ... when the evidence score is at least this too
⇥MinHardCategories: number?, -- (audit 2026-11-12) ... from at least this many evidence categories (CertainCategories: one)]==] },
	{ [==[⇥NonEvidenceCap: number?, -- (2026-10-12) most the Hard = false classes add up to together (nil: no cap)]==], [==[⇥NonEvidenceCap: number?, -- (2026-10-12) most the Hard = false classes add up to together (nil: no cap)
⇥CertainCategories: { string }?, -- (audit 2026-11-12) one of these alone may meet MinHardCategories
⇥HardCategoryMin: number?, -- (audit 2026-11-12) the decayed evidence a category needs to count as one (default 10)]==] },
	{ [==[⇥NonEvidenceCap = 45,]==], [==[⇥NonEvidenceCap = 45,
⇥-- (audit 2026-11-12, D4 / server_meta#7) the categories certain enough to kick alone, and what a category needs to count
⇥CertainCategories = { "Net.Direction", "Security.DebugCommand" },
⇥HardCategoryMin = 10,]==] },
	{ [==[⇥⇥{ Name = "Kick", Enter = 140, MinHard = 60, Exit = 100 },]==], [==[⇥⇥{ Name = "Kick", Enter = 140, MinHard = 60, MinHardCategories = 2, Exit = 100 }, -- (audit 2026-11-12) two kinds]==] },
}
