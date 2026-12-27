"""Print classes from the UE4SS header dump: show_class.py DUMP_DIR [-g REGEX] Class1 Class2 ..."""
import re, sys, pathlib
root = pathlib.Path(sys.argv[1]); args = sys.argv[2:]
rx = None
if args and args[0] == '-g': rx = re.compile(args[1], re.I); args = args[2:]
src = (root / 'Phoenix.hpp').read_text('utf-8', 'replace')
for name in args:
    pat = re.compile(r'^(?:class|struct) ' + re.escape(name) + r'\b.*?^};', re.S | re.M)
    m = pat.search(src)
    if not m:
        for f in root.glob('*.hpp'):
            m = pat.search(f.read_text('utf-8', 'replace'))
            if m: break
    if not m: print('??', name); continue
    lines = m.group().splitlines()
    print('==', lines[0])
    for l in lines[1:]:
        l = re.sub(r'\s*// (0x\w+).*', r' @\1', l.strip())
        if l and (not rx or rx.search(l)): print(' ', l[:200])
