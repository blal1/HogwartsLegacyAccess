"""Build, test, then make build/HogwartsLegacyAccess-VERSION.zip for a release. Only files known to git are packed, never sounds-local."""
import pathlib, re, subprocess, sys, zipfile
root = pathlib.Path(__file__).resolve().parent.parent
def run(*a):
    if subprocess.run([str(x) for x in a], cwd=root).returncode: sys.exit(f'FAILED: {a[-1]}')
run(sys.executable, 'scripts/build.py')
for t in ('Tests/run.lua', 'Tests/chaos.lua'): run(root / 'build/lua.exe', t)
version = re.search(r'local VERSION = "([\d.]+)"', (root / 'mod/HogwartsLegacyAccess/Scripts/app.lua').read_text('utf-8'))[1]
top, files = 'HogwartsLegacyAccess/', {}
def tracked(folder): return subprocess.check_output(['git', 'ls-files', '-z', folder], cwd=root).decode().split('\0')[:-1]
for f in tracked('mod/HogwartsLegacyAccess'): files[f.removeprefix('mod/')] = (root / f).read_bytes()
for f in tracked('lib/prism/LICENSES'): files[top + 'LICENSES/prism/' + f.removeprefix('lib/prism/LICENSES/')] = (root / f).read_bytes()
for name, f in {'Scripts/hla_bridge.dll': 'build/hla_bridge.dll', 'Scripts/prism.dll': 'lib/prism/win-x64/prism.dll', 'LICENSES/prism-NOTICE.txt': 'lib/prism/NOTICE',
                'LICENSE.txt': 'LICENSE', 'README.md': 'README.md', 'README.fr.md': 'README.fr.md'}.items(): files[top + name] = (root / f).read_bytes()
lua = (root / 'third_party/lua/src/lua.h').read_text('utf-8')  # Lua is linked into hla_bridge.dll: its notice goes along
files[top + 'LICENSES/lua.txt'] = lua[lua.index('* Copyright (C)'):lua.rindex('****')].replace('\n* ', '\n').replace('\n*\n', '\n\n').lstrip('* ').rstrip('*/\n ').encode()
files[top + 'enabled.txt'] = b''
out = root / f'build/HogwartsLegacyAccess-{version}.zip'
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name in sorted(files): z.writestr(name, files[name])
print('packed', out, len(files), 'files', out.stat().st_size)
