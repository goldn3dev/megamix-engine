"""Builds the one-download pack: the whole game folder in one zip, to upload wherever players get it.

    py -3 updater/make_full_zip.py      (run from the engine folder, after make_release.py so version.txt is current)

Unzip it anywhere and run FNFMegaPack.exe; the in-game updater takes it from there.
"""
import os, sys, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # also under py -I
from make_release import BIN, EXE

TOP = 'FNF Mega Mix Psych'  # the folder players get when they unzip
# test builds and their output; the rest of the folder (modsList.txt, version.txt) is part of the pack
SKIP_TOP = {'smoke', 'smoke_run', 'crash', 'FNFSmoke.exe', 'update-cleanup.txt', 'port.out', 'smoke.err', 'smoke.log', 'install.log', 'install.txt'}
SKIP_EXT = ('.old', '.new', '.log')
STORE = ('.ogg', '.mp3', '.wav', '.png', '.jpg', '.jpeg', '.mp4', '.webm', '.zip')  # already compressed


def main():
    with open(os.path.join(BIN, EXE), 'rb') as f:
        if b'--update-test' in f.read():
            sys.exit('FNFMegaPack.exe is a test build (SMOKE_TEST): build it normally first.')
    version = open(os.path.join(BIN, 'version.txt')).read().strip()
    out = os.path.join(BIN, '..', '..', f'FNF-Mega-Mix-Psych-{version}.zip')
    count = 0
    # strict_timestamps=False: some mod files are dated before 1980, which zip can't store
    with zipfile.ZipFile(out + '.part', 'w', allowZip64=True, strict_timestamps=False) as z:
        for root, dirs, names in os.walk(BIN):
            rel_root = os.path.relpath(root, BIN).replace(os.sep, '/')
            if rel_root == '.':
                dirs[:] = [d for d in dirs if d not in SKIP_TOP]
                names = [n for n in names if n not in SKIP_TOP]
            for name in names:
                if name.endswith(SKIP_EXT):
                    continue
                rel = name if rel_root == '.' else rel_root + '/' + name
                kind = zipfile.ZIP_STORED if name.lower().endswith(STORE) else zipfile.ZIP_DEFLATED
                z.write(os.path.join(root, name), f'{TOP}/{rel}', kind, 1 if kind == zipfile.ZIP_DEFLATED else None)
                count += 1
                if count % 5000 == 0:
                    print(count, 'files', flush=True)
    os.replace(out + '.part', out)
    print(f'{os.path.abspath(out)}: {count} files, {os.path.getsize(out) / 1e9:.1f} GB')


if __name__ == '__main__':
    main()
