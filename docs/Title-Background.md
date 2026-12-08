# Title background: Sonic CD special stage 4

Source: sonicretro/scddisasm at f8cf3f0af7bf419d18182ba98554f09307ad3cc6, src/Special Stage/Data/Stage 4 and Main.asm (LoadSS4Data, CopyHScroll_SS4, PalCycle_SS4).

The original stage uses both VDP planes. Mystic Island reserves Plane A for the emblem, so the source floating islands (B rows 3–8), mountain (A rows 3–13), lower islands (B rows 11–15) and water (A rows 14–15, repeated) occupy nonoverlapping bands on Plane B, preceded by three blank sky rows. This is a title-screen adaptation, not a pixel-identical two-plane scene. Background pixels retain their original colors, flips and silhouettes; duplicate tiles are merged. Palette line 1 holds the source scenery ramp, while line 4 indices 2/C/D/E/F hold water (font indices 1/6/7/8/9 remain unchanged). The introductory stars borrow only 3/4/5/6/B. Cycles begin after the reveal/flash. Row scroll velocities are 1/4, 1/2 and 1 pixel per frame.

Character graphics remain compressed and fully resident. VRAM is chained: emblem 271 tiles, characters 667, scenery 268, font 70, end $4FC (exclusive). All three background runtime assets use Kosinski Plus. No DPLC conversion.
