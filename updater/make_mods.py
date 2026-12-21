"""Uploads each mod as its own download for the in-game mod downloader (source/states/ModDownloaderState.hx).

    py -3 updater/make_mods.py <game tag>        (make_release.py runs this itself after each release)
    py -3 updater/make_mods.py <game tag> --dry  (only builds the zips and says what changed)

Mods live as assets of the "mods" pre-release on GitHub: <id>.<n>.zip parts of about 400 MB (under GitHub's 2 GB
limit and small enough for the game to hold in memory), and catalog.json, which lists them. A mod is rebuilt only
when its files changed since the catalog was last uploaded, so its download always carries our latest fixes.
catalog.json next to this script is the copy of what was uploaded; commit it after each run.
"""
import hashlib, json, os, re, subprocess, sys, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # also under py -I
from make_release import BIN, HERE, REPO, scan

TAG = 'mods'
CATALOG = os.path.join(HERE, 'catalog.json')
OUT = os.path.join(HERE, '..', 'export', 'release', 'mods')
PART = 400 * 1000 * 1000
STORE = ('.ogg', '.mp3', '.wav', '.png', '.jpg', '.jpeg', '.mp4', '.webm', '.mkv', '.zip', '.rar')  # already compressed
# what players see in the downloader; other folders show their own name
TITLES = {
    'animania060': 'Animania', 'bikini-horrors': 'Bikini Horrors', 'catfight': 'FNF Rivals: Catfight', 'chaos': 'Chaos + bonus',
    'CHARA': 'Vs Chara', 'DELTATUNE': 'DeltaTune', 'dustin': 'Dustin', 'fnf doors': 'FNF Doors', 'fnfrivals_21e4b': 'FNF Rivals',
    'friday_night_dashing_102': 'Friday Night Dashing', 'gorefield': 'Gorefield V2', 'Hypnos Lullaby': "Hypno's Lullaby",
    'Hypnos Lullaby REBOOT': "Hypno's Lullaby REBOOT", 'Hypnos Lullaby V2': "Hypno's Lullaby V2", 'Marios Madness': "Mario's Madness",
    'Mario Madness V2 V-Slice GRANDDAD': "Mario's Madness V2 (V-Slice port)", 'Matt': 'Vs Matt', 'MCM': 'Mistful Crimson Morning',
    'MCM (DEMO) Psych Engine Port': 'Mistful Crimson Morning (Psych demo port)', 'me n noah mod': 'Me n Noah', 'mid-fight masses': 'Mid-Fight Masses',
    'OFFICIAL BLAMMED ERECT (revamped sections)': 'Blammed Erect (fan chart)', 'OFFICIAL HIGH ERECT FANCHART': 'High Erect (fan chart)',
    'EVIL B01-K1LL3R': 'EVIL B01-K1LL3R', 'Snoopy mod': "Funkin' Peanuts", 'Sonic': 'SONIC', 'TENNATUNES': 'TENNATUNES', 'topload': 'Topload', 'Tricky': 'Tricky One Shot',
    'tricky erect': 'Tricky Erect', 'Tricky Clowned Out': 'Tricky: Clowned Out', 'Voiid Chronicles': 'Voiid Chronicles', 'Vs Sonic': 'Vs Sonic.exe', 'Vs Rewrite': 'Vs Rewrite', 'VS Zardy': 'VS Zardy', 'VS Whitty X-PANSION': 'V.S. Whitty: X-PANSION (Demo)', 'BREAKER BUNDLE [V1]': 'Breaker Bundle',
    'Vs Tabi Revival V-Slice Port': 'Vs Tabi Revival', "Wii Funkin' - VS Matt": "Wii Funkin' (VS Matt V2)", 'wiik3-v100-05x': 'Vs Matt Wiik3',
    'YOURSELF': 'Silly Billy (Hit Single)', 'CAR': "Car's Little Song (Hit Single)",
}
# the "By ..." line on each card; the README has the full credits
BY = {
    'animania060': 'KerSive, d4rkwinged and G', 'bikini-horrors': 'ChezzarCat and team', 'catfight': 'The FNF Rivals team',
    'CHARA': 'SnowTheFox and team', 'DELTATUNE': 'Toastworth', 'CAR': 'Churgney Gurgney and the Hit Single team', 'YOURSELF': 'Churgney Gurgney and the Hit Single team', 'topload': 'btoad, sire_kirbz and the RERUN team', 'fnf doors': 'Yosibu, Leetram and team',
    'friday_night_dashing_102': 'The Friday Night Dashing team', 'gorefield': 'Jloor, Zero Artist and BitfoxOriginal',
    'EVIL B01-K1LL3R': 'MisterDj, Rozebud and team', 'Halloween Mod': 'Rozebud', 'Hypnos Lullaby': "The Hypno's Lullaby team", 'Hypnos Lullaby V2': 'Psych port by Drawoon_',
    'Marios Madness': 'Marco Antonio and team', 'MCM': 'Stonesteve and VanillaaVani', 'mid-fight masses': 'kuroao-anomal and team',
    'TENNATUNES': 'MiracleWeaver and Vibreee', 'Tricky Clowned Out': 'Marc Cea, Rozebud, JADS and team', 'Vs Sonic': 'RightBurstUltra, Treno and team', 'Vs Rewrite': 'Springless, JasperCat and team', 'Vs Tabi Revival V-Slice Port': 'Port by SangMareZG',
    'Voiid Chronicles': 'LordVoiid and team', 'VS Zardy': 'SwankyBox, Rozebud and KadeDev', 'VS Whitty X-PANSION': '2SALTY, swagsalt and the whit gang', 'BREAKER BUNDLE [V1]': 'Grimlock495 and the Breaker Bundlers', "Wii Funkin' - VS Matt": 'TheOnlyVolume and team',
}
COVERS = os.path.join(HERE, 'covers')
COVER_SIZE = (480, 270)


def cover(folder, mod_id):
    """updater/covers/<id>.jpg, made once from the image covers.txt names for the mod; None if it names none."""
    path = os.path.join(COVERS, f'{mod_id}.cover.jpg')
    if os.path.exists(path):
        return path
    lines = open(os.path.join(HERE, 'covers.txt'), encoding='utf-8').read().splitlines()
    picks = dict(l.split('\t', 1) for l in lines if '\t' in l and not l.startswith('#'))
    if folder not in picks:
        return None
    from PIL import Image, ImageOps
    art, _, box = picks[folder].partition('#')
    if art.startswith('https://'):  # official art from the mod's GameBanana page
        import io, urllib.request
        source = io.BytesIO(urllib.request.urlopen(urllib.request.Request(art, headers={'User-Agent': 'FNFMegaPack-covers'}), timeout=60).read())
    else:
        source = os.path.join(BIN, 'mods', folder, art)
    with Image.open(source) as im:
        im = im.convert('RGBA')
        if box:
            x, y, w, h = map(int, box.split(','))
            im = im.crop((x, y, x + w, y + h))
        im = ImageOps.fit(im, COVER_SIZE, Image.LANCZOS)
    card = Image.new('RGBA', COVER_SIZE, (20, 26, 38, 255))
    card.alpha_composite(im)  # images with see-through parts sit on the card colour
    os.makedirs(COVERS, exist_ok=True)
    card.convert('RGB').save(path, quality=82)
    return path


def gh(*args, check=True):
    return subprocess.run(['gh', *args, '--repo', REPO], check=check, capture_output=True, text=True)


def mods_to_offer():
    # offered.txt is the user's pick; the other mods (mostly duplicates) stay out of the downloader
    wanted = [l.strip() for l in open(os.path.join(HERE, 'offered.txt'), encoding='utf-8') if l.strip() and not l.startswith('#')]
    for folder in wanted:
        if not os.path.isdir(os.path.join(BIN, 'mods', folder)):
            sys.exit(f'offered.txt names {folder}, which is not in the game folder')
    return sorted(wanted, key=str.lower)


def build(folder, files, mod_id):
    """Zips mods/<folder> into parts; each part is a complete zip the game installs on its own."""
    parts, cur, size = [], None, 0
    for rel in sorted(files):
        path = os.path.join(BIN, rel)
        n = os.path.getsize(path)
        if cur is None or (size + n > PART and size > 0):
            if cur: cur.close()
            parts.append(f'{mod_id}.{len(parts) + 1}.zip')
            cur = zipfile.ZipFile(os.path.join(OUT, parts[-1]), 'w', allowZip64=True, strict_timestamps=False)
            size = 0
        kind = zipfile.ZIP_STORED if rel.lower().endswith(STORE) else zipfile.ZIP_DEFLATED
        cur.write(path, rel, kind)
        size += n
    if cur: cur.close()
    return parts


def main():
    args = [a for a in sys.argv[1:] if a != '--dry']
    if not args:
        sys.exit(__doc__)
    sync(args[0], '--dry' in sys.argv)


def sync(game, dry=False, files=None):
    os.makedirs(OUT, exist_ok=True)

    old = json.load(open(CATALOG, encoding='utf-8')) if os.path.exists(CATALOG) else {'mods': []}
    old_mods = {m['folder']: m for m in old['mods']}
    if files is None:  # make_release.py passes the folder it just scanned
        manifest = os.path.join(HERE, 'manifest.json')
        files = scan(json.load(open(manifest)) if os.path.exists(manifest) else {})

    catalog, upload, stale, covers = [], [], [], []
    for folder in mods_to_offer():
        prefix = f'mods/{folder}/'
        mine = {p: v for p, v in files.items() if p.startswith(prefix)}
        if not mine:
            continue
        digest = hashlib.sha1(json.dumps(sorted((p, v[2]) for p, v in mine.items())).encode()).hexdigest()
        prev = old_mods.get(folder)
        mod_id = re.sub(r'[^A-Za-z0-9]+', '-', folder).strip('-')
        entry = {'folder': folder, 'title': TITLES.get(folder, folder), 'by': BY.get(folder, ''), 'size': sum(v[0] for v in mine.values()), 'hash': digest}
        art = cover(folder, mod_id)
        if art:
            entry['cover'] = os.path.basename(art)
            covers.append(art)
        if prev and prev['hash'] == digest:
            entry['parts'], entry['download'] = prev['parts'], prev['download']
        else:
            entry['parts'] = build(folder, mine, mod_id)
            entry['download'] = sum(os.path.getsize(os.path.join(OUT, p)) for p in entry['parts'])
            upload += entry['parts']
            if prev: stale += [p for p in prev['parts'] if p not in entry['parts']]
            print(f"  {entry['title']}: {len(entry['parts'])} part(s), {entry['download'] / 1e9:.2f} GB")
        catalog.append(entry)
    stale += [p for m in old['mods'] if m['folder'] not in {e['folder'] for e in catalog} for p in m['parts']]

    data = {'game': game, 'mods': catalog}
    # mods that are not ours to host: the game gets those exact files from their own site, into the folder `into` names
    data['extra'] = json.load(open(os.path.join(HERE, 'extra.json'), encoding='utf-8'))
    print(f'{len(catalog)} mods offered, {len(upload)} part(s) to upload, {len(stale)} to remove')
    if dry:
        return

    if gh('release', 'view', TAG, check=False).returncode != 0:
        gh('release', 'create', TAG, '--prerelease', '--latest=false', '--title', 'Mod downloads',
           '--notes', 'Mods for the in-game downloader. Download the game from the latest release instead.')
    # parts already up with the same size are from an interrupted run of this same build
    online = {a['name']: a['size'] for a in json.loads(gh('release', 'view', TAG, '--json', 'assets').stdout)['assets']}
    for i, part in enumerate(upload):  # one at a time, so a failure says which part
        if online.get(part) == os.path.getsize(os.path.join(OUT, part)):
            print(f'already up: {part} ({i + 1}/{len(upload)})', flush=True)
            continue
        print(f'uploading {part} ({i + 1}/{len(upload)})', flush=True)
        gh('release', 'upload', TAG, os.path.join(OUT, part), '--clobber')
    for art in covers:
        if online.get(os.path.basename(art)) != os.path.getsize(art):
            gh('release', 'upload', TAG, art, '--clobber')
    with open(CATALOG, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
    gh('release', 'upload', TAG, CATALOG, '--clobber')  # last: the game only sees parts that are already up
    for part in stale:
        gh('release', 'delete-asset', TAG, part, '-y', check=False)
    print('Mods uploaded. Commit updater/catalog.json.')


if __name__ == '__main__':
    main()
