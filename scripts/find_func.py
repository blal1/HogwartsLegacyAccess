"""Function signatures (with return types) from UE4SS_ObjectDump.txt: find_func.py DUMP REGEX [REGEX...] matched on 'path.Class:Func'."""
import re, sys
dump, rxs = sys.argv[1], [re.compile(r, re.I) for r in sys.argv[2:]]
line = re.compile(r'^\[\w+\] (\w+) (\S+?)(?: \[|$)(.*)')
cur = None; out = []
for l in open(dump, encoding='utf-8', errors='replace'):
    m = line.match(l)
    if not m: continue
    kind, path = m.group(1), m.group(2)
    if kind == 'Function':
        cur = None
        if any(r.search(path) for r in rxs): cur = [path, []]; out.append(cur)
    elif cur and kind.endswith('Property') and path.startswith(cur[0] + ':'):
        n = path[len(cur[0]) + 1:]
        if ':' not in n and not n.startswith(('CallFunc_', 'K2Node_', 'Temp_')): cur[1].append(f'{n}:{kind[:-8]}')
for p, a in sorted(out, key=lambda x: x[0]): print(p, '(' + ', '.join(a) + ')')
