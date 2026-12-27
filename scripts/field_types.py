"""Writes Tests/types.lua: kind of every game field and function result the mod names, for Tests/chaos.lua.
field_types.py CODE   CODE: folder of the decompiled game (headers/). Needs build/names.json (check_names.py)."""
import collections, json, pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
used = set()
for p in (root / 'mod/HogwartsLegacyAccess/Scripts').glob('*.lua'):
    s = p.read_text('utf-8'); used |= set(re.findall(r'[.:](\w+)', s)) | set(re.findall(r'"([\w# ]+)"', s))
votes = collections.defaultdict(collections.Counter)
def kind(t):
    if t.startswith('Bool') or t == 'bool': return 'bool'
    if re.match(r'(Float|Int|Byte|Enum|float|u?int|double|E[A-Z]|TEnumAsByte)', t): return 'number'
    if re.match(r'(Str|Name|Text|FString|FName|FText)\b', t): return 'text'
    if re.match(r'(Array|TArray)', t): return 'array ' + (kind(t.split('<', 1)[1]) if '<' in t else 'object')
    return 'object'
for rs in json.loads((root / 'build/names.json').read_text('utf-8')).values():
    for r in rs:
        for f in r['fields']:
            t, _, n = f.rpartition(' ')
            if n in used: votes[n][kind(t)] += 1
for h in ('Phoenix', 'Cognition', 'Engine', 'UMG', 'SceneRig', 'Ambulatory', 'GameScheduler'):
    for t, n in re.findall(r'^    ([\w<>:, *]+?)\*? (\w+);\s+//', (pathlib.Path(sys.argv[1]) / 'headers' / (h + '.hpp')).read_text('utf-8', 'replace'), re.M):
        if n in used: votes[n][kind(re.sub(r'^(class|struct|enum class) ', '', t))] += 1
for n in used - set(votes):  # functions: the dump has no result types, so by name
    if re.match(r'(Is[A-Z]|Can[A-Z]|Has[A-Z]|InCombat|Get\w*(Enabled|Show)|DoesP)', n): votes[n]['bool'] += 1
    elif re.match(r'Get\w*(Count|Num\w*|Percent\w*|Max\w*|Distance|Degrees|Amount|Z|Index|Time\w*|Bars|Hour\w*|Minute\w*|Season|Visibility|State|Error|Meter|Elapsed|Level)$', n): votes[n]['number'] += 1
    elif re.match(r'Get\w*(Name|Id|ID|Text|Language)$|PhoenixTranslate|ReplaceInput|GetDbId', n): votes[n]['text'] += 1
for n, k in {'FocusInputPriority': 'number', 'ScreenType': 'number', 'GetChildrenCount': 'number', 'GatherMenuReaderStrings': 'array text'}.items(): votes[n] = collections.Counter({k: 1})
# Arguments of the hooked Blueprint functions.
ix, hooks = json.loads((root / 'build/names.json').read_text('utf-8')), {}
for p in (root / 'mod/HogwartsLegacyAccess/Scripts').glob('*.lua'):
    s = p.read_text('utf-8'); consts = dict(re.findall(r'local (\w+) = "(/Game[^"]*:)"', s))
    for h in re.findall(r'"(/Game/[^":]+:[^"]+)"', s) + [consts[c] + f for c, f in re.findall(r'\b(\w+) \.\. "([\w ]+)"', s) if c in consts]:
        cls, fn = h.rsplit(':', 1)[0].rsplit('.', 1)[-1], h.rsplit(':', 1)[1]
        for r in ix.get(cls, []):
            for n, a in r['funcs']:
                if n == fn and a: hooks[h] = [kind(x.strip()) for x in re.split(r', (?=\w+[< ])', a)]
out = ['-- Made by scripts/field_types.py', 'return {'] + ['  [%s] = "%s",' % (json.dumps(n), c.most_common(1)[0][0]) for n, c in sorted(votes.items())] + ['  [%s] = { %s },' % (json.dumps(h), ', '.join(map(json.dumps, a))) for h, a in sorted(hooks.items())] + ['}']
(root / 'Tests/types.lua').write_text('\n'.join(out) + '\n', 'utf-8', newline='\n')
print(len(votes), len(hooks))
