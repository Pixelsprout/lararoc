"""Embed tracked starter kits so the installed CLI needs no checkout."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys


def quote(value):
    return json.dumps(value, ensure_ascii=False).replace('${', r'\${')


def manifest(root):
    path = root / 'kit.json'
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError) as error:
        sys.exit(f'{path}: {error}')
    for key in ('name', 'description'):
        if not isinstance(data, dict) or not isinstance(data.get(key), str) or not data[key].strip():
            sys.exit(f'{path}: expected a non-empty {key}')
        data[key] = data[key].strip()
    steps = data.get('setup', [])
    if not isinstance(steps, list) or not all(
        isinstance(step, list) and step and all(isinstance(arg, str) and arg for arg in step)
        for step in steps
    ):
        sys.exit(f'{path}: setup must list commands as non-empty argument arrays')
    return data


def generate(platform, version):
    tracked = subprocess.check_output(['git', 'ls-files', '-z', 'starter-kits']).decode()
    kits = {}
    for file in tracked.split('\0'):
        if not file:
            continue
        _, identifier, *parts = Path(file).parts
        if parts:
            kits.setdefault(identifier, []).append('/'.join(parts))
    if not kits:
        sys.exit('No tracked starter kits')
    out = Path('installer/assets')
    out.mkdir(exist_ok=True)
    for asset in out.glob("file_*"):
        asset.unlink()
    imports, catalog = [], []
    names = set()
    for identifier, files in sorted(kits.items()):
        root = Path('starter-kits', identifier)
        if not re.fullmatch('[a-z0-9][a-z0-9-]*', identifier):
            sys.exit(f'{root}: invalid kit identifier')
        for required in ('kit.json', 'main.roc'):
            if required not in files:
                sys.exit(f'{root}: missing {required}')
        data = manifest(root)
        name = data['name']
        if name.casefold() in names:
            sys.exit(f'{root}: duplicate name {name}')
        names.add(name.casefold())
        entries = []
        for rel in files:
            if rel == 'kit.json':
                continue
            source = root / rel
            if source.is_symlink() or source.name.startswith('.env') or source.suffix == '.pem':
                sys.exit(f'{source}: cannot bundle links or private files')
            asset = f'file_{len(imports)}'
            target = out / asset
            if rel == 'main.roc':
                header, rest = source.read_text().split('\n', 1)
                header = re.sub(r'platform "[^"]+"', lambda _: 'platform ' + quote(platform), header, count=1)
                target.write_text(header + '\n' + rest)
            else:
                shutil.copyfile(source, target)
            imports.append(f'import "assets/{asset}" as {asset} : List(U8)')
            path = '.' + rel if rel in ('env.example', 'env.testing') else rel
            entries.append(f'{{ path: {quote(path)}, bytes: {asset} }}')
        setup = ', '.join('[' + ', '.join(map(quote, step)) + ']' for step in data.get('setup', []))
        catalog.append(f"""{{ id: {quote(identifier)}, name: {quote(name)},
            description: {quote(data['description'])}, setup: [{setup}],
            files: [{', '.join(entries)}] }}""")
    compiler = subprocess.check_output(['roc', 'version'], text=True).strip()
    Path('installer/Starter.roc').write_text('\n'.join(imports) + f"""

Starter := [].{{
    version = {quote(version)}
    roc_version = {quote(compiler.replace('Roc compiler version ', ''))}
    kits : List({{ id : Str, name : Str, description : Str, setup : List(List(Str)), files : List({{ path : Str, bytes : List(U8) }}) }})
    kits = [{', '.join(catalog)}]
}}
""")


generate(*sys.argv[1:])
