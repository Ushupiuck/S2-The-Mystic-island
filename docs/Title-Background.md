# Title background: Sonic CD special stage 4

Source: sonicretro/scddisasm at f8cf3f0af7bf419d18182ba98554f09307ad3cc6, src/Special Stage/Data/Stage 4 and Main.asm.

The original two-plane scenery is adapted to a stationary title emblem on Plane A and the main scenery on Plane B. Floating islands occupy the upper band; distant mountains and the broad waterfall share the middle band, with no blue gap below the cliffs. The upper waterfall begins with its original crest at row 20; the lower waterfall starts at row 25. Both alternate the source body with a new two-tile variant matching the source's top and bottom pixel rows, preventing hard vertical seams. The variant continues the original forward C/D/E/F index progression (one full cycle per column across each 16-pixel pair), rather than reversing it. Row 27 continues falling water instead of displaying a third crest. The front islands and towers from source B rows 11-15 are transparent, low-priority sprites, with original pixels and baked tile flips. The detached dithered clouds are omitted from this foreground layer. Their 17 hardware pieces share 46 tiles. Pieces are culled before SAT insertion and scroll at 1 px/frame, independently of the main waterfall at 1/2 px/frame. PRESS START blinks at Y=184 on Plane A. Horizontal scroll shifts its eight scanlines four pixels to center the eleven-tile prompt. It uses the same font bank as Level Select and occupies no sprite slots.

Palette line 1 holds scenery; line 4 indices 2/C/D/E/F hold water. Font and opening-star colors are isolated. The custom title palette controller owns the reveal and cycles. The emblem and numeral fade together over 63 frames using 21 interleaved RGB updates (every three frames); the white background flash recovers over 35 frames with a 2/2/1-frame cadence. The three channels are staggered by one subphase, permitting intermediate luminance levels with at most one DAC-step tint in neutral colors, without temporal flicker. Final palette values are exact.

VRAM chain: 271 emblem tiles, 667 character tiles, 235 background plane tiles, 46 foreground sprite tiles, 70 font tiles, end $509 exclusive. The background and island art are a single Kosinski Plus bank; both maps are also Kosinski Plus. Character art is unchanged.

## Title selector and Options

Either controller can press Start after the title intro. The blip opens the
selector on 1 PLAYER. Up or Down moves between 1 PLAYER and OPTIONS, and stars
bracket the active label. Start, A or C confirms. B returns to the title.

Enter the existing Up, Down, Down, Down, Down, Up title code to make the
second page available. Right opens the LEVEL SELECT page and Left returns to
the first page. The arrows appear once the page is available. Confirming
LEVEL SELECT opens the existing [act menu](Levels.md).

1 PLAYER launches the normal new game with the chosen character setting
until the save screen and SRAM are implemented. Options currently exposes
PLAYER SELECT and SOUND TEST. Left and Right change the selected setting.
A or C plays the displayed sound from SOUND TEST. B or Start returns to the
selector. The Debug sound code is handled in Level Select.

The boxed settings and directional controls follow the
[Sonic 2 Final options routines](https://github.com/sonicretro/s2disasm/blob/42e79d28e4101d021c688279526c8669f97b9be7/s2.asm#L12119-L12294).
The selector and Options share Level Select's animated background, glyphs
and palette. The brackets use the shared asterisk glyph. Four mirrored
frame tiles sit immediately after the font in VRAM. Selection changes
redraw the occupied rows.
The original backdrop stays in the chunk-table overlay so paging exposes
the existing animated tiles without decoding the background again.
