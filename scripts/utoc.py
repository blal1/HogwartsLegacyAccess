"""List asset paths of the game's IoStore containers: utoc.py REGEX"""
import glob, re, struct, sys
P = r'D:/SteamLibrary/steamapps/common/Hogwarts Legacy/Phoenix/Content/Paks/*.utoc'
def files(path):
    b = open(path, 'rb').read(); hs, n, cb, cbs, mc, ml, cbsz, ds = struct.unpack('<8I', b[20:52])
    flags = b[80]
    if not flags & 8: return
    seeds, = struct.unpack('<I', b[84:88]); without, = struct.unpack('<I', b[96:100]) if b[16] >= 4 else (0,)
    p = hs + n*12 + n*10 + (seeds + without)*4*(b[16] >= 4) + cb*cbs + mc*ml
    if flags & 4: s, = struct.unpack('<I', b[p:p+4]); p += 4 + 2*s + 20*cb
    d = b[p:p+ds]; o = 0
    def fs():
        nonlocal o; n, = struct.unpack_from('<i', d, o); o += 4
        s = d[o:o+n-1].decode('latin1') if n >= 0 else d[o:o-2*n-2].decode('utf-16le'); o += abs(n)*(1 if n >= 0 else 2); return s
    def arr(k):
        nonlocal o; n, = struct.unpack_from('<I', d, o); o += 4; r = struct.unpack_from(f'<{n*k}I', d, o); o += 4*n*k; return r
    fs(); D = arr(4); F = arr(3); n, = struct.unpack_from('<I', d, o); o += 4; S = [fs() for _ in range(n)]
    st = [(0, '')]; N = 0xffffffff
    while st:
        i, pre = st.pop(); nm, ch, sib, f = D[4*i:4*i+4]; q = pre + (S[nm] + '/' if nm != N else '')
        if sib != N: st.append((sib, pre))
        if ch != N: st.append((ch, q))
        while f != N: a, nx, _ = F[3*f:3*f+3]; yield q + S[a]; f = nx
if __name__ == '__main__':
    rx = re.compile(sys.argv[1], re.I)
    for u in sorted(glob.glob(P)):
        try:
            for f in files(u):
                if rx.search(f): print(f)
        except Exception as e: print('ERR', u[-40:], e, file=sys.stderr)
