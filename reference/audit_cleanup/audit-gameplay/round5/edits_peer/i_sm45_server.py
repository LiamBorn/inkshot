# server_match#45 (Low), the validators half (audit-server's files; moved into edits/ only with audit-server's OK):
# SpecialService's validateUse / validateAction stop accepting TargetPosition (an extra field is then refused like any
# other: no client sends it), and RemoteFuzz drops its two TargetPosition cases (they would now be extra fields).
EDITS = [
    ('ServerScriptService.Server.Services.SpecialService', [
        ('''<T>AimDirection = Schema.optional(Schema.unitVector()),
<T>TargetPosition = Schema.optional(Schema.vector3()),
})
''', '''<T>AimDirection = Schema.optional(Schema.unitVector()),
<T>-- (audit 2026-11-13, server_match#45) TargetPosition dropped: never sent or read
})
'''),
        ('''<T>AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),
<T>TargetPosition = Schema.optional(Schema.vector3()),
})
''', '''<T>AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),
})
'''),
    ]),
    ('ServerStorage.Tests.QA.Integration.RemoteFuzz.spec', [
        ('''<T><T><T>field("AimDirection", "unit", Vector3.new(0, 0, -1), true),
<T><T><T>field("TargetPosition", "vector", Vector3.zero, true),
''', '''<T><T><T>field("AimDirection", "unit", Vector3.new(0, 0, -1), true),
'''),
        ('''<T><T><T>field("AimDirection", "vector", Vector3.new(0, 0, -1), true),
<T><T><T>field("TargetPosition", "vector", Vector3.zero, true),
''', '''<T><T><T>field("AimDirection", "vector", Vector3.new(0, 0, -1), true),
'''),
    ]),
]
