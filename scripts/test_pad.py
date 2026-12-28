"""Tests of the controller part: the filter alone, then the DLL in a small program with a false XInput. No window, no game."""
import pathlib, shutil, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
src, out = root / 'third_party/lua/src', root / 'build/padtest'
out.mkdir(parents=True, exist_ok=True)
def run(*a, cwd=root):
    if subprocess.run([str(x) for x in a], cwd=cwd).returncode: sys.exit(f'FAILED: {a[0]}')
for t in ('pad', 'mouse'): run('g++', '-std=c++17', '-Wall', '-static', f'Tests/{t}.cpp', '-o', out / f'{t}.exe'); run(out / f'{t}.exe')
(out / 'fake.c').write_text('#include <windows.h>\n#include <xinput.h>\n__declspec(dllexport) WORD g_buttons;\n'
    'DWORD WINAPI FakeGet(DWORD u, XINPUT_STATE* s) { if (u) return ERROR_DEVICE_NOT_CONNECTED; ZeroMemory(s, sizeof *s); s->Gamepad.wButtons = g_buttons; return 0; }\n')
(out / 'fake.def').write_text('LIBRARY XINPUT1_3.dll\nEXPORTS\n FakeGet @2 NONAME\n g_buttons @50 DATA\n')
run('gcc', '-shared', 'fake.c', 'fake.def', '-o', 'XINPUT1_3.dll', '-Wl,--out-implib,libfake.a', cwd=out)
lua = [o for o in (root / 'build').glob('*.o') if o.stem not in ('lua', 'luac')]
run('g++', '-std=c++17', '-Wall', '-static', f'-I{src}', root / 'Tests/padhook.cpp', *lua, 'libfake.a', '-o', 'padhook.exe', cwd=out)
for f in ('hla_bridge.dll', 'prism.dll'): shutil.copy2(root / 'build' / f, out)
run(out / 'padhook.exe', cwd=out)
