"""Read AS symbol tables for ROM tools, native checks and emulator fixtures."""
from functools import lru_cache
import re

_SYMBOL = re.compile(r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]')
_HEADER = 'Symbol Table (* = unused)'


@lru_cache(maxsize=2)
def _symbols(table):
	# Cache only the table text. A rebuild at the same path can change symbols.
	return {name: int(value, 16) for name, value in _SYMBOL.findall(table)}


def parse_symbols(listing):
	"""Accept a complete AS listing or an extracted symbol table."""
	start = listing.find(_HEADER)
	# Source and opcode columns can look like hex labels. Keep full symbol
	# values and give each fixture its own dictionary for local overrides.
	return _symbols(listing[start:] if start >= 0 else listing).copy()


def symbols(path, *, require_table=False):
	data = path.read_bytes()
	start = data.find(_HEADER.encode('ascii'))
	if start < 0:
		if require_table and b'Symbol Table' not in data:
			raise ValueError(f'Assembler listing has no symbol table: {path}')
		return parse_symbols(data.decode('latin1'))
	return _symbols(data[start:].decode('latin1')).copy()
