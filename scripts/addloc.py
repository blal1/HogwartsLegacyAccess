"""Adds or replaces texts in the 13 language files. Input file: a block per key,
  KEY<TAB>comment
  en text ... (one line per language, order of LANGS)
Blocks are separated by an empty line."""
import pathlib, re, sys
LANGS = ["en", "fr", "de", "es", "it", "pt", "pl", "ru", "ja", "ko", "zh-cn", "zh-tw", "ar"]
root = pathlib.Path(__file__).resolve().parent.parent / "mod/HogwartsLegacyAccess/Localization"
new = {l: {} for l in LANGS}
for block in re.split(r"\n\s*\n", pathlib.Path(sys.argv[1]).read_text("utf-8").strip()):
    head, *lines = block.split("\n")
    key, _, comment = head.partition("\t")
    if len(lines) != len(LANGS): sys.exit(f"{key}: {len(lines)} lines")
    want = sorted(re.findall(r"\{\d\}", lines[0]))
    for l, t in zip(LANGS, lines):
        if sorted(re.findall(r"\{\d\}", t)) != want or "\t" in t or not t.strip(): sys.exit(f"{key} {l}: bad text")
        new[l][key] = (t.strip(), comment)
for l in LANGS:
    p = root / l / "Mod.txt"; raw = p.read_bytes(); bom = raw[:3] == b"\xef\xbb\xbf"
    rows = raw.decode("utf-8-sig").replace("\r\n", "\n").rstrip("\n").split("\n"); todo = dict(new[l])
    for i, r in enumerate(rows):
        k = r.split("\t")[0]
        if k in todo: rows[i] = "\t".join((k, *todo.pop(k)))
    rows += ["\t".join((k, *v)) for k, v in todo.items()]
    p.write_bytes((b"\xef\xbb\xbf" if bom else b"") + ("\n".join(rows) + "\n").encode("utf-8"))
print(len(new["en"]), "texts in", len(LANGS), "languages")
