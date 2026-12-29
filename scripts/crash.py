#!/usr/bin/env python3
"""Arată pe scurt un raport de închidere .ips: motivul și apelurile firului căzut."""
import json, sys
t = open(sys.argv[1]).read(); d = json.loads(t[t.index("\n") + 1:])
print("== raport", sys.argv[1].split("/")[-1], d.get("exception"), d.get("termination"), d.get("asi"))
for th in d.get("threads", []):
    if not th.get("triggered"): continue
    for f in th["frames"][:25]:
        im = d["usedImages"][f["imageIndex"]] if f.get("imageIndex") is not None else {}
        print("  ", im.get("name"), f.get("symbol"), f.get("symbolLocation"), f.get("sourceFile", ""), f.get("sourceLine", ""), hex(f.get("imageOffset", 0)))
