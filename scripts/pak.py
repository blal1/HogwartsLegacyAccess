"""List or extract files of an unencrypted UE4 pak (v11): pak.py PAK REGEX [OUT_DIR]"""
import io, pathlib, re, struct, sys
def fstr(f):
    n, = struct.unpack('<i', f.read(4))
    return f.read(n)[:-1].decode('latin1') if n >= 0 else f.read(-2*n)[:-2].decode('utf-16le')
def u(f, fmt): return struct.unpack('<'+fmt, f.read(struct.calcsize('<'+fmt)))
def index(b):
    b.seek(-221, 2); foot = b.read(221)
    enc = foot[16]; magic, ver, off, size = struct.unpack('<IIQQ', foot[17:41])
    if magic != 0x5A6F12E1: sys.exit('bad footer')
    methods = [foot[61+32*i:93+32*i].rstrip(b'\0').decode() for i in range(5)]
    if enc: sys.exit('encrypted index')
    b.seek(off); f = io.BytesIO(b.read(size))
    mount = fstr(f); count, seed = u(f, 'IQ')
    if u(f, 'I')[0]: f.read(36)
    has, = u(f, 'I'); foff, fsize = u(f, 'QQ'); f.read(20)
    n, = u(f, 'I'); entries = f.read(n)
    b.seek(foff); d = io.BytesIO(b.read(fsize)); files = {}
    for _ in range(u(d, 'I')[0]):
        folder = fstr(d)
        for _ in range(u(d, 'I')[0]):
            name = fstr(d); files[folder.lstrip('/') + name] = u(d, 'i')[0]
    return ver, methods, mount, entries, files
def entry(entries, o):
    f = io.BytesIO(entries[o:o+300000]); fl, = u(f, 'I')
    bs = fl & 0x3f; bs = u(f, 'I')[0] if bs == 0x3f else bs << 11
    q = lambda bit: u(f, 'I')[0] if fl >> bit & 1 else u(f, 'Q')[0]
    off, usize = q(31), q(30); method = fl >> 23 & 0x3f; csize = q(29) if method else usize
    enc = fl >> 22 & 1; nb = fl >> 6 & 0xffff
    return off, usize, csize, method, enc, nb, bs, [u(f, 'I')[0] for _ in range(nb)] if nb > 1 else [csize]
if __name__ == '__main__':
    b = open(sys.argv[1], 'rb'); ver, methods, mount, entries, files = index(b)
    print('version', ver, 'methods', methods, 'mount', mount, len(files), 'files')
    rx = re.compile(sys.argv[2], re.I)
    for name in sorted(files):
        if files[name] < 0 or not rx.search(name): continue
        off, usize, csize, m, enc, nb, bs, blocks = entry(entries, files[name])
        print(usize, methods[m-1] if m else 'raw', 'ENC' if enc else '', name)
        if len(sys.argv) > 3:
            if enc: continue
            head = 53 + (4 + 16*nb if m else 0)
            b.seek(off + head)
            if not m: data = b.read(usize)
            else:
                import ooz, zlib
                data = b"".join(zlib.decompress(b.read(c)) if methods[m-1] == "Zlib" else ooz.decompress(b.read(c), min(bs, usize - i*bs)) for i, c in enumerate(blocks))
            p = pathlib.Path(sys.argv[3]) / pathlib.PurePosixPath(name).name
            p.parent.mkdir(parents=True, exist_ok=True); p.write_bytes(data)
