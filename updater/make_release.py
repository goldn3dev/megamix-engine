"""Publishes an update for the in-game updater (source/backend/MegaUpdater.hx).

    py -3 updater/make_release.py v1.0.1 "what changed"      (run from the engine folder, after a normal build)
    py -3 updater/make_release.py v1.0.1 "..." --dry          (only builds the zip and says what is in it)
    py -3 updater/make_release.py v1.0.1 "..." --no-mods      (only the game; changed mods wait for the next release)

update.zip holds every file any release has changed, plus deleted.txt for files that went away, so players can
skip versions. touched.txt (next to this script) lists those files, and manifest.json remembers the folder as of
the last release; commit both after each release. The first release only records the folder and ships the exe.
"""
import hashlib, json, os, subprocess, sys, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # also under py -I

REPO = 'goldn3dev/fnf-mega-mix-psych'
HERE = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(HERE, '..', 'export', 'release', 'windows', 'bin')
MANIFEST = os.path.join(HERE, 'manifest.json')
TOUCHED = os.path.join(HERE, 'touched.txt')
ZIP = os.path.join(HERE, '..', 'export', 'release', 'update.zip')
EXE = 'FNFMegaPack.exe'
# test builds and outputs, and the player's own settings and state
SKIP_TOP = {'smoke', 'smoke_run', 'crash', 'FNFSmoke.exe', 'FNFSmokeDev.exe', 'FNFDev.exe', 'version.txt', 'update-cleanup.txt', 'modsList.txt', 'port.out', 'smoke.err'}
SKIP_EXT = ('.old', '.new', '.log')
LOCAL_PORTS = {'Erect Mode', 'Pico Mix'}  # Psych ports kept under their own names (their scripts check them); no-derivatives license, so never shipped


def scan(old):
    files = {}
    for root, dirs, names in os.walk(BIN):
        rel_root = os.path.relpath(root, BIN).replace(os.sep, '/')
        if rel_root == '.':
            dirs[:] = [d for d in dirs if d not in SKIP_TOP]
            names = [n for n in names if n not in SKIP_TOP and not n.startswith('FNFSmoke')]
        elif rel_root == 'mods':
            dirs[:] = [d for d in dirs if not d.endswith('(Psych port)') and d not in LOCAL_PORTS]  # ports under test, not offered in the downloader
        for name in names:
            if name.endswith(SKIP_EXT):
                continue
            rel = name if rel_root == '.' else rel_root + '/' + name
            st = os.stat(os.path.join(root, name))
            prev = old.get(rel)
            if prev and prev[0] == st.st_size and prev[1] == st.st_mtime_ns:
                files[rel] = prev  # unchanged since it was hashed
                continue
            h = hashlib.sha1()
            with open(os.path.join(root, name), 'rb') as f:
                for chunk in iter(lambda: f.read(1 << 20), b''):
                    h.update(chunk)
            files[rel] = [st.st_size, st.st_mtime_ns, h.hexdigest()]
    return files


def main():
    args = [a for a in sys.argv[1:] if a not in ('--dry', '--no-mods')]
    dry = '--dry' in sys.argv
    if len(args) < 1:
        sys.exit(__doc__)
    tag, notes = args[0], (args[1] if len(args) > 1 else '')

    with open(os.path.join(BIN, EXE), 'rb') as f:
        if b'--update-test' in f.read():
            sys.exit('FNFMegaPack.exe is a test build (SMOKE_TEST): build it normally first.')

    old = json.load(open(MANIFEST)) if os.path.exists(MANIFEST) else None
    new = scan(old or {})
    if '--no-mods' in sys.argv and old:  # mods stay as last released; the next release ships their changes
        new = {p: v for files, mods in ((new, False), (old, True)) for p, v in files.items() if p.startswith('mods/') == mods}
    if old is None:
        changed, deleted = [EXE], []
    else:
        changed = sorted(p for p, v in new.items() if p not in old or old[p][2] != v[2])
        deleted = sorted(p for p in old if p not in new)
    if not changed and not deleted:
        sys.exit('Nothing changed since the last release.')

    touched = set(changed) | set(deleted)
    if os.path.exists(TOUCHED):
        touched.update(open(TOUCHED, encoding='utf-8').read().splitlines())
    changed, deleted = sorted(touched & new.keys()), sorted(touched - new.keys())
    # strict_timestamps=False: some mod files are dated before 1980, which zip can't store
    with zipfile.ZipFile(ZIP, 'w', zipfile.ZIP_DEFLATED, strict_timestamps=False) as z:
        for rel in changed:
            z.write(os.path.join(BIN, rel), rel)
        if deleted:
            z.writestr('deleted.txt', '\n'.join(deleted) + '\n')
    size = os.path.getsize(ZIP) / 1e6
    print(f'{tag}: {len(changed)} changed, {len(deleted)} deleted, update.zip {size:.1f} MB')
    for rel in changed[:40]:
        print('  +', rel)
    for rel in deleted[:40]:
        print('  -', rel)
    if dry:
        return

    import make_full_zip, make_mods
    game = make_full_zip.build(os.path.join(HERE, '..', 'export', 'release', 'FNF-Mega-Mix-Psych.zip'), tag, False)
    subprocess.run(['gh', 'release', 'create', tag, ZIP, game, '--repo', REPO, '--title', tag, '--notes', notes or tag], check=True)
    with open(os.path.join(BIN, 'version.txt'), 'w') as f:
        f.write(tag)  # this install already has it
    with open(MANIFEST, 'w') as f:
        json.dump(new, f, indent=0, sort_keys=True)
    with open(TOUCHED, 'w', encoding='utf-8') as f:
        print(*sorted(touched), sep='\n', file=f)
    make_mods.sync(tag, files=new)  # mod downloads always carry the fixes in this release
    print('Released. Commit updater/manifest.json, updater/touched.txt and updater/catalog.json.')


if __name__ == '__main__':
    main()
