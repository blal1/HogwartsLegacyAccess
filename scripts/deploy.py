"""Test, then copy the mod into the game: deploy.py [--dev] (--dev also installs the REPL mod)."""
import pathlib, shutil, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
mods = pathlib.Path(r'D:\SteamLibrary\steamapps\common\Hogwarts Legacy\Phoenix\Binaries\Win64\ue4ss\Mods')
if not mods.is_dir(): sys.exit('UE4SS is not installed')
for t in ('Tests/run.lua', 'Tests/chaos.lua'):
    if subprocess.run([str(root / 'build/lua.exe'), t], cwd=root).returncode: sys.exit('tests failed, not deployed')
dst = mods / 'HogwartsLegacyAccess'
shutil.copytree(root / 'mod/HogwartsLegacyAccess', dst, dirs_exist_ok=True)
local = root / 'sounds-local'  # made by manamon_sounds.py, for this computer only
if local.is_dir(): shutil.copytree(local, dst / 'Sounds', dirs_exist_ok=True)
for f in ('hla_bridge.dll', 'prism.dll'):
    try: shutil.copy2(root / 'build' / f, dst / 'Scripts')
    except PermissionError: sys.exit(f'{f} is in use: close the game first')
shutil.copytree(root / 'lib/prism/LICENSES', dst / 'LICENSES/prism', dirs_exist_ok=True)
shutil.copy2(root / 'lib/prism/NOTICE', dst / 'LICENSES/prism-NOTICE.txt')
(dst / 'enabled.txt').touch()
dev = mods / 'HLDev'
if '--dev' in sys.argv:
    shutil.copytree(root / 'dev/HLDev', dev, dirs_exist_ok=True); (dev / 'enabled.txt').touch()
elif (dev / 'enabled.txt').exists(): (dev / 'enabled.txt').unlink()
print('deployed to', dst, '(dev)' if '--dev' in sys.argv else '')
