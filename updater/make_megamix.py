"""Packs MegaMix Engine for a release; build it normally (no SMOKE_TEST) first.

    py -3 updater/make_megamix.py v0.0.1 <exe>                  MegaMix-Engine-v0.0.1.zip, the game without mods
    py -3 updater/make_megamix.py v0.0.2 <exe> <v0.0.1's zip>   and MegaMixEngine-update.zip, what the game's updater installs
    ... <v0.0.1's zip> <later releases' zips>                    also deletes the files that later releases had and this one doesn't

Always compare with the zip of the first release: players update from any version straight to the newest.
All three go in export/release and on the release: the zips and version.txt, which has to be the same as the release's tag.
"""
import os, sys, zipfile, json, hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN, OUT, TOP = f'{ROOT}/export/release/windows/bin', f'{ROOT}/export/release', 'MegaMix Engine/'
STORE = ('.ogg', '.mp3', '.wav', '.png', '.jpg', '.mp4', '.zip')  # already compressed


def files(exe):
    yield 'MegaMixEngine.exe', exe
    for f in ('lime.ndll', 'libvlc.dll', 'libvlccore.dll', 'do NOT readme.txt', 'mods/modTemplate.zip', 'mods/readme.txt'):
        yield f, f'{BIN}/{f}'
    for d in ('assets', 'manifest', 'plugins'):
        for root, _, names in os.walk(f'{BIN}/{d}'):
            for name in names:
                path = os.path.join(root, name)
                yield os.path.relpath(path, BIN).replace(os.sep, '/'), path
    yield 'licenses/LICENSE-PsychEngine.txt', f'{ROOT}/LICENSE'
    yield 'licenses/LICENSE-CodenameEngine.txt', f'{ROOT}/codename/LICENSE-CodenameEngine'


def add(z, name, data):
    z.writestr(name, data, zipfile.ZIP_STORED if name.lower().endswith(STORE) else zipfile.ZIP_DEFLATED)


def read(path):
    with open(path, 'rb') as f:
        return f.read()


version, exe, *since = sys.argv[1:]
fix_root = f'{BIN}/assets/fixes'
manifest = json.load(open(f'{fix_root}/manifest.json', encoding='utf-8'))
actual = {}
for mod in os.listdir(fix_root):
    folder = os.path.join(fix_root, mod)
    if not os.path.isdir(folder):
        continue
    actual[mod] = {}
    for root, _, names in os.walk(folder):
        for name in names:
            path = os.path.join(root, name)
            actual[mod][os.path.relpath(path, folder).replace(os.sep, '/')] = hashlib.sha256(read(path)).hexdigest()
if manifest != actual:
    sys.exit('Fix manifest does not match the built assets; regenerate it and rebuild the game.')
if b'--update-test' in read(exe):
    sys.exit(f'{exe} is a test build (SMOKE_TEST): build it normally first.')

full = f'{OUT}/MegaMix-Engine-{version}.zip'
with zipfile.ZipFile(full, 'w') as z:
    for rel, path in files(exe):
        add(z, TOP + rel, read(path))
    z.writestr(TOP + 'version.txt', version)
print(full, round(os.path.getsize(full) / 1e6), 'MB')
with open(f'{OUT}/version.txt', 'w') as f:  # upload it with the zips: the game reads it when GitHub's API is over its limit
    f.write(version)

if since:
    update = f'{OUT}/MegaMixEngine-update.zip'
    with zipfile.ZipFile(since[0]) as old, zipfile.ZipFile(full) as new, zipfile.ZipFile(update, 'w') as z:
        before, after = ({i.filename: i.CRC for i in x.infolist()} for x in (old, new))
        for name in after:
            if (name.startswith(TOP + 'assets/fixes/') or before.get(name) != after[name]) and name != TOP + 'version.txt':
                add(z, name[len(TOP):], new.read(name))
        gone = {name for name in before if name not in after}
        for later in since[1:]:  # files added after the first release and gone since
            with zipfile.ZipFile(later) as other:
                if 'deleted.txt' in other.namelist():  # an earlier MegaMixEngine-update.zip: what it deleted, so its full zips aren't needed
                    gone.update(TOP + n for n in other.read('deleted.txt').decode().split('\n') if n and TOP + n not in after)
                    continue
                gone.update(name for name in other.namelist() if name not in after and not name.endswith('/') and name != TOP + 'version.txt')
        gone = sorted(name[len(TOP):] for name in gone)
        if gone:
            z.writestr('deleted.txt', '\n'.join(gone))
        for name in after:
            if name.startswith(TOP + 'assets/fixes/'):
                assert name[len(TOP):] in z.namelist() and z.getinfo(name[len(TOP):]).CRC == after[name], name
        print(update, round(os.path.getsize(update) / 1e6), 'MB:', *z.namelist()[:20], sep='\n  ')
