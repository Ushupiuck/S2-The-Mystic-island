# Title background: Sonic CD special stage 4

Source: sonicretro/scddisasm at f8cf3f0af7bf419d18182ba98554f09307ad3cc6, src/Special Stage/Data/Stage 4 and Main.asm.

The original two-plane scenery is adapted to a stationary title emblem on Plane A and the main scenery on Plane B. Floating islands occupy the upper band; distant mountains and the broad waterfall share the middle band, with no blue gap below the cliffs. The original waterfall lip and lower waterfall occupy rows 25-27. The front islands and towers from source B rows 11-15 are transparent, low-priority sprites, with original pixels and baked tile flips. The detached dithered clouds are omitted from this foreground layer. Their 17 hardware pieces share 46 tiles. Pieces are culled before SAT insertion and scroll at 1 px/frame, independently of the main waterfall at 1/2 px/frame. The prompt remains at Y=184 and blinks on Plane A instead of spending 15 SAT slots at the same height.

Palette line 1 holds scenery; line 4 indices 2/C/D/E/F hold water. Font and opening-star colors are isolated. The custom title palette controller owns the reveal and cycles.

VRAM chain: 271 emblem tiles, 667 character tiles, 233 background plane tiles, 46 foreground sprite tiles, 70 font tiles, end $507 exclusive. The background and island art are a single Kosinski Plus bank; both maps are also Kosinski Plus. Character art is unchanged.
