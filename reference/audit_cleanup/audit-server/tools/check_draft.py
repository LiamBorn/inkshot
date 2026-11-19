#!/usr/bin/env python3
"""Offline check of a draft batch (no Studio): python3 tools/check_draft.py tools/draft_<name>.py

A draft is a Python file defining
  NAME        short tag, e.g. "D1"
  JOBS        [(instance_path, base_dir, [(old, new), ...]), ...]   base_dir: "after" | "pulled_w2" | "pull" | "tests"
              (the NEWEST copy of the script: after/ > pulled_w2/ > pull/ > pulled_2112/; tests/ for specs not in after/)
  NEW_MODULES [(parent_path, name, source), ...]                    new ModuleScripts (specs under
              "ServerStorage.Tests.Audit.Server", name "<X>.spec")
Text uses "⇥" for every tab. Each `old` must match EXACTLY ONCE in the running text of its script (hunks apply in order);
no hunk may start with a newline; the base must not contain "⇥". The check applies every hunk, writes the results to
staged_<name>/ and the Studio batch to the scratchpad (batch_<NAME>.lua), and prints each script's
before -> after checksum. It does NOT compile Luau: read your own hunks carefully (balanced ends, --!strict kept).
"""
import importlib.util, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "make_batch_m.py"), encoding="utf-8").read()
ns: dict = {"__file__": os.path.join(HERE, "make_batch_m.py")}
exec(src[: src.index('\nif __name__ == "__main__":')], ns)
build = ns["build"]

path = sys.argv[1]
spec = importlib.util.spec_from_file_location("draft", path)
draft = importlib.util.module_from_spec(spec)
spec.loader.exec_module(draft)  # type: ignore
name = draft.NAME
build(name, "staged_" + name.lower(), f"batch_{name}.lua", draft.JOBS, getattr(draft, "NEW_MODULES", []), getattr(draft, "GATES", []))
