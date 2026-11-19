# server_match#45 (Low), the types half: SpecialUseRequest / SpecialActionRequest lose the TargetPosition field nothing
# sends (no client code) and nothing reads (SpecialService only accepted it). Types only: no run-time effect. The
# validators (SpecialService validateUse / validateAction) and RemoteFuzz's two cases drop it in the same push
# (edits_peer/i_sm45_server.py, audit-server's files: pushed only with audit-server's OK).
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Types.Net', [
        ('''<T>AimDirection: Vector3?,
<T>TargetPosition: Vector3?,
}

export type SpecialActionRequest = {
''', '''<T>AimDirection: Vector3?,
}

-- (audit 2026-11-13, Round 5, server_match#45) neither special request carries TargetPosition any more (never sent or read)
export type SpecialActionRequest = {
'''),
        ('''<T>Action: string, -- special-specific ("Throw", "Release", ...)
<T>ClientTime: ServerTime,
<T>AimDirection: Vector3?,
<T>TargetPosition: Vector3?,
}
''', '''<T>Action: string, -- special-specific ("Throw", "Release", ...)
<T>ClientTime: ServerTime,
<T>AimDirection: Vector3?,
}
'''),
    ]),
]
