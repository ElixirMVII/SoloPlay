"""Check Roblox API names against the Roblox API dump before using them in code.

Usage (from any folder):
    python3 -I tools/api_check.py Class.Member Enum.EnumName.Item ...
    python3 -I tools/api_check.py --dump path/to/Full-API-Dump.json Workspace.Raycast

Prints ok / MISSING / DEPRECATED for each name, follows superclasses, and exits 1
if any name is missing or deprecated.

The dump is not in Git (about 2 MB). Get it once into build/ (gitignored):
    curl -fsSL -o build/Full-API-Dump.json \
        https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Full-API-Dump.json
The dump path is, in order: --dump PATH, the ROBLOX_API_DUMP environment
variable, then build/Full-API-Dump.json in this repository.
"""
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
dump_path = None
if len(args) >= 2 and args[0] == "--dump":
    dump_path = Path(args[1])
    args = args[2:]
elif os.environ.get("ROBLOX_API_DUMP"):
    dump_path = Path(os.environ["ROBLOX_API_DUMP"])
else:
    dump_path = Path(__file__).resolve().parent.parent / "build" / "Full-API-Dump.json"

if not args:
    print(__doc__)
    sys.exit(2)
if not dump_path.is_file():
    print(f"API dump not found: {dump_path}\nSee the download command at the top of this script.")
    sys.exit(2)

DUMP = json.loads(dump_path.read_text(encoding="utf-8"))
classes = {c["Name"]: c for c in DUMP["Classes"]}
enums = {e["Name"]: {i["Name"]: i for i in e["Items"]} for e in DUMP["Enums"]}


def find_member(class_name, member):
    name = class_name
    while name and name in classes:
        c = classes[name]
        for m in c["Members"]:
            if m["Name"] == member:
                return name, m
        name = c.get("Superclass")
    return None, None


bad = 0
for arg in args:
    parts = arg.split(".")
    if len(parts) != (3 if parts[0] == "Enum" else 2):
        print(f"BAD NAME       {arg} (use Class.Member or Enum.EnumName.Item)")
        bad += 1
        continue
    if parts[0] == "Enum":
        _, enum_name, item = parts
        if enum_name not in enums:
            print(f"MISSING enum   {arg}")
            bad += 1
        elif item not in enums[enum_name]:
            print(f"MISSING item   {arg}")
            bad += 1
        else:
            tags = enums[enum_name][item].get("Tags", [])
            flag = "DEPRECATED " if "Deprecated" in tags else ""
            if flag:
                bad += 1
            print(f"{flag or 'ok':<11}    {arg} {tags if tags else ''}")
        continue
    class_name, member = parts
    if class_name not in classes:
        print(f"MISSING class  {arg}")
        bad += 1
        continue
    owner, m = find_member(class_name, member)
    if m is None:
        print(f"MISSING member {arg}")
        bad += 1
        continue
    tags = [t if isinstance(t, str) else json.dumps(t) for t in m.get("Tags", [])]
    security = m.get("Security")
    sec = security if isinstance(security, str) else (security or {}).get("Write") or (security or {}).get("Read")
    flag = "DEPRECATED" if "Deprecated" in tags else "ok"
    if flag != "ok":
        bad += 1
    extra = f" (from {owner})" if owner != class_name else ""
    print(f"{flag:<11}    {arg} [{m['MemberType']}]{extra} {tags if tags else ''} {'security=' + str(security) if security not in (None, 'None', {'Read': 'None', 'Write': 'None'}) else ''}")
print(f"\n{bad} problem(s)")
sys.exit(1 if bad else 0)
