"""Makes sounds-local/ from the player's own copy of Manamon 2 (extracted sounds): manamon_sounds.py [SOUNDS]
Those sounds belong to VGStorm: the folder is not in git and must never be published. deploy.py puts it over the mod's own sounds."""
import pathlib, subprocess, sys, wave
import numpy as np
root = pathlib.Path(__file__).resolve().parent.parent
src = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else r'D:\projets\manamon2\assets_data\sounds')
own, out, RATE = root / 'mod/HogwartsLegacyAccess/Sounds', root / 'sounds-local', 44100
# name: file, start and longest length in seconds
MAP = {
    'guide': ('minigame/coin_collector/coin', 0, .42), 'arrived': ('minigame/coin_collector/done', 0, 1.3),
    'ring': ('interacts/speed_booster', 0, .46), 'boost': ('interacts/speed_booster_get', 0, .53),
    'person': ('interacts/person', 0, .39), 'door': ('interacts/door', 0, .5), 'chest': ('interacts/chest', 0, .34),
    'item': ('interacts/item', 0, .9), 'plant': ('interacts/tree', 0, .53), 'ladder': ('interacts/ladder', 0, .5),
    'puzzle': ('interacts/switch', 0, .45), 'place': ('interacts/teleporter', 0, .69), 'climb': ('interacts/climbing_rocky_stairs', 0, .85),
    'crack': ('interacts/bump_stone', 0, .23), 'broken': ('interacts/smash_breakable_rock', .42, .66), 'interact': ('interacts/bump_interact', 0, .18),
    'wrong': ('interacts/move_error', 0, .36), 'right': ('minigame/manamem/correct1', 0, .35), 'tick': ('minigame/chronometry/tick', 0, .16),
    'wall': ('tiles/wall/hit', 0, .16), 'edge': ('sfx/scene/falling_short', 0, .42), 'health': ('sfx/poison', 0, .5),
    'parry': ('sfx/defend', 0, .24), 'dodge': ('moves/swoop/move', 0, .8), 'alert': ('sfx/alarm', 0, .78),
    'sentry': ('moves/evil_eyes/move', 0, .4), 'enemy': ('moves/growl/move', 0, .63), 'beast': ('voice/monster/owlaw/intro1', 0, .51),
}
def loudness(x):
    """Loudest 150 ms as the ear hears it (A weighting), in dB."""
    f = np.maximum(np.fft.rfftfreq(len(x) + RATE, 1 / RATE), 1)
    a = 1.2589 * 12194**2 * f**4 / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2))
    e = np.cumsum(np.r_[0, np.fft.irfft(np.fft.rfft(x, len(x) + RATE) * a, len(x) + RATE) ** 2]); n = int(.15 * RATE)
    return 10 * np.log10((e[n:] - e[:-n]).max() / n + 1e-12)
def read(p):
    with wave.open(str(p)) as w: return np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768
if __name__ == '__main__':
    missing = [f for f, _, _ in MAP.values() if not (src / (f + '.wav')).is_file()]
    if missing: sys.exit(f'not found in {src}: {missing}')
    names = {p.stem for p in own.glob('*.wav')}
    if names != set(MAP): sys.exit(f'names differ from the sounds of the mod: {sorted(names ^ set(MAP))}')
    out.mkdir(exist_ok=True)
    for name, (f, start, length) in MAP.items():
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(src / (f + '.wav')), '-ac', '1', '-ar', str(RATE), '-f', 's16le', '-'], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, '<i2')[int(start * RATE):] / 32768
        loud = np.flatnonzero(abs(x) > abs(x).max() * .01)
        x = x[max(0, loud[0] - 44):loud[-1] + 1][:int(length * RATE)].copy()  # at once on the event, no silence before
        n = min(len(x) // 4, int(.06 * RATE)); x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2; x[:44] *= np.linspace(0, 1, 44)
        want = loudness(read(own / (name + '.wav')))  # each role keeps the level it was given: warnings above beacons
        x *= .89 / abs(x).max(); y, gain = x, 0
        if loudness(x) > want: y = x * 10 ** ((want - loudness(x)) / 20)
        while loudness(y) < want - .3 and gain < 8: gain += .5; y = .89 * np.tanh(x / .89 * 10 ** (gain / 20))  # short knocks: rounded peaks
        x = y
        with wave.open(str(out / (name + '.wav')), 'wb') as w:
            w.setparams((1, 2, RATE, 0, 'NONE', '')); w.writeframes((x * 32767).astype('<i2').tobytes())
        print(f'{name:9}{f:38}{len(x) / RATE:5.2f} s  wanted {want:6.1f}  got {loudness(x):6.1f}')
