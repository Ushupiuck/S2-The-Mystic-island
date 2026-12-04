#!/usr/bin/env python3
"""Adapt the shared lives portrait and extract the raw Sonic HUD name strip.

The source already uses the shared slot order. Merge its legacy extra
blue (now $F) into blue $A; lit shoes use red $D, shadow corners red $E.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def sonic_lives():
	raw = bytearray((ROOT/'art/uncompressed/Sonic Lives Source.unc').read_bytes())
	assert len(raw) == 12*32
	for i, value in enumerate(raw[:4*32]):
		hi, lo = value >> 4, value & 15
		raw[i] = (10 if hi == 15 else hi) << 4 | (10 if lo == 15 else lo)
	for x, y in ((7, 13), (12, 13), (8, 14), (9, 14), (10, 14)):
		offset = ((x//8)*2+y//8)*32+(y%8)*4+(x%8)//2
		shift = 0 if x & 1 else 4
		assert raw[offset] >> shift & 15 == 14
		raw[offset] = raw[offset] & ~(15 << shift) | 13 << shift
	return bytes(raw)


def build():
	# The corrected portrait is already in the monitor icon bank. Keep only
	# its name strip here; both life HUDs use raw PLCs and share those portraits.
	(ROOT/'art/uncompressed/Sonic Life Text.unc').write_bytes(sonic_lives()[4*32:])

if __name__ == '__main__':
	build()
