# shared#20 (Low): CLOSED as not a bug (2026-11-14, after the lead's full suite). The six empty requests keep the
# ClientReady payload type. Their validators accept exactly that shape ({ ClientVersion: string? }: RespawnNowRules,
# Slide, SocialSchemas.LeaveQueue (MatchLoadedIn's too), PaintTransport), and Damage/NoClientDamage, Match/RespawnNow
# and Movement/Slide pin it. The 00:01Z rename to an `Empty` type (Remotes, Types.Net, a PaintTransport comment) is
# undone by the fix push; Types.Net keeps a note for the next reader instead. Remotes' Payload is read by specs only
# (Net checks Direction, Reliability and RateLimit; validators are keyed by message name), so the wire never changed.
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Types.Net', [
        ('''export type ClientReady = { ClientVersion: string? }
''', '''export type ClientReady = { ClientVersion: string? }
-- (audit 2026-11-14, shared#20: not a bug) also the payload of the empty requests RequestCancelSuperJump,
-- RequestLeaveQueue, MatchLoadedIn, RequestPaintSnapshot, RequestRespawnNow and RequestSlide: the client sends {},
-- and the validators that check them accept this shape, the optional ClientVersion included
'''),
    ]),
]
