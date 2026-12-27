"""Collects the class dump written by dev/HLDev into decompiled/ui_classes.txt and reports how each interface is operated."""
import re, sys, collections
LOG = "D:/SteamLibrary/steamapps/common/Hogwarts Legacy/Phoenix/Binaries/Win64/ue4ss/UE4SS.log"
s = open(LOG, encoding="utf-8", errors="replace").read()
C = {}
for m in re.finditer(r"CLASS (/Game\S+) < (\S+)\n  P\[(.*?)\]\n  F\[(.*?)\]", s):
    C[m[1].split("/")[-1]] = (m[1], m[2], m[3].split(", "), m[4].split(", "))
with open("D:/moding/HogwartsLegacyAccess/decompiled/ui_classes.txt", "w", encoding="utf-8") as f:
    for n, (p, sup, pr, fn) in sorted(C.items()): f.write(f"CLASS {p} < {sup}\n  P[{', '.join(pr)}]\n  F[{', '.join(fn)}]\n")
print(len(C), "classes", len(re.findall("NOCLASS", s)), "missing", "DONE" if "DUMPDONE3" in s else "running")
print("supers", collections.Counter(v[1] for v in C.values()).most_common(70))
mouse = [n for n, v in C.items() if any(re.search(r"OnMouseButton(Down|Up)|OnMouseEnter", f) for f in v[3]) ]
print("own mouse handling", len(mouse), mouse)
rm = [n for n, v in C.items() if any("MenuReader" in f or f == "ReadMenu" for f in v[3])]
print("menu reader", len(rm))
