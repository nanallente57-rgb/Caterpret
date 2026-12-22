"""Puts the app's settings back the way they were: restore.py <defaults export> <domain>"""
import plistlib, subprocess, sys
now = lambda: plistlib.loads(subprocess.run(["defaults", "export", sys.argv[2], "-"], capture_output=True, check=True).stdout)
a, b = plistlib.load(open(sys.argv[1], "rb")), now()
for k in a.keys() | b.keys():
    if a.get(k) == b.get(k): continue
    if k not in a: subprocess.run(["defaults", "delete", sys.argv[2], k], check=True)
    elif kind := {str: "-string", bool: "-bool", int: "-int", float: "-float"}.get(type(a[k])): subprocess.run(["defaults", "write", sys.argv[2], k, kind, str(a[k])], check=True)
    else: print("not restored:", k)
b = now(); print("settings differ:", [k for k in a.keys() | b.keys() if a.get(k) != b.get(k)])
