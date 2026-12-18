"""Read AS symbol tables for ROM tools, native checks and emulator fixtures."""
import re

_SYMBOL = re.compile(r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]')


def parse_symbols(listing):
	"""Keep full values here. Callers that need a 24-bit bus address mask it."""
	return {name: int(value, 16) for name, value in _SYMBOL.findall(listing)}


def symbols(path):
	return parse_symbols(path.read_text())
