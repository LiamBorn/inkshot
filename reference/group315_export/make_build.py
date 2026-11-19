#!/usr/bin/env python3
"""Writes build.lua (run in Studio's command bar / execute_luau) from build.template.lua + spec.json."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))
spec = json.dumps(json.load(open(os.path.join(here, 'spec.json'))), separators=(',', ':'), ensure_ascii=False)
assert ']==]' not in spec
src = open(os.path.join(here, 'build.template.lua')).read().replace('__SPEC__', spec)
open(os.path.join(here, 'build.lua'), 'w').write(src)
print(len(src), 'bytes')
