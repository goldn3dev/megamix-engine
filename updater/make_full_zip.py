"""Builds the game download: the game folder in one zip.

    py -3 updater/make_full_zip.py              the game without mods (FNF-Mega-Mix-Psych.zip, what make_release.py uploads)
    py -3 updater/make_full_zip.py --with-mods  everything, every mod included (FNF-Mega-Mix-Psych-<version>-full.zip)

Unzip it anywhere and run FNFMegaPack.exe; the in-game updater and mod downloader take it from there.
"""
import os, sys, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # also under py -I
from make_release import BIN, EXE

TOP = 'FNF Mega Mix Psych'  # the folder players get when they unzip
# test builds and their output; the rest of the folder is part of the game
SKIP_TOP = {'smoke', 'smoke_run', 'crash', 'FNFSmoke.exe', 'FNFSmokeDev.exe', 'FNFDev.exe', 'update-cleanup.txt', 'port.out', 'smoke.err', 'smoke.log', 'install.log', 'install.txt', 'version.txt'}
SKIP_EXT = ('.old', '.new', '.log')
LOCAL_PORTS = {'Erect Mode', 'Pico Mix'}  # Psych ports kept under their own names (their scripts check them); no-derivatives license, so never shipped
STORE = ('.ogg', '.mp3', '.wav', '.png', '.jpg', '.jpeg', '.mp4', '.webm', '.zip')  # already compressed


def build(out, version, with_mods):
    with open(os.path.join(BIN, EXE), 'rb') as f:
        if b'--update-test' in f.read():
            sys.exit('FNFMegaPack.exe is a test build (SMOKE_TEST): build it normally first.')
    count = 0
    # strict_timestamps=False: some mod files are dated before 1980, which zip can't store
    with zipfile.ZipFile(out + '.part', 'w', allowZip64=True, strict_timestamps=False) as z:
        z.writestr(f'{TOP}/version.txt', version)
        for root, dirs, names in os.walk(BIN):
            rel_root = os.path.relpath(root, BIN).replace(os.sep, '/')
            if rel_root == '.':
                dirs[:] = [d for d in dirs if d not in SKIP_TOP]
                names = [n for n in names if n not in SKIP_TOP and not n.startswith('FNFSmoke') and (with_mods or n != 'modsList.txt')]
            elif rel_root == 'mods' and with_mods:
                dirs[:] = [d for d in dirs if not d.endswith('(Psych port)') and d not in LOCAL_PORTS]  # ports under test
            elif rel_root == 'mods' and not with_mods:
                dirs[:] = []  # the mod downloader gets them
            for name in names:
                if name.endswith(SKIP_EXT):
                    continue
                rel = name if rel_root == '.' else rel_root + '/' + name
                kind = zipfile.ZIP_STORED if name.lower().endswith(STORE) else zipfile.ZIP_DEFLATED
                z.write(os.path.join(root, name), f'{TOP}/{rel}', kind, 1 if kind == zipfile.ZIP_DEFLATED else None)
                count += 1
    os.replace(out + '.part', out)
    print(f'{os.path.abspath(out)}: {count} files, {os.path.getsize(out) / 1e9:.2f} GB')
    return out


if __name__ == '__main__':
    version = open(os.path.join(BIN, 'version.txt')).read().strip()
    full = '--with-mods' in sys.argv
    name = f'FNF-Mega-Mix-Psych-{version}-full.zip' if full else 'FNF-Mega-Mix-Psych.zip'
    build(os.path.join(BIN, '..', '..', name), version, full)
