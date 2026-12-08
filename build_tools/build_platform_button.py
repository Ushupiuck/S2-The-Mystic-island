#!/usr/bin/env python3
"""Pack the independent editable portable button; never read the SMZ atlas."""
from pathlib import Path
from import_scrap_madness import nemesis_compress
from check_sprite_assets import frames

ROOT = Path(__file__).resolve().parents[1]


def main():
    raw = (ROOT / 'art/uncompressed/Platform button.unc').read_bytes()
    rows = frames((ROOT / 'mappings/sprite/Platform button.bin').read_bytes())
    assert len(raw) == 8*32 and len(rows) == 2
    for row in rows:
        for _, size, word, _ in row:
            assert (word&2047)+((size>>2)+1)*((size&3)+1) <= len(raw)//32
    (ROOT / 'art/nemesis/Platform button.nem').write_bytes(nemesis_compress(raw))


if __name__ == '__main__':
    main()
