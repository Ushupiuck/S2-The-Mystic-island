#!/usr/bin/env python3
"""Temporary driver-revamp aid: copy the Z80 section of AS's listing verbatim."""
import argparse
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def extract(listing):
    lines = listing.splitlines(keepends=True)
    # Source text appears after the address/opcode columns. Prefer the CPU
    # transition; the include marker also captures the driver's RAM declarations.
    include = re.compile(r'\binclude\s+"s2\.sounddriver\.asm"\s*(?:;.*)?$', re.I)
    cpu = re.compile(r'\bCPU\s+Z80UNDOC\s*(?:;.*)?$', re.I)
    end = re.compile(r'\bSnd_Driver_End:\s*(?:;.*)?$', re.I)
    first = re.compile(r'\bdi\s*;\s*disable interrupts\s*$', re.I)
    last = re.compile(r'\bjp\s+zFinishBGMLoad\s*(?:;.*)?$', re.I)

    def unique(pattern):
        matches = [i for i, line in enumerate(lines) if pattern.search(line)]
        return matches[0] if len(matches) == 1 else None

    start = unique(include)
    if start is None:
        start = unique(cpu)
    if start is None:
        start = unique(first)
    stop = unique(last)
    if stop is None:
        boundary = unique(end)
        if boundary is not None and start is not None:
            # Exclude the parent source's RESTORE and ROM reservation lines.
            restores = [i for i in range(start+1, boundary)
                        if re.search(r'\brestore\s*(?:;.*)?$', lines[i], re.I)]
            if restores:
                stop = restores[-1]-1
    if start is None or stop is None or stop <= start:
        raise ValueError('Cannot locate a complete Z80 section in md-main.lst')
    section = ''.join(lines[start:stop+1])
    if not all(name in section for name in
               ('zWriteFMIorII', 'zDACDecodeTbl', 'zReadPagedScore')):
        raise ValueError('Z80 section is incomplete')
    return section


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
    parser.add_argument('--output', type=Path, default=ROOT/'z80-driver.lst')
    args = parser.parse_args()
    args.output.unlink(missing_ok=True)
    # Preserve source indentation, address columns, and original line endings.
    with args.listing.open(encoding='latin-1', newline='') as source:
        section = extract(source.read())
    with args.output.open('w', encoding='latin-1', newline='') as output:
        output.write(section)
    print(f'{args.output.name}: {len(section.splitlines())} listing lines '
          f'({len(section):,} bytes)')


if __name__ == '__main__':
    main()
