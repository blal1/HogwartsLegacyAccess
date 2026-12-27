"""Checks the names the mod uses against the decompiled game: hook paths, Blueprint classes, fields of puzzle parts.
check_names.py CODE [Name...]   CODE: folder with Phoenix/ and headers/ (scripts/bpdump). With names: prints fields and functions."""
import json, os, pathlib, re, sys
from concurrent.futures import ThreadPoolExecutor
root = pathlib.Path(__file__).resolve().parent.parent
code = pathlib.Path(sys.argv[1]); cache = root / 'build/names.json'

def one(path):
    fields, funcs, cls, parent = [], [], None, None
    with open(path, encoding='utf-8', errors='replace') as f:
        for line in f:
            if line.startswith('function '):
                m = re.match(r'function ([^:]+):(.*?)\((.*)', line)
                if m: funcs.append([m[2], m[3].split(')  //')[0][:200]])
            elif cls is None and 'BlueprintGeneratedClass]' in line:
                m = re.match(r'\[\w+\] (\S+)(?: extends (\S+))?', line)
                if m: cls, parent = m[1], m[2]
            elif line.startswith('  var ') and '>' not in line[:0]:
                m = re.match(r'  var (.*)', line.rstrip())
                fields.append(m[1])
    return cls, dict(path=str(path), parent=parent, fields=fields, funcs=funcs)

def index():
    if cache.exists(): return json.loads(cache.read_text('utf-8'))
    files = [os.path.join(d, f) for d, _, fs in os.walk(code / 'Phoenix') for f in fs if f.endswith('.txt')]
    with ThreadPoolExecutor(8) as ex: got = [r for r in ex.map(one, files, chunksize=200) if r[0]]
    d = {}
    for c, r in got: d.setdefault(c, []).append(r)
    cache.write_text(json.dumps(d), 'utf-8'); return d

def fieldnames(ix, headers, cls):
    out, seen = set(), set()
    while cls and cls not in seen:
        seen.add(cls)
        if cls in ix:
            for r in ix[cls]:
                for f in r['fields']: out.add(f)
            cls = ix[cls][0]['parent']
        else:
            m = re.search(r'^class [AU]%s : public [AU](\w+)\n\{(.*?)^\}' % re.escape(cls), headers, re.S | re.M)
            if not m: break
            out |= {'x ' + n for n in re.findall(r'(\w+);\s+//', m[2])}
            cls = m[1]
    return out
def has(names, f): return any(n == f or n.endswith(' ' + f) for n in names)

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    ix = index(); headers = '\n'.join(p.read_text('utf-8', 'replace') for p in (code / 'headers').glob('*.hpp') if p.stem in ('Phoenix', 'Cognition', 'Engine', 'UMG', 'SceneRig', 'Ambulatory', 'GameScheduler'))
    if len(sys.argv) > 2:
        for n in sys.argv[2:]:
            for r in ix.get(n) or ix.get(n + '_C') or []:
                keep = [f for f in r['fields'] if not re.search('Component>|_C> UI|Curve|Material|Texture|Mesh>|UberGraph|AkAudio|LinearColor|WidgetAnimation|Multicast|_Track|NewTrack', f)]
                print('==', n, r['path'].split('Content')[-1].replace('\\', '/'), 'extends', r['parent'], '\n  ', '; '.join(re.sub(r'(Struct|Object|Array)<', '<', f) for f in keep)[:900])
            if not (ix.get(n) or ix.get(n + '_C')): print('== MISSING', n)
        sys.exit()
    bad = checked = 0
    def fail(*a):
        global bad; bad += 1; print('BAD', *a)
    for p in sorted((root / 'mod/HogwartsLegacyAccess/Scripts').glob('*.lua')):
        s = p.read_text('utf-8')
        consts = dict(re.findall(r'local (\w+) = "((?:/Game|/Script|/ModSupport)[^"]*:)"', s))
        paths = re.findall(r'"((?:/Game|/ModSupport|/Script)/[^":]+:[^"]+)"', s) + [consts[c] + f for c, f in re.findall(r'\b(\w+) \.\. "([\w ]+)"', s) if c in consts]
        for h in paths:
            asset, fn = h.rsplit(':', 1); cls = asset.rsplit('.', 1)[-1]; checked += 1
            if h.startswith('/Script'):
                if not re.search(r'^class [AUI]%s\b.*?^\}' % cls, headers, re.S | re.M): fail(p.name, h)
                continue
            rs = ix.get(cls, [])
            want = asset.rsplit('.', 1)[0].split('/', 2)[-1] + '.txt'
            if not any(r['path'].replace('\\', '/').endswith('/' + want) for r in rs): fail(p.name, 'path', h, [r['path'][-90:] for r in rs])
            elif not any(f[0] == fn for r in rs for f in r['funcs']): fail(p.name, 'function', h)
        for c in set(re.findall(r'"((?:BP|UI_BP|VFX_BP)_\w+_C)"', s)):
            checked += 1
            if c not in ix: fail(p.name, 'class', c)
        for c, rest in re.findall(r'\{ class = "(\w+)"([^\n]*)', s):
            if c not in ix: continue
            names = fieldnames(ix, headers, c)
            wanted = re.findall(r'(?:done|gone) = "([^"]+)"', rest) + re.findall(r'\{ "([^"]+)", (?:true|false),', rest)
            for m in re.findall(r'(?:count|fields) = \{([^}]*)\}', rest): wanted += re.findall(r'"([^"]+)"', m)
            for f in wanted:
                checked += 1
                if not has(names, f): fail(p.name, c, 'field', f)
    print(checked, 'names checked,', bad, 'bad'); sys.exit(bad > 0)
