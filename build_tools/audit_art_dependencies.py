#!/usr/bin/env python3
"""Report candidate duplicate art and references; never delete files.

A same-name file or identical decoded pixel stream is not proof of redundancy:
raw authoring sheets, editor assets, historical import sources and separately
loaded runtime banks can intentionally coexist. Literal references are evidence,
not a full dependency graph (constructed paths and assembly macros may hide uses).
"""
from collections import defaultdict
from pathlib import Path
import argparse
import hashlib
import json
import re
import subprocess

from convert_s1_ss_background import moduled_art, kosinski_plus_decode
from import_ehz2_pp_background import nemesis

ROOT = Path(__file__).resolve().parents[1]
ART_FORMATS = {'.nem', '.kospm', '.kosp', '.unc', '.bin'}
TEXT_FORMATS = {'.asm', '.inc', '.py', '.lua', '.ini', '.cs', '.xml',
                '.json', '.md', '.txt', '.yml', '.yaml', '.sh', '.bat',
                '.ps1', '.cfg', '.toml'}


def role(path, line):
    if path == '_definitions/Compressed Assets.asm':
        return 'generated metadata'
    if path.endswith(('.asm', '.inc')):
        if re.search(r'\b(?:binclude|incbin|include)\b', line.split(';', 1)[0], re.I):
            return 'ROM/include'
        return 'assembly other'
    if path.startswith('SonLVL'):
        return 'editor'
    if path.startswith('build_tools/'):
        return 'test' if Path(path).name.startswith('check_') else 'tool'
    return 'documentation/other'


def pixels(path):
    if path.suffix.lower() == '.nem':
        return nemesis(path.read_bytes())
    if path.suffix.lower() == '.kospm':
        return moduled_art(path)
    if path.suffix.lower() == '.kosp':
        return kosinski_plus_decode(path.read_bytes())[0]
    return path.read_bytes()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path)
    args = p.parse_args()
    tracked = [name.decode('utf-8', errors='surrogateescape')
               for name in subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).split(b'\0')
               if name]
    art = [name for name in tracked if name.startswith('art/')
           and Path(name).suffix.lower() in ART_FORMATS and (ROOT/name).is_file()]
    names = defaultdict(list)
    stems = defaultdict(list)
    records = {}
    identical = defaultdict(list)
    for name in art:
        path = ROOT/name
        names[path.name.casefold()].append(name)
        stems[path.stem.casefold()].append(name)
        item = records[name] = {'bytes': path.stat().st_size, 'refs': {},
                                'ambiguous_refs': {}}
        try:
            raw = pixels(path)
            item['raw_bytes'] = len(raw)
            item['decoded_sha256'] = hashlib.sha256(raw).hexdigest()
            identical[item['decoded_sha256']].append(name)
        except (ValueError, IndexError, AssertionError, OverflowError, ZeroDivisionError) as exc:
            item['decode_error'] = repr(exc)
    # Single pass through tracked text files. Exact path references take
    # precedence; unique basename references can also find constructed paths.
    pattern = re.compile('|'.join(re.escape(n) for n in sorted(names, key=len, reverse=True)), re.I)
    for source in tracked:
        path = ROOT/source
        if source.startswith('art/') or path.suffix.lower() not in TEXT_FORMATS or not path.is_file():
            continue
        if path.stat().st_size > 8*1024*1024:
            continue
        for no, line in enumerate(path.read_text(errors='replace').splitlines(), 1):
            normalized = line.replace('\\\\', '/').replace('\\', '/').casefold()
            for hit in pattern.finditer(normalized):
                candidates = names[hit.group(0).casefold()]
                exact = [name for name in candidates if name.casefold() in normalized]
                found = exact or candidates
                field = 'refs' if exact or len(candidates) == 1 else 'ambiguous_refs'
                kind = role(source, line)
                for name in found:
                    refs = records[name][field].setdefault(kind, [])
                    loc = f'{source}:{no}'
                    if loc not in refs:
                        refs.append(loc)
    groups = []
    seen = set()
    for kind, values in (('same-name', stems.values()), ('identical-decoded', identical.values())):
        for group in values:
            if len(group) < 2 or not any(n.lower().endswith(('.nem', '.kospm', '.kosp')) for n in group):
                continue
            key = (kind, tuple(sorted(group)))
            if key in seen:
                continue
            seen.add(key)
            groups.append({'kind': kind, 'assets': group})
    print(f'{len(art)} art files; {len(groups)} candidate families; no automatic deletions')
    for group in groups:
        if group['kind'] != 'same-name':
            continue
        print('\n' + group['kind'] + ':')
        for name in group['assets']:
            data = records[name]
            refs = ', '.join(f'{k}={len(v)}' for k,v in sorted(data['refs'].items())) or 'no literal refs'
            digest = data.get('decoded_sha256', 'decode failed')[:12]
            print(f'  {name}: {data["bytes"]} B -> {data.get("raw_bytes", "?")} B [{digest}] {refs}')
            if not data['refs'].get('ROM/include'):
                for kind in ('tool', 'test', 'editor'):
                    for loc in data['refs'].get(kind, [])[:5]:
                        print(f'    {kind}: {loc}')
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps({'assets': records, 'groups': groups}, indent=2)+'\n')


if __name__ == '__main__':
    main()
