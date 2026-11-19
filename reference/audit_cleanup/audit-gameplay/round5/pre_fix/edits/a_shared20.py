# shared#20 (Low): six empty-payload requests named the ClientReady payload type ({ ClientVersion: string? }). Docs and
# types only: Remotes' Payload field is a type name nothing reads at run time; every validator is unchanged.
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Types.Net', [
        ('''export type ClientReady = { ClientVersion: string? }
''', '''export type ClientReady = { ClientVersion: string? }

-- (audit 2026-11-13, Round 5, shared#20) a request with no fields (the client sends {}): RequestCancelSuperJump,
-- RequestLeaveQueue, MatchLoadedIn, RequestPaintSnapshot, RequestRespawnNow, RequestSlide (they named ClientReady before)
export type Empty = {}
'''),
    ]),
    (S + 'Networking.Remotes', [
        ('RequestCancelSuperJump = c2s("ClientReady",', 'RequestCancelSuperJump = c2s("Empty",'),
        ('RequestLeaveQueue      = c2s("ClientReady",', 'RequestLeaveQueue      = c2s("Empty",'),
        ('MatchLoadedIn          = c2s("ClientReady",', 'MatchLoadedIn          = c2s("Empty",'),
        ('RequestPaintSnapshot   = c2s("ClientReady",', 'RequestPaintSnapshot   = c2s("Empty",'),
        ('RequestRespawnNow      = c2s("ClientReady",', 'RequestRespawnNow      = c2s("Empty",'),
        ('RequestSlide           = c2s("ClientReady",', 'RequestSlide           = c2s("Empty",'),
    ]),
    (S + 'Paint.PaintTransport', [
        ('''-- RequestPaintSnapshot carries a ClientReady payload: { ClientVersion: string? } (the client sends {}).
''', '''-- RequestPaintSnapshot carries an empty payload (Types/Net Empty since audit shared#20; the client sends {}); an optional
-- ClientVersion is still accepted, as before.
'''),
    ]),
]
