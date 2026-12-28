"""Build hla_bridge.dll (and lua.exe for offline tests). Objects compile in parallel and are cached."""
import pathlib, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
root = pathlib.Path(__file__).resolve().parent.parent
src, out = root / 'third_party/lua/src', root / 'build'
out.mkdir(exist_ok=True)
def run(*a):
    r = subprocess.run([str(x) for x in a], capture_output=True, text=True)
    if r.stdout or r.stderr: print(r.stdout + r.stderr)
    if r.returncode: sys.exit(f'FAILED: {a[0]} {a[-1]}')
def newer(dst, *deps): return dst.exists() and all(dst.stat().st_mtime >= d.stat().st_mtime for d in deps)
def cc(c):
    o = out / (c.stem + '.o')
    if not newer(o, c): run('gcc', '-O2', '-w', f'-I{src}', '-c', c, '-o', o)
    return o
files = [c for c in src.glob('*.c') if c.stem not in ('lua', 'luac')]
with ThreadPoolExecutor(4) as ex:
    lib = list(ex.map(cc, files)); 
main = cc(src / 'lua.c')
dll, cpp, exe = out / 'hla_bridge.dll', root / 'native/bridge.cpp', out / 'lua.exe'
if not newer(dll, cpp, root / 'native/pad.h', root / 'native/mouse.h'):
    run('g++', '-O2', '-Wall', '-std=c++17', '-shared', '-static', '-s', f'-I{src}', f'-I{root/"native"}', cpp, *lib, '-o', dll, '-lwinmm')
if not exe.exists(): run('gcc', *lib, main, '-o', exe)
shutil.copy2(root / 'lib/prism/win-x64/prism.dll', out)
print('built', dll, dll.stat().st_size)
