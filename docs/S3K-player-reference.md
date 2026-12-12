# S3&K player reference consolidation

Source: sonicretro/skdisasm at 73de97c6b55055bcb8089c1d55d006b02136f163.
Comparison: sonicretro/s2disasm at c336fede00092017f48c9d7851e0d3728c4fae2b (knuckles-in-sonic-2), previously extracted in Mystic Island commit 3ca304a42c4c479468d52e03c2ffb27907ec4918.
Credit: Sega, Clownacy and the sonicretro disassembly contributors.

Applied to the unassembled S3K Player.asm only:
- KiS2's wall-first contact dispatch, compact glide/slide/climb probe radii, and restoration of configurable standing radii.
- Correct horizontal grab-probe axis. Restore radii on the ledge transition as well as ordinary exits.
- Keep S3&K idle floor detection, but preserve the actual landing distance and zero the idle animation delta only on the nonlanding path; support inverted gravity.
- Make the six skidding fixes and the 60-frame Super/Hyper timer unconditional.
- Apply Clownacy's transformation roll-state cleanup and lowering-camera death-plane correction (all three characters).
- Already present: facing-aware wall pushing, overspeed air control, ring timer initialization, end-of-act transform guard, dynamic landing radii and the $FC animation command cutoff.

Not copied blindly:
- KiS2's a2 KillCharacter fix is for S2's calling convention; S3&K's Kill_Character accesses a0.
- The optional S2 spindash camera-delay fix changes the camera consumer's data format; retain S3&K's format pending integration with Mystic Island's camera.
- KiS2 disables gliding during old Sonic 2 demos; this is a demo compatibility policy, not a universal Knuckles fix. Keep native S3&K behavior here and decide on our demo policy during integration.
- Keep S3&K reverse gravity, Hyper attack, sound calls, balancing and ledge behavior. No frame-ID remapping or live player integration yet.

Static source edits only: the extracted file has unresolved native engine symbols and is not assembled by Mystic Island. Test corner contacts, idle wall climbing, rising floors, sliding off ledges, and transformed/miniature collision radii during integration.
