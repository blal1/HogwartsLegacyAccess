"""Search the extracted game texts: loctext.py LANG REGEX [k]   (k: match keys only)"""
import re, struct, sys, pathlib
D = pathlib.Path(__file__).resolve().parent.parent / 'decompiled/data'
def load(lang, kind='MAIN'):
    b = (D / f'{kind}-{lang}.bin').read_bytes(); n, t, _, d, _ = struct.unpack('<5Q', b[32:72]); r = {}
    for i in range(n):
        ko, _, to, _, kl, tl = E = struct.unpack('<6I', b[t+24*i:t+24*i+24])
        r[i] = E
    return b, d, r
def table(lang, kind='MAIN'):
    b, d, r = load(lang, kind); o = {}
    for ko, _, kl, to, _, tl in r.values(): o[b[d+ko:d+ko+kl].decode('utf-8', 'replace')] = b[d+to:d+to+tl].decode('utf-8', 'replace')
    return o
if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8'); rx = re.compile(sys.argv[2], re.I); ko = len(sys.argv) > 3
    for k, v in table(sys.argv[1]).items():
        if rx.search(k) or not ko and rx.search(v): print(k, '=', v[:160].replace('\n', ' '))
