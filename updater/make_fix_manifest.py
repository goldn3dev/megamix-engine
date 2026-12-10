"""Run before building after changing assets/fixes; make_megamix.py checks the built copy."""
import hashlib, json, os

root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'fixes')
manifest = {}
for mod in sorted(os.listdir(root)):
    folder = os.path.join(root, mod)
    if not os.path.isdir(folder):
        continue
    files = manifest[mod] = {}
    for current, _, names in os.walk(folder):
        for name in sorted(names):
            path = os.path.join(current, name)
            with open(path, 'rb') as source:
                files[os.path.relpath(path, folder).replace(os.sep, '/')] = hashlib.sha256(source.read()).hexdigest()
with open(os.path.join(root, 'manifest.json'), 'w', encoding='utf-8', newline='\n') as target:
    json.dump(manifest, target, indent=1, ensure_ascii=False, sort_keys=True)
    target.write('\n')
