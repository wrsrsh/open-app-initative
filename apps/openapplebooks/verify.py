#!/usr/bin/env python3
"""Offline checks for Books catalog resources, test mappings and reference links.

This tool only inspects repository files. It does not start Xcode or a simulator.
"""

import argparse
import hashlib
import json
import posixpath
import re
import struct
import xml.etree.ElementTree as XML
import zipfile
from pathlib import Path
from urllib.parse import unquote


ROOT = Path(__file__).resolve().parent
DOCS = ROOT / 'docs'
RESOURCES = ROOT / 'Sources' / 'Resources'
REFS = ROOT / 'references'


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8'))


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_epub(path):
    with zipfile.ZipFile(path) as archive:
        require(archive.testzip() is None, f"Invalid ZIP checksum in {path.name}")
        descriptor = archive.read('META-INF/container.xml')
        rootfile = XML.fromstring(descriptor).find('.//{*}rootfile')
        require(rootfile is not None, f"Missing package for {path.name}")
        opf = rootfile.attrib['full-path']
        package = archive.read(opf)
        doc = XML.fromstring(package)
        items = {
            item.attrib['id']: item.attrib['href']
            for item in doc.findall('.//{*}item')
            if item.attrib.get('media-type') in ('application/xhtml+xml', 'text/html')
        }
        spine = [ref.attrib['idref'] for ref in doc.findall('.//{*}itemref') if ref.attrib.get('linear') != 'no']
        skip = {'cover', 'titlepage', 'imprint', 'toc', 'copyright-page', 'colophon', 'uncopyright'}
        require(0 < len(spine) <= 2000, f"Invalid spine in {path.name}")
        total = len(descriptor) + len(package)
        texts = 0
        for ident in spine:
            if ident not in items:
                continue
            relative = unquote(items[ident].split('#', 1)[0])
            if Path(relative).stem.lower() in skip:
                continue
            key = posixpath.normpath(posixpath.join(posixpath.dirname(opf), relative))
            xml = archive.read(key)
            total += len(xml)
            require(len(xml) <= 8_000_000 and b'<!ENTITY' not in xml, f"Unsupported chapter in {path.name}")
            body = XML.fromstring(xml).find('.//{*}body')
            require(body is not None, f"No body in {path.name} {key}")
            if ''.join(body.itertext()).strip():
                texts += 1
        require(total <= 18_000_000 and texts, f"Unreadable extent for {path.name}")
        require(any(Path(x).name.lower() in {'cover.jpg', 'cover.jpeg', 'cover.png'} for x in archive.namelist()),
                f"No supported cover for {path.name}")
        return texts


def inspect_media():
    checks = {}
    for line in (DOCS / 'media.sha256').read_text().splitlines():
        digest, filename = line.split(maxsplit=1)
        checks[filename] = digest
    media = {path.name for path in RESOURCES.iterdir() if path.is_file() and not path.name.startswith('.')}
    require(media == set(checks), 'Missing or unindexed bundled reading media')
    chapters = {}
    for name, digest in checks.items():
        path = RESOURCES / name
        require(hashlib.sha256(path.read_bytes()).hexdigest() == digest, f"Digest mismatch for {name}")
        if path.suffix == '.epub':
            chapters[name] = inspect_epub(path)
        if path.suffix == '.m4a':
            with path.open('rb') as input_file:
                require(input_file.read(8)[4:] == b'ftyp', f"Missing media header for {name}")
    require(chapters.get('pride.epub') == 61, 'Austen chapter index changed')
    require(len(chapters) == 15, 'Catalog book count changed')
    audio = (ROOT / 'Sources' / 'Listening.swift').read_text()
    durations = re.search(r"static let chapters: \[Int\] = \[([0-9,\s]+)\]", audio)
    require(durations and len(re.findall(r"\d+", durations.group(1))) == 61, 'Austen track index changed')
    icons = RESOURCES / 'Assets.xcassets' / 'AppIcon.appiconset'
    entry = read_json(icons / 'Contents.json')['images'][0]
    raw = (icons / entry['filename']).read_bytes()
    require(raw[:8] == b'\x89PNG\r\n\x1a\n', 'The icon must be a PNG')
    require(struct.unpack('>IIBB', raw[16:26]) == (1024, 1024, 8, 2), 'The icon must be opaque 1024×1024 RGB')
    return {'checksums': len(checks), 'epubs': len(chapters), 'spine_documents': sum(chapters.values()),
            'audio_files': len([x for x in media if x.endswith('.m4a')]), 'icon': '1024x1024 RGB'}


def inspect_references(require_images):
    screens = read_json(REFS / 'screens.json')['screens']
    flows = read_json(REFS / 'flows.json')['flows']
    frames = read_json(REFS / 'flow-frames.json')
    atlas = (DOCS / 'atlas.md').read_text()
    issues = read_json(DOCS / 'issues.json')
    require(len(screens) == 273 and len(flows) == 82, 'Visual release changed. Review pair mappings.')
    require(len(issues) == 29 and len({i['milestone'] for i in issues}) == 6, 'Expected 29 issues across six milestones')
    for issue in issues:
        require(set(issue) == {'title', 'description', 'milestone', 'reference'}, f"Unexpected Linear issue shape {issue.get('title')}")
    issue_text = '\n'.join(issue['description'] for issue in issues)
    corrected = {15: (8, 62), 16: (5, 68), 29: (2, 120), 42: (2, 154), 43: (3, 157)}
    seen = set()
    placements = 0
    for flow in flows:
        number, url = flow['number'], flow['url']
        require(url in issue_text and url in atlas, f"Missing flow link {number}")
        sequence = [step['screen'] for step in frames[url.split('/')[-1]]]
        if number in corrected:
            pos, target = corrected[number]
            sequence[pos] = target
        require(len(sequence) == flow['count'], f"Wrong length in flow {number}")
        trail = ' → '.join(f"[{n:03}](#s{n:03})" for n in sequence)
        require(f"]({url}) | {trail} |" in atlas, f"Atlas sequence mismatch for flow {number}")
        seen.update(sequence)
        placements += len(sequence)
    require(seen == set(range(1, 274)), 'Not every screen is in the ordered flow index')
    images = 0
    for screen in screens:
        n, url = screen['number'], screen['url']
        require(url in issue_text and url in atlas, f"Missing issue or atlas link for screen {n:03}")
        require(atlas.count(f'<a id="s{n:03}"></a>') == 1, f"Missing or duplicate narrative for {n:03}")
        path = REFS / 'mobbin' / 'screens' / f'{n:03}.png'
        if path.is_file():
            with path.open('rb') as image:
                raw = image.read(24)
            require(raw[:8] == b'\x89PNG\r\n\x1a\n', f'Missing PNG header in {path.name}')
            require(struct.unpack('>II', raw[16:24]) in {(1179, 2676), (1180, 2676)}, f'Unexpected canvas in {path.name}')
            images += 1
        elif require_images:
            raise FileNotFoundError(path)
    return {'screens': len(screens), 'local_reference_images': images, 'flows': len(flows),
            'frame_placements': placements, 'issues': len(issues)}


def planned_captures():
    """Read direct and numbered attachment calls from every XCTest extension."""
    primary = ROOT / 'UITests' / 'OpenAppleBooksUITests.swift'
    require('image.lifetime = .keepAlways' in primary.read_text(), 'Attachments must survive successful tests')
    paths = sorted((ROOT / 'UITests').glob('*.swift'))
    ordered, declared, generated, extras = {}, {}, {}, []
    method = re.compile(r'(?m)^    (?:private )?func (test\w+)\(\)[^{]*\{(.*?)^    \}', re.S)
    shot = re.compile(r'\b(?:capture\(\s*"([A-Za-z0-9_-]+)"|snap\(\s*(\d+)\s*,\s*"([A-Za-z0-9_-]+)")')
    for path in paths:
        source = path.read_text()
        calls = 0
        for name, body in method.findall(source):
            require(name not in ordered, f'Duplicate test {name}')
            ordered[name] = []
            for direct, number, slug in shot.findall(body):
                calls += 1
                key = direct or f'books-{int(number):03}-{slug}'
                require(key not in declared and key not in extras, f'Repeated screenshot {key}')
                if not key.startswith('books-'):
                    extras.append(key)
                    continue
                index = key.split('-', 2)[1]
                require(re.fullmatch(r'[0-9]{3}', index) and 1 <= int(index) <= 273, f'Invalid screen {key}')
                if number:
                    generated[key] = index
                declared[key] = index
                ordered[name].append(key)
        require(calls == len(shot.findall(source)), f'Found a capture outside a test method in {path.name}')
    return ordered, declared, generated, extras


def planned_flows(ordered, pairs):
    """A flow only fits if its entire reference order occurs within one test."""
    frames = read_json(REFS / 'flow-frames.json')
    paths = {method: [pairs[k] for k in names] for method, names in ordered.items()}
    missing = []
    for flow in read_json(REFS / 'flows.json')['flows']:
        route = frames[flow['url'].split('/')[-1]]
        expected = [f"{step['screen']:03}" for step in route]
        for path in paths.values():
            remaining = iter(path)
            if all(key in remaining for key in expected):
                break
        else:
            missing.append(flow['number'])
    return missing


def inspect_test_mappings(refresh=False):
    ordered, declared, generated, extras = planned_captures()
    mapped = {}
    for filename in ('pairs.json', 'extra-pairs.json', 'study-pairs.json'):
        table = generated if refresh and filename == 'study-pairs.json' else read_json(DOCS / filename)
        require(not mapped.keys() & table.keys(), f'Duplicate key in {filename}')
        mapped.update(table)
    require(mapped == declared, 'Unmatched attachment declarations: ' + str(sorted(mapped.items() ^ declared.items())[:12]))
    targets = set(declared.values())
    missing = planned_flows(ordered, declared)
    screens = {s['number']: s['url'] for s in read_json(REFS / 'screens.json')['screens']}
    start, stop = '## Capture index\n', '## Flow index\n'
    atlas = (DOCS / 'atlas.md').read_text()
    require(atlas.count(start) == atlas.count(stop) == 1, 'Missing capture section boundaries')
    section = [start.rstrip(), '',
               f'The UI suite declares **{len(declared)} paired captures** for **{len(targets)} of 273 screens**. '
               f'The planned order covers **{82-len(missing)} of 82 flows** inside a single test per flow. '
               'These counts come from source code. The verification journal records the actual iOS results.', '',
               '[Baseline pairs](pairs.json) · [Additional direct captures](extra-pairs.json) · '
               '[Numbered checkpoints](study-pairs.json) · [Offline verifier](../verify.py)', '',
               'Run the entire OpenAppleBooksUITests class. Each method launches an isolated sample library. '
               'Some methods relaunch to check that an action persists. To investigate a single failure, run just its named method.', '']
    if missing:
        section += ['Flows that still need a continuous test in reference order include '
                    + ', '.join(f'[{i}](#f{i})' for i in missing) + '.', '']
    if extras:
        section += ['Additional unscored evidence includes ' + ', '.join('`'+x+'`' for x in extras) + '.', '']
    for name in sorted(ordered, key=lambda n: (n != 'testCheckpoints', n)):
        if not ordered[name]:
            continue
        section += ['### ' + name, '', '| Attachment | Screen | Reference |', '| --- | --- | --- |']
        for label in ordered[name]:
            key = declared[label]
            section.append(f'| `{label}` | [{key}](#s{key}) | [Mobbin]({screens[int(key)]}) |')
        section.append('')
    updated = atlas.split(start)[0] + '\n'.join(section) + '\n' + stop + atlas.split(stop)[1]
    if refresh:
        (DOCS / 'study-pairs.json').write_text(json.dumps(generated, indent=2, sort_keys=True) + '\n')
        (DOCS / 'atlas.md').write_text(updated)
    else:
        require(updated == atlas, 'Update the capture index with --refresh-index')
    return dict(methods=len(ordered), paired=len(declared), unique_planned_screens=len(targets),
                ordered_flows=82-len(missing), unscored=len(extras))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--require-images', action='store_true', help='Require the local Mobbin PNG archive')
    parser.add_argument('--refresh-index', action='store_true', help='Refresh the numbered pairs and capture section only')
    args = parser.parse_args()
    print(json.dumps({'media': inspect_media(), 'references': inspect_references(args.require_images),
                      'test_mappings': inspect_test_mappings(args.refresh_index)}, indent=2))
