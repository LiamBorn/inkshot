#!/usr/bin/env python3
"""specs/<Name>.spec.lua -> push/call_<Name>.lua: `local SRC = "..." return _G.ALU.spec(name, SRC, sum, len)`."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hunks import lua_long, checksum
path = sys.argv[1]
name = os.path.basename(path)[:-len(".lua")]
data = open(path, "rb").read()
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, "push", "call_" + name.replace(".spec", "") + ".lua")
open(out, "w").write("local SRC = " + lua_long(data.decode("utf-8")) + "\nreturn _G.ALU.spec(" + lua_long(name) + ", SRC, %d, %d)\n" % (checksum(data), len(data)))
print(name, len(data), checksum(data), out)
