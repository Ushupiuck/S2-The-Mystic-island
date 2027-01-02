using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Drawing;
using System.IO;
using System.Linq;
using SonicRetro.SonLVL.API;

namespace MysticIsland.ObjectDefinitions
{
	// IDs and assets are supplied by the per-zone lists. Subtype controls below
	// follow this project's handlers, including its imported and custom objects.
	public class RuntimeObject : ObjectDefinition
	{
		private ObjectData data;
		private string behavior;
		private Sprite[] frames, alternate, scenery, platformBodies, doorPreviews;
		private byte[] groups, routes, swingSine, swingPresets;
		private Point[] spinCurve;
		private Sprite curveGuide, rectangleGuide;
		private readonly List<PropertySpec> properties = new List<PropertySpec>();

		public override void Init(ObjectData definition)
		{
			data = definition;
			behavior = Setting("behavior", "Static");
			LevelData.Log("Loading Mystic Island object: " + data.Name);
			if (data.Art != null)
			{
				MultiFileIndexer<byte> art = new MultiFileIndexer<byte>();
				foreach (SonicRetro.SonLVL.API.FileInfo file in data.Art)
					art.AddFile(new List<byte>(ObjectHelper.OpenArtFile(file.Filename, data.ArtCompression)), file.Offset);
				byte[] map = data.MapFile != null ? LevelData.ReadFile(data.MapFile, data.MapCompression)
					: data.MapAsmLabel == null ? LevelData.ASMToBin(data.MapFileAsm, data.MapVersion)
					: LevelData.ASMToBin(data.MapFileAsm, data.MapAsmLabel, data.MapVersion);
				byte[] dplc = data.DPLCFileAsm == null ? null : LevelData.ASMToBin(data.DPLCFileAsm, data.DPLCVersion);
				byte[] pixels = art.ToArray();
				// Each mapping starts at its own tile within the packed CPZ atlas.
				int firstTile = int.Parse(Setting("firsttile", "0"));
				if (firstTile != 0) pixels = pixels.Skip(firstTile * 32).ToArray();
				if (behavior == "Junction")
				{
					// The independent Bomb bank now sits between the atlas and gap.
					int row = ByteConverter.ToUInt16(map, 0);
					int gapOffset = Math.Min(ByteConverter.ToUInt16(map, row + 4) & 2047,
						ByteConverter.ToUInt16(map, row + 10) & 2047) * 32;
					Array.Resize(ref pixels, gapOffset + 4 * 32);
					Array.Copy(File.ReadAllBytes("../art/uncompressed/SMZ Junction Gap.unc"), 0, pixels, gapOffset, 4 * 32);
				}
				frames = behavior == "Eggman"
					? RenderBossCockpits(pixels, map, data.Palette, int.Parse(Setting("mapframes", "11")))
					: Render(pixels, map, data.Palette, dplc, data.DPLCVersion, int.Parse(Setting("mapframes", "0")));
				if (behavior == "Spring") alternate = Render(pixels, File.ReadAllBytes("../mappings/sprite/Spring (Yellow).bin"), data.Palette, null, EngineVersion.S2, 9);
				if (behavior == "Bomb") alternate = Render(File.ReadAllBytes("../art/uncompressed/MMZ2 Editor Atlas.unc"), File.ReadAllBytes("../mappings/sprite/MMZ BigBom 1.bin"), 0, null);
				if (behavior == "MMZMechaBu") alternate = Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ MechaBu Saw.bin"), 0, null);
				if (behavior == "Dango") alternate = Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ Dango 2.bin"), 0, null);
				if (behavior == "MMZLaser") alternate = Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ Laser 2.bin"), 0, null);
				if (behavior == "PohBee") alternate = Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ PohBee Alternate.bin"), 0, null);
				string rail = Setting("sawrail", "");
				if (behavior == "Saw" && rail.Length != 0)
					alternate = Render(pixels, File.ReadAllBytes(rail), 0, null);
				if (behavior == "VerticalDoor" && Setting("metaldoor", "false") == "true")
				{
					doorPreviews = new[] { frames[data.Frame],
						Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ Door 2.bin"), data.Palette, null)[data.Frame],
						Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ Door 3.bin"), data.Palette, null)[data.Frame],
						Render(pixels, File.ReadAllBytes("../mappings/sprite/MMZ TubeDoor.bin"), data.Palette, null)[6] };
				}
			}
			else frames = new[] { Outline(16, 16) };

			switch (behavior)
			{
				case "Spring":
					Bits("Direction", 4, 7, "Vertical and diagonal use YFlip for down; XFlip controls horizontal direction.", "Vertical", "Horizontal", "Reserved 1", "Diagonal", "Reserved 2", "Invalid 1", "Invalid 2", "Invalid 3");
					Bits("Color", 1, 1, "Spring strength.", "Red", "Yellow");
					Bits("Twirl", 0, 1, "Twirl after launching.", "No", "Yes");
					Bits("Layer", 2, 3, "Collision path after launch.", "No Change", "Layer 1", "Layer 2", "No Change 2");
					Bits("Contact path", 11, 3, "Collision path required before launch; independent of Layer. Uses the common object path filter bits.", "Any", "Any (unfiltered)", "Layer 1 only", "Layer 2 only");
					break;
				case "PathSwapper":
					if (data.Art != null)
					{
						alternate = frames;
						Bits("Appearance", 15, 1, "MMZ artwork and player turn; low-byte path/priority settings remain shared.", "Invisible switch", "MMZ revolving door");
					}
					LoadPathSwapperMarkers();
					Bits("Length", 0, 3, "Invisible switch length; the runtime tests half this distance on either side of the origin.", "64 pixels", "128 pixels", "256 pixels", "512 pixels");
					Bits("Direction", 2, 1, "X flip changes only sprite priority on an invisible switch.", "Vertical (cross left/right)", "Horizontal (cross up/down)");
					Bits("Right / down path", 3, 1, "Collision path after crossing right or down.", "Primary ($C / $D)", "Secondary ($E / $F)");
					Bits("Left / up path", 4, 1, "Collision path after crossing left or up.", "Primary ($C / $D)", "Secondary ($E / $F)");
					Bits("Right / down priority", 5, 1, "Sprite priority after crossing right or down.", "Low", "High");
					Bits("Left / up priority", 6, 1, "Sprite priority after crossing left or up.", "Low", "High");
					Bits("Ground only", 7, 1, "Ignore airborne characters.", "No", "Yes");
					break;
				case "AutoSpin":
					LoadAutoSpinMarkers();
					Bits("Length", 0, 3, "Length of the entrance line.", "64 pixels", "128 pixels", "256 pixels", "512 pixels");
					Bits("Axis", 2, 1, "X-flip reverses the inward crossing.", "Left to right", "Top to bottom");
					Bits("Ground only", 5, 1, "Require contact with the ground when crossing.", "No", "Yes");
					break;
				case "Eggman":
					Bits("Pilot", 0, 1, "Character piloting this boss.", "Eggman", "EggRobo");
					byte[] hullArt = ObjectHelper.OpenArtFile("../art/moduled kosinski/Old Eggpod.kospm", CompressionType.KosinskiPlusM);
					string bodyMap = Setting("bodymap", "");
					byte[] hullMap = bodyMap.Length == 0
						? LevelData.ASMToBin("../mappings/sprite/GHZ Boss Hull.asm", "Map_Eggman", EngineVersion.S3K)
						: LevelData.ASMToBin(bodyMap, EngineVersion.S3K);
					alternate = Render(hullArt, hullMap, 0, null, EngineVersion.S2, 1);
					break;
				case "Signpost":
					Bits("Entry", 0, 3, "Placed signs can launch on a fast crossing. Falling signs start above the camera. The SMZ2 Mecha trap spins to Mecha, is destroyed, and gives the real sign only after the fight.", "Placed", "Falling from sky", "SMZ2 Mecha trap");
					Bits("Finish height", 2, 1, "For a single exit, ignore unfinished paths 128 pixels or more below the sign. Flight above it always counts.", "Any height", "Exclude lower paths");
					Bits("Multiple exits", 3, 1, "Mark each alternate placed sign. The closest height wins at its X and removes the others. Overrides Finish height.", "No", "Yes");
					break;
				case "Staircase":
					Bits("Activation", 0, 1, "Four blocks start flat. Automatic variants immediately travel to their stepped positions.", "Wait for contact", "Automatic");
					Bits("Trigger side", 1, 1, "Used when waiting for contact; both players can trigger any step.", "Top", "Bottom");
					Bits("Direction", 2, 1, "First offset reaches 128 pixels, with the other offsets at 96, 64 and 32. X flip reverses the step order.", "Down", "Up");
					break;
				case "Bridge": Bits("Length", 0, 255, "Number of 16-pixel bridge logs. Existing layouts use 8 to 16."); break;
				case "Hanging":
					Bits("Grip count / span", 0, 63, "Traversable: 1-63 metal handholds, 32 pixels apart; zero means one. Classic: span in 32-pixel units, zero means 56 pixels.");
					Bits("Final grip", 6, 1, "Traversable only: release on reaching the final grip. X flip selects the left end.", "Stay hanging", "Drop at end");
					Bits("Mode", 7, 1, "Classic is an invisible fixed grip. Traversable draws a repeated FBZ row; the act must load Nem_HangingSurface at ArtTile_HangingSurface.", "Classic", "Traversable");
					Bits("Support release", 8, 1, "Release on actual foot contact with terrain or an object's solid top; positive floor-probe distances never release.", "Enabled", "Disabled");
					Bits("Sound", 9, 1, "Grab and hand-over-hand sound.", "Enabled", "Silent");
					Bits("Handhold art", 10, 1, "Traversable only: hide the metal row when terrain or parent art already supplies the handles.", "Draw metal handholds", "Invisible controller");
					break;
				case "PullChain":
					Bits("Travel / 8 pixels", 0, 127, "Extension in 8-pixel units (0-1016 pixels), at 2 pixels per update. Zero is a stationary hanging chain.");
					Bits("Resting end", 7, 1, "Starts at this end. Either player hanging moves it to the other end; it returns only after both release.", "Raised; pull down", "Lowered; pull up");
					Bits("Resting links", 8, 15, "0-15 links of 16 pixels at the raised end. The placement origin is the fixed ceiling anchor.");
					Bits("Sound", 12, 1, "Grab sound through the shared hanging controller.", "Enabled", "Silent");
					Bits("Support release", 13, 1, "Release onto actual terrain or solid-object support, as with D9.", "Enabled", "Disabled");
					break;
				case "Platform":
					LoadPlatformBodies();
					PlatformMountProperties();
					properties.Add(new PropertySpec("Movement", typeof(int), "Object settings", "S3&K movement with centred S1 vertical travel. Falling is a separate option: an occupied platform completes its current trip before falling.", null,
						Choices("Stationary", "Horizontal (64 px)", "Horizontal (128 px)", "Vertical (64 px)", "Vertical (128 px)", "Diagonal up (128 by 64 px)", "Diagonal down (128 by 64 px)", "Rising ceiling trap", "Square (32 px)", "Square (96 px)", "Square (160 px)", "Square (224 px)", "Horizontal (256 px, eased)", "Vertical (96 px)", "Switch: rise 512 px"),
						obj => Math.Min(Subtype(obj) & 15, 14), (obj, value) => {
							int word = Subtype(obj), mode = Convert.ToInt32(value);
							SetSubtype(obj, (word & ~15) | (mode == 14 ? ((word & 15) == 14 ? 14 : 15) : mode));
						}));
					Bits("Artwork", 4, 7, "Body appearance and dimensions. The act must load its art bank. Reserved 5-7 use terrain frame 0.", "Terrain frame 0", "Terrain frame 1", "Swing platform", "Swing platform with rail", "Large spikeball");
					PlatformInteraction();
					Bits("Rider sag", 7, 1, "Independent of movement: depress up to 4 pixels under either rider. The rising ceiling trap always ignores sag.", "Rigid", "Sag");
					Bits("Phase / corner", 13, 3, "Non-switch movements only. XOR with placement X/Y flips; squares use all four corners, other oscillations use bit 0.", "0", "1", "2", "3");
					Bits("Falling", 12, 1, "Either standing rider arms it. Finish the current leg/corner, switch rise or ceiling trip before falling. Stationary platforms wait 30 updates. Falling carries for 32 updates, then releases riders and grips.", "Disabled", "After arriving");
					properties.Add(new PropertySpec("Switch channel", typeof(int), "Object settings", "Switch-rise movement only; channel 0-15, independent of Falling.", null,
						obj => ((Subtype(obj) >> 13) & 7) | ((Subtype(obj) & 15) == 14 ? 8 : 0),
						(obj, value) => {
							int word = Subtype(obj), channel = Convert.ToInt32(value) & 15;
							if ((word & 15) >= 14) SetSubtype(obj, (word & ~0xE00F) | ((channel & 7) << 13) | (channel >= 8 ? 14 : 15));
						}));
					break;
				case "MovingBlock":
					if (Setting("smzsliding", "false") == "true")
						frames[3] = Load("../art/moduled kosinski/SMZ Sprite Atlas.kospm", CompressionType.KosinskiPlusM, "SMZ MBlock.bin", 0)[3];
					goto case "CPZPlatform";
				case "CPZPlatform":
					Bits("Movement", 0, 15, "Low-nibble movement routine. X flip reverses oscillation phase and fast-slide direction.", "Stationary", "Horizontal (96 px)", "Move right when stood on", "Move right, stop at wall (internal)", "Move right when stood on, then fall at wall", "Move right, fall at wall (internal)", "Falling (internal)", "Switch 2 raft (LZ1)", "Vertical (128 px)", "Fast slide when stood on", "Fast sliding (internal)");
					Bits("Shape", 4, 15, "Mapping / collision configuration. Only frames 0 to 4 have configuration entries.", Enumerable.Range(0, Math.Min(5, frames.Length)).Select(i => "Frame " + i).ToArray());
					break;
				case "CPZLift":
					Bits("Movement", 0, 15, "Final CPZ movement. X flip reverses horizontal and vertical travel.",
						"Reserved 0", "Horizontal", "Vertical", "Reserved 3", "Reserved 4", "Reserved 5", "Elevator up", "Elevator down",
						"Orbit 0", "Orbit 1", "Orbit 2", "Orbit 3", "Reverse orbit 0", "Reverse orbit 1", "Reverse orbit 2", "Reverse orbit 3");
					Bits("Width", 4, 1, "Selects platform art and contact width.", "64 px", "48 px");
					break;
				case "CPZSquare":
					Bits("Side length", 0, 1, "The placement flips select the starting edge.", "32 px", "96 px");
					break;
				case "CPZLever":
					Bits("Strength", 0, 3, "Vertical launch speed.", "4 px", "6 px", "8 px", "10 px");
					break;
				case "CPZTube":
					Bits("Entry", 0, 3, "Approach rectangle and bend.", "Left", "Right", "Wide", "Left alternate");
					Bits("Connection", 2, 15, "Links are absolute stage coordinates.");
					break;
				case "BlueBalls":
					Bits("Droplets", 0, 15, "Total including the lead droplet. Each following droplet starts three frames later.",
						Enumerable.Range(1, 16).Select(n => n.ToString()).ToArray());
					properties.Add(new PropertySpec("Motion", typeof(int), "Object settings", "X flip reverses travel. Two-pipe outlets are 96 pixels apart.", null,
						Choices("Arc", "Two pipes"), obj => (Subtype(obj) & 0xF0) == 0 ? 0 : 1,
						(obj, value) =>
						{
							// All nonzero upper nibbles mean pipes. Preserve the authored one on round trips.
							int subtype = Subtype(obj);
							if ((int)value == 0) SetSubtype(obj, (ushort)(subtype & ~0xF0));
							else if ((subtype & 0xF0) == 0) SetSubtype(obj, (ushort)(subtype | 0x10));
						}));
					break;
				case "BallHog":
					alternate = Load("../art/moduled kosinski/Enemy Ballhog (Vertical).kospm", CompressionType.KosinskiPlusM, "Vertical Ballhog.bin", 1);
					properties.Add(new PropertySpec("Behavior", typeof(int), "Ballhog", "$00-$0F horizontal; $10 timed vertical; $11-$1E and $801F-$FFFF moving vertical; $1F-$801E stationary vertical. Comparisons and timer wrap use words.", null,
						Choices("Horizontal", "Vertical, timed", "Vertical, moving", "Vertical, stationary"), obj => HogMode(Subtype(obj)),
						(obj, value) => { int mode = (int)value; if (mode != HogMode(Subtype(obj))) SetSubtype(obj, HogSubtype(mode, Convert.ToInt32(BombSeconds(Subtype(obj))))); }));
					properties.Add(new PropertySpec("Bomb lifetime (seconds)", typeof(double), "Ballhog", "Delay * 60 frames. Timed mode $10 uses 255 frames. Other delays wrap in the runtime's 16-bit frame timer.", null,
						obj => BombSeconds(Subtype(obj)),
						(obj, value) => { int mode = HogMode(Subtype(obj)); if (mode != 1 && Convert.ToDouble(value) != BombSeconds(Subtype(obj))) SetSubtype(obj, HogSubtype(mode, Convert.ToInt32(value))); }));
					break;
				case "Swing":
					LoadPlatformBodies();
					PlatformMountProperties();
					swingPresets = ReadWordTable("../objects/Common/18 Platforms.asm", "Platform_SwingPresets", "Platform_SwingPresets_End");
					swingSine = File.ReadAllBytes("../misc/sinewave.bin");
					Bits("Chain length", 0, 15, "0-8 links; reserved values 9-F safely clamp to 8. The body rests 8 pixels beyond the chain.", Enumerable.Range(0, 9).Select(i => i + " links").ToArray());
					Bits("Movement", 4, 7, "Independent of collision and detachment. Either player activates the lifts. X flip selects the half-swing side / momentum rail side.", "Normal swing", "Half-swing", "Stationary", "Continuous rotation", "ICZ player momentum", "SOZ half-circle lift", "DEZ quarter-circle lift", "Proximity trap");
					PlatformInteraction();
					properties.Add(new PropertySpec("Artwork", typeof(int), "Object settings", "Independent body appearance. The editor selects the matching swinging-platform object variant; subtype and payload settings stay intact.", null,
						Choices("Terrain frame 0", "Terrain frame 1", "Swing platform", "Swing platform with rail", "Large spikeball"),
						obj => SwingArt(obj.ID), (obj, value) => { obj.ID = new byte[] { 0xDB, 0xDC, 0x17, 0xDD, 0xDE }[Convert.ToInt32(value)]; }));
					Bits("Material sound", 7, 1, "Optional impact/lift sound from SwingingPtfm_Sounds; silent entries remain silent.", "Silent", "Enabled");
					Bits("Detachable", 12, 1, "Release at the movement's endpoint. ICZ uses its fast breakaway; detached bodies bounce/slide on terrain or float on enabled water.", "Attached", "Detachable");
					Bits("Impulse relay", 13, 1, "Physical contact transfers an impulse between opted-in bodies. Stationary members forward it without moving.", "Disabled", "Enabled");
					Bits("Orientation / phase", 14, 3, "Rotate the entire movement by quarter turns; placement X/Y flips independently mirror the path. SOZ supports vertical or horizontal endpoints and either curve.", "0 degrees", "90 degrees", "180 degrees", "270 degrees");
					break;
				case "Scenery":
					scenery = new[] {
						Load("../art/nemesis/HPZ bridge.nem", CompressionType.Nemesis, "obj1D_HPZ.bin", 3)[3],
						Load("../art/nemesis/HPZ Pulsing Ball.nem", CompressionType.Nemesis, "HPZ Pulsing Orb.bin", 3)[0],
						Load("../art/nemesis/EHZ bridge.nem", CompressionType.Nemesis, "obj1D_EHZ.bin", 2)[1],
						Load("../art/nemesis/GHZ Bridge.nem", CompressionType.Nemesis, "obj1D_GHZ.bin", 2)[1],
						Load("../art/nemesis/HTZ zip-line platform.nem", CompressionType.Nemesis, "HTZ Descending lift.bin", 2)[3],
						Load("../art/nemesis/HTZ zip-line platform.nem", CompressionType.Nemesis, "HTZ Descending lift.bin", 2)[4],
						Load("../art/nemesis/HTZ zip-line platform.nem", CompressionType.Nemesis, "HTZ Descending lift.bin", 2)[1] };
					Bits("Appearance", 0, 15, "Index into Scen_Conf.", "HPZ bridge decoration", "HPZ pulsing orb", "EHZ bridge stake", "GHZ bridge stake", "Lift cable support A (frame 3)", "Lift cable support B (frame 4)", "Detached lift suspension (frame 1)");
					Bits("Animation", 4, 15, "Upper nibble selects the scenery animation.", "Stationary", "Animation 0", "Animation 1");
					break;
				case "Newtron":
					alternate = Load("../art/moduled kosinski/Enemy Newtron.kospm", CompressionType.KosinskiPlusM, "Newtron.asm", 1);
					Bits("Behavior", 0, 255, "Custom third variant uses Newtron_Type03.", "Blue: ground runner", "Green: missile, then vanish", "Green: hybrid"); break;
				case "Caterkiller":
					alternate = Load("../art/nemesis/Enemy Kemusi.nem", CompressionType.Nemesis, "Kemusi.bin", 1);
					Bits("Variant", 0, 255, "The level must load the matching art bank. Scrap Madness Act 1 loads Caterkiller; Act 2 loads both families. Damaged Kemusi has a vulnerable body and moves at half speed.", "Caterkiller", "Kemusi", "Damaged Kemusi");
					break;
				case "Fireball":
				case "FireballSpawner":
					Bits("Arc strength", 0, 3, "Initial arc speed; Y flip mirrors velocity/gravity. Straight shots use two pixels/update.", "-$400", "-$500", "-$600", "-$700");
					Bits("Straight flight", 2, 1, "Off: arc away from the floor/roof and return with gravity. On: fly until terrain impact.", "Disabled", "Enabled");
					Bits("Straight axis", 3, 1, "Applies to straight flight. X flip selects left instead of right; Y flip selects down instead of up.", "Vertical", "Horizontal");
					if (behavior == "FireballSpawner") Bits("Interval", 4, 15, "30-update increments; values above 5 clamp to 180 updates.", "30 updates", "60 updates", "90 updates", "120 updates", "150 updates", "180 updates");
					break;
				case "Chopper": Bits("Jump velocity", 0, 255, "Index into the eight-entry jump-speed table.", "-$400", "-$480", "-$500", "-$580", "-$600", "-$680", "-$700", "-$780"); break;
				case "Jaws": Bits("Turn interval", 0, 255, "Subtype * 64 - 1 frames; zero wraps to $FFFF."); break;
				case "Piranha": Bits("Patrol interval", 0, 15, "Low nibble * 64 - 1 frames."); Bits("Jump interval", 4, 15, "High nibble * 64 frames."); break;
				case "Aquis": Bits("Patrol interval", 0, 15, "Low nibble * 16 - 1 frames."); Bits("Firing interval", 4, 15, "High nibble * 256 frames."); break;
				case "Skyhorse": Bits("Patrol interval", 0, 15, "Low nibble * 32 - 1 frames; vertical range is 96 pixels."); break;
				case "EdgeWall": Bits("Appearance", 0, 15, "Low nibble selects the mapping frame.", "Wall with top", "Wall", "Terrain cap"); Bits("Non-solid", 4, 1, "Bit 4 disables collision.", "Solid", "Non-solid"); break;
				case "BreakableWall":
				case "Collapse": Bits("Appearance", 0, 255, "The runtime copies the subtype directly into the mapping frame."); break;
				case "Capsule": Bits("Part", 0, 255, "Body and button are separate placements.", "Body", "Button"); break;
				case "Checkpoint":
					Bits("Head / function", 8, 3, "One object family. Time poles require the act to load the 22 sign-head tiles; they never save checkpoint data.", "Checkpoint", "PAST", "FUTURE", "Checkpoint (reserved)");
					Bits("Checkpoint number", 0, 127, "Checkpoint only: monotonically increasing activation number.");
					Bits("Lock backtracking", 7, 1, "Checkpoint only: limit the camera behind the respawn position.", "No", "Yes");
					Bits("First flash color", 10, 1, "Checkpoints start blue. The orb flashes during the bonus portal, then stays red.", "Red", "Yellow");
					Bits("Required path", 11, 1, "Applies only when the layer filter is enabled; each actor uses its own path.", "Primary", "Secondary");
					Bits("Layer filter", 12, 1, "Use for MMZ2 poles behind the layer-changing terrain.", "Either path", "Required path only");
					break;
				case "Bonus": Bits("Points", 0, 255, "End-of-level hidden bonus.", "No points", "10000 points", "1000 points", "100 points"); break;
				case "Lift":
					Bits("Travel duration", 0, 0x1FFF, "Duration * 8 frames: moves 16 * duration pixels horizontally and 8 * duration pixels down. Zero wraps to 65536 frames. X flip reverses horizontal travel.");
					Bits("End behavior", 15, 1, "Whether the lift detaches or stays on the cable after travelling.", "Detach and fall", "Stop on cable");
					break;
				case "HPZWaterfall": Bits("Height", 0, 255, "Waterfall top = origin Y - 120 + subtype * 16 pixels, clamped to water. Values $10 and above add a second stream."); break;
				case "EHZWaterfall": Bits("Configuration", 0, 255, "Waterfall configuration from object 49."); break;
				case "Harpoon":
					Bits("Orientation", 1, 1, "X/Y flip changes the extension direction.", "Horizontal", "Vertical");
					Bits("Initial motion", 0, 1, "Start extending or retracting.", "Extend", "Retract");
					Bits("Wait timer (frames)", 2, 63, "Delay at both ends of travel. The timer expires on underflow (one extra update); zero selects the original 60-frame timer.",
						Enumerable.Range(0, 64).Select(i => i == 0 ? "60 (original default)" : (i * 4).ToString()).ToArray());
					break;
				case "FlapDoor": Bits("Interval (seconds)", 0, 65535, "The entire subtype is multiplied by 60 frames between opening and closing."); break;
				case "Tilt": Bits("Duration", 4, 15, "Tilt duration = (value + 1) * 16 frames."); Bits("Phase", 0, 15, "Initial phase = (value + 1) * 16 frames."); break;
				case "Bubbles": Bits("Generator", 7, 1, "Set for a bubble generator; clear for an individual bubble.", "Individual bubble", "Generator"); Bits("Frequency / size", 0, 127, "Generator frequency, or animation ID for an individual bubble."); break;
				case "Junction": Bits("Switch number", 0, 15, "Button that reverses junction rotation."); break;
				case "RunningDisc":
					Bits("Width", 4, 15, "Full capture width = (value + 1) * 16 pixels. Terrain supplies the ride surface.");
					Bits("Height", 0, 15, "Full capture height = (value + 1) * 16 pixels. Unequal dimensions give an ellipse.");
					SignedNibble("Rotation speed", "Bits 12-15: signed spot speed in $80 angular units; the sign also selects ride direction.");
					Bits("Spot", 8, 1, "Hide the moving spot when terrain supplies all the art. The editor keeps a selection marker.", "Draw spot", "Hide spot");
					break;
				case "Conveyor":
					Bits("Width", 0, 15, "Full width = (value + 1) * 16 pixels.", Enumerable.Range(1, 16).Select(i => i * 16 + " pixels").ToArray());
					Bits("Speed (pixels/frame)", 4, 7, "Speed magnitude; X flip selects leftward travel.");
					Bits("Height", 7, 1, "The area extends upward from its placement Y.", "48 pixels", "112 pixels");
					properties.Add(new PropertySpec("Direction", typeof(int), "Object settings", "Placement X flip reverses the belt.", null,
						Choices("Right", "Left"), obj => obj.XFlip ? 1 : 0, (obj, value) => obj.XFlip = (int)value != 0));
					break;
				case "SpinTrap":
					alternate = Load("../art/moduled kosinski/SMZ Sprite Atlas.kospm", CompressionType.KosinskiPlusM, "SMZ Trap.bin", 0);
					Bits("Type", 7, 1, "Selects two different objects and mapping sets.", "Trapdoor", "Spinning platform");
					Bits("Delay / phase", 0, 15, "Trapdoor: interval * 60 frames. Spin platform: initial phase * 6 frames.");
					Bits("Spin period", 4, 7, "Sync mask = (value + 1) * 64 - 1. Original patterns use 0, 1, 3 or 7."); break;
				case "VerticalDoor":
					if (doorPreviews != null)
					{
						Bits("Door lamps", 0, 3, "The right lamp starts with a right-side sensor. The other styles start from the left. X flip reverses the sensor.",
							"Plain", "Right lamp", "Left lamp", "Plain (reserved)");
						Bits("Mechanism", 8, 1, "A pipe cover opens from below or when its button is pressed.", "Sliding panels", "Pipe cover");
						Bits("Cover channel", 0, 15, "Only used by the pipe cover.");
						Bits("Metal door art", 7, 1, "Applies to the sliding panels.", "Scrap Madness", "Metallic Madness");
					}
					break;
				case "Saw":
					Bits("Movement", 8, 15, "Placement flips set the travel signs of the first three modes.",
						"Horizontal", "Vertical", "Diagonal", "Clocked horizontal cutter", "Clocked vertical cutter", "Speeding from left", "Speeding from right");
					Bits("Speed / timer", 0, 15, "Zero stops the blade. Continuous motion uses this value in quarter pixels per update. Timed motion travels at 1 px/update and waits this value times 10 updates at each endpoint. The four stock presets use their original timing when nonzero.");
					Bits("Endpoint timer", 4, 1, "Changes the speed field into the wait duration.", "Continuous", "Timed");
					Bits("Start at far end", 7, 1, "Reverse the initial direction of a horizontal, vertical or diagonal sweep. The placement is the initial blade position.", "Near", "Far");
					break;
				case "Stomper":
					Bits("Shape", 4, 7, "Size / frame configuration.", "Sliding block (128 x 24)", "Stomper (56 x 64)", "Stomper, 64 px travel", "Stomper, 96 px travel", "Large lift (256 x 128)");
					Bits("Switch controlled", 7, 1, "When set, low nibble = switch; otherwise low nibble = movement.", "No", "Yes");
					Bits("Movement / switch", 0, 15, "Button number when switch controlled; movement type 0 to 5 otherwise."); break;
				case "Bomb":
					Bits("Kind", 4, 15, "Bigbom requires the MMZ2 resident art bank; other acts must supply it explicitly.", "Bomb", "Bigbom");
					Bits("Speed", 0, 15, "Zero keeps the original speed (Bomb 0.0625, Bigbom 0.625; charge 2.5 px/update). Other values select value / 4 pixels per update.");
					Bits("Bigbom patrol", 8, 255, "Bigbom only; charge contact and detection use the contacting actor's primary path.", "Normal", "Short", "Scripted charge");
					break;
				case "PohBee":
					Bits("Patrol and chain", 0, 1, "Slow patrol has a shorter vertical range and a single chain.", "Two chains", "One chain"); break;
				case "MMZLaser":
					Bits("Effect", 0, 1, "Changes the size of either player on contact.", "Shrink", "Grow"); break;
				case "Dango":
					Bits("Shell", 0, 1, "Selects the patrol speed, preparation time and shell sprites.", "Fast", "Slow"); break;
				case "MMZMechaBu":
					Bits("Saw reach", 0, 1, "The independent saw alternates every 61 updates, or stays low. X flip mirrors the attachment.", "Alternating", "Fixed low"); break;
				case "MMZFloor":
					properties.Add(new PropertySpec("Columns", typeof(int), "Object settings", "One to eight 16-pixel columns. Invalid raw values safely preview one column.", null,
						Enumerable.Range(1, 8).ToDictionary(i => i + (i == 1 ? " column" : " columns") + " (" + i * 16 + " px)", i => i),
						obj => Subtype(obj) & 127, (obj, value) => SetSubtype(obj, (Subtype(obj) & ~127) | (Convert.ToInt32(value) & 127))));
					Bits("Static block", 7, 1, "Static blocks are full-solid; crumbling floors are solid only on top and either character can trigger them.", "Crumbling", "Static");
					Bits("Filter static collision by path", 12, 1, "A static block can be solid on one collision path.", "Both paths", "Selected path");
					Bits("Static collision path", 11, 1, "Used when static collision is filtered by path.", "Primary", "Secondary");
					break;
				case "MMZCrusher":
					routes = ReadByteTable("../objects/Scrap Madness/A5 Stomper.asm", "MMZ_Crusher_Height32", "MMZ_Crusher_Height48");
					groups = ReadByteTable("../objects/Scrap Madness/A5 Stomper.asm", "MMZ_Crusher_Height48", "MMZ_Crusher_Height48_End");
					Bits("Body", 0, 3, "Tall crushers pause at both extremes and launch standing riders while rising.", "Small", "Tall launcher", "Small (alternate)");
					Bits("Speed / pause", 2, 3, "Small: four increasing phase rates. Tall: slow/fast, with the high setting bit selecting 90 instead of 60 pause updates.", "Slow / short pause", "Medium / short pause", "Fast / long pause", "Fastest / long pause");
					Bits("Initial phase", 4, 3, "Quarter-cycle phase; both body types are positioned from the placement origin.", "Center, moving down", "Bottom", "Center, moving up", "Top");
					Bits("Travel amplitude", 6, 1, "Distance above and below the placement origin.", "32 pixels", "48 pixels");
					Bits("Launch strength", 7, 1, "Tall body only; either standing rider is launched independently.", "16 pixels per update", "10 pixels per update");
					break;
				case "DelayedVanish":
					Bits("First delay", 0, 255, "Delay in 30-update steps after this platform loads.");
					break;
				case "MMZSpikeCrusher":
					routes = ReadByteTable("../objects/Metallic Madness/Spike Crusher.asm", ".wave_groups", ".groups");
					groups = ReadByteTable("../objects/Metallic Madness/Spike Crusher.asm", ".groups", ".panel");
					Bits("Wave", 0, 255, "Wave zero controls the full five-wave sequence. Waves 1-4 are later panels; each adds 24 pixels of probe depth. Invalid values use wave zero.",
						"Full sequence", "Wave 2: narrow left panel", "Wave 3: narrow right panel", "Wave 4: narrow left panel", "Wave 5: wide end panels");
					break;
				case "SpinGroup":
				case "MMZSpin":
					const string spinSource = "../objects/Scrap Madness/A9 Spin Conveyor.asm";
					byte[] half = ReadByteTable(spinSource, "MMZ_SpinC_Path", "MMZ_SpinC_Path_End");
					spinCurve = new Point[half.Length];
					for (int i = 0; i < half.Length / 2; i++)
					{
						Point point = new Point(unchecked((sbyte)half[i * 2]), unchecked((sbyte)half[i * 2 + 1]));
						spinCurve[i] = point;
						spinCurve[i + half.Length / 2] = new Point(-point.X, -point.Y);
					}
					curveGuide = DrawRoute(spinCurve, true);
					if (behavior == "SpinGroup")
					{
						groups = ReadWordTable(spinSource, "SMZ_SpinC_Placements", "SMZ_SpinC_Corners");
						byte[] corners = ReadWordTable(spinSource, "SMZ_SpinC_Corners", "SMZ_SpinC_InitialMotion");
						rectangleGuide = DrawRoute(Enumerable.Range(0, corners.Length / 4).Select(i =>
							new Point(ByteConverter.ToInt16(corners, i * 4), ByteConverter.ToInt16(corners, i * 4 + 2))).ToArray(), true);
						Bits("Initial phase / form", 0, 7, "Rectangle start point 0-7. In MMZ mode use 0 for a single, 1 for a curve or 2 for a pair.");
						Bits("Group spawner", 7, 1, "Applies to the rectangular route only.", "Individual platform", "Eight-platform group");
						Bits("Route", 8, 1, "X and Y flips mirror the platforms and their entire route about the placement.", "Rectangle", "MMZ fixed or curved");
					}
					else
					{
						Bits("Movement", 0, 1, "The conveyor creates five phased platforms. X and Y flips mirror the whole route.", "Fixed flipper", "Five-platform conveyor");
						Bits("Fixed group", 1, 1, "The second platform sits 32 pixels to the right, or to the left with X flip.", "Single", "Pair");
					}
					break;
				case "Vanish": Bits("Duration", 0, 15, "Visible duration = (value + 1) * 128 frames; invisible transition = 128 frames."); Bits("Phase", 4, 15, "Sync offset = phase * (duration + 2) * 8 frames."); break;
				case "Flame": Bits("Off duration", 0, 15, "Low nibble * 32 frames."); Bits("On duration", 4, 15, "High nibble * 32 frames. Y flip selects the sideways flame mapping."); break;
				case "Electro": Bits("Period mask", 0, 255, "Sync mask = subtype * 16 - 1; use a power of two for a regular interval."); break;
				case "LabyrinthConveyor":
					groups = ReadWordTable("../objects/S1/1F LZ Conveyor.asm", "LCon_Placements");
					routes = ReadWordTable("../objects/S1/1F LZ Conveyor.asm", "LCon_Data");
					alternate = Load("../art/moduled kosinski/LZ conveyor.kospm", CompressionType.KosinskiPlusM, "LZ conveyor.asm", 0);
					properties.Add(new PropertySpec("Mode", typeof(int), "Object settings", "$80-$87 create complete relative groups; $7F is the decorative wheel.", null,
						Choices("Individual platform", "Complete group", "Wheel"), obj => LConMode(Subtype(obj)),
						(obj, value) => { int mode = (int)value; if (mode != LConMode(Subtype(obj))) SetSubtype(obj, (Subtype(obj) & 0xFF00) | (mode == 2 ? (byte)0x7F : mode == 1 ? (byte)(0x80 | ((Subtype(obj) >> 4) & 7)) : (byte)((Subtype(obj) & 7) << 4))); }));
					properties.Add(new PropertySpec("Route / group", typeof(int), "Object settings", "0-5: original LZ routes. 6-7: rounded Lava Reef routes. Offsets follow the placement origin; X flip reverses travel without mirroring the path.", null,
						obj => (Subtype(obj) & 0x80) != 0 ? Subtype(obj) & 0x3F : (Subtype(obj) >> 4) & 7,
						(obj, value) => { if (Subtype(obj) != 0x7F) SetSubtype(obj, (Subtype(obj) & 0xFF00) | ((Subtype(obj) & 0x80) != 0 ? (byte)((Subtype(obj) & 0xC0) | ((int)value & 0x3F)) : (byte)((Subtype(obj) & 15) | (((int)value & 7) << 4)))); }));
					properties.Add(new PropertySpec("Underside spikes", typeof(bool), "Object settings", "Complete groups: bit 6 adds downward spikes while keeping the upper surface safe. Individual recipe members can set bit 0 in the subtype word's upper byte.", false,
						obj => (Subtype(obj) & 0xC0) == 0xC0,
						(obj, value) => { if ((Subtype(obj) & 0x80) != 0) SetSubtype(obj, (ushort)((Subtype(obj) & ~0x40) | ((bool)value ? 0x40 : 0))); }));
					properties.Add(new PropertySpec("Initial corner", typeof(int), "Object settings", "Individual platforms only; invalid corners fall back to corner 0. Switch E reverses travel permanently, as in Sonic 1.", null,
						obj => LConMode(Subtype(obj)) == 0 ? Subtype(obj) & 15 : 0,
						(obj, value) => { if (LConMode(Subtype(obj)) == 0) SetSubtype(obj, (ushort)((Subtype(obj) & ~15) | ((int)value & 15))); }));
					break;
				case "MMZPipe":
					routes = File.ReadAllBytes("../level/objects/MMZ2 Tunnel Paths.bin").Skip(2).ToArray();
					Bits("Route", 0, 63, "Zero is a four-way junction. Other values index the MMZ2 routes.");
					Bits("Entry", 8, 1, "Select the direct MMZ transport mode.", "Scrap Madness", "Metallic Madness");
					break;
				case "Teleporter":
					routes = ReadWordTable("../objects/Scrap Madness/AB Teleporter.asm", "SMZ_PipeData");
					Bits("Route", 0, 7, "SMZ_PipeData uses absolute destinations; route 7 requires 50 rings.", "Route 0", "Route 1", "Route 2", "Route 3", "Route 4", "Route 5", "Route 6", "Route 7 (50 rings)"); break;
				case "InvisibleHazard":
					Bits("Damage type", 8, 255, "High byte TT: matching elemental shield grants immunity. Other shields absorb one hit. Reserved types use legacy damage.", "Legacy (any shield pops)", "Water (bubble immunity)", "Fire (fire immunity)", "Thunder (lightning immunity)");
					goto case "InvisibleSolid";
				case "InvisibleSolid": Bits("Width", 4, 15, "Full width = (value + 1) * 16 pixels."); Bits("Height", 0, 15, "Full height = (value + 1) * 16 pixels."); break;
				case "Button":
					Bits("Switch number", 0, 15, "Sets the corresponding f_switch entry.");
					Bits("Behavior", 8, 1, "Toggle changes the channel on each new press, not on release.", "Momentary", "Toggle");
					break;
			}
		}

		// Definitions are compiled separately from the custom layout class. Read
		// its binary contract rather than depending on that assembly's type.
		private static int Subtype(ObjectEntry obj) { return ByteConverter.ToUInt16(obj.GetBytes(), 6); }
		private void LoadPlatformBodies()
		{
			bool smz = Setting("platformmaterial", "") == "SMZ" || Setting("atlas", "false") == "true";
			bool slz = Setting("platformmaterial", "") == "SLZ";
			string art = smz ? "../art/moduled kosinski/Swinging Spikeball.kospm" : slz ? "../art/nemesis/SLZ Swinging Platform.nem" : "../art/nemesis/GHZ Swinging Platform.nem";
			string map = smz ? "SMZ Swing.bin" : slz ? "SLZ Swinging Platform.bin" : "Swinging platform.bin";
			string rail = smz ? "SMZ Swing rail.bin" : slz ? "SLZ Swinging Platform rail.bin" : "Swinging platform rail.bin";
			int palette = slz ? 2 : 0;
			CompressionType compression = smz ? CompressionType.KosinskiPlusM : CompressionType.Nemesis;
			platformBodies = new[] { Load(art, compression, map, palette)[0], Load(art, compression, rail, palette)[0], smz ? Load(art, compression, map, palette)[0] : Load("../art/nemesis/GHZ Giant Ball.nem", CompressionType.Nemesis, "Giant Ball.bin", 2)[1] };
		}

		private static int SwingArt(byte id) { return id == 0xDB ? 0 : id == 0xDC ? 1 : id == 0xDD ? 3 : id == 0xDE ? 4 : 2; }
		private static int MountSettings(ObjectEntry obj)
		{
			byte[] data = obj.GetBytes();
			return (data[5] & 31) | ((data[2] & 16) << 1);
		}
		private static void SetMount(ObjectEntry obj, int value)
		{
			byte[] data = obj.GetBytes();
			data[5] = (byte)((data[5] & 224) | (value & 31));
			data[2] = (byte)((data[2] & 239) | ((value & 32) >> 1));
			obj.FromBytes(data);
		}
		private static int MountGroup(int value)
		{
			return value == 0 ? 0 : value <= 16 ? 1 : value <= 20 ? 2 : value == 21 ? 3 : value <= 31 ? 4 : 5;
		}
		private void PlatformMountProperties()
		{
			properties.Add(new PropertySpec("Carries", typeof(int), "Mounted object", "Payload follows the platform, including after detachment. Encoded in placement flags independently of both subtype words. Button art needs its act PLC outside SMZ.", null,
				Choices("Nothing", "Button", "Two vertical springs", "Three S1 spikes", "Monitor", "Reserved"),
				obj => MountGroup(MountSettings(obj)), (obj, value) => {
					int group = Convert.ToInt32(value);
					if (group != MountGroup(MountSettings(obj)) && group < 5) SetMount(obj, new[] { 0, 1, 17, 21, 22 }[group]);
				}));
			properties.Add(new PropertySpec("Button channel", typeof(int), "Mounted object", "Button only: switch channel 0-15.", null, Choices(Enumerable.Range(0, 16).Select(i => i.ToString("X")).ToArray()),
				obj => MountGroup(MountSettings(obj)) == 1 ? MountSettings(obj) - 1 : 0,
				(obj, value) => { if (MountGroup(MountSettings(obj)) == 1) SetMount(obj, 1 + (Convert.ToInt32(value) & 15)); }));
			properties.Add(new PropertySpec("Left spring", typeof(int), "Mounted object", "Spring pair only: the two colors are independent.", null, Choices("Red", "Yellow"),
				obj => MountGroup(MountSettings(obj)) == 2 ? (MountSettings(obj) - 17) >> 1 : 0,
				(obj, value) => { int old = MountSettings(obj); if (MountGroup(old) == 2) SetMount(obj, 17 + ((old - 17) & 1) + ((Convert.ToInt32(value) & 1) << 1)); }));
			properties.Add(new PropertySpec("Right spring", typeof(int), "Mounted object", "Spring pair only: right-hand color.", null, Choices("Red", "Yellow"),
				obj => MountGroup(MountSettings(obj)) == 2 ? (MountSettings(obj) - 17) & 1 : 0,
				(obj, value) => { int old = MountSettings(obj); if (MountGroup(old) == 2) SetMount(obj, 17 + ((old - 17) & 2) + (Convert.ToInt32(value) & 1)); }));
			properties.Add(new PropertySpec("Monitor contents", typeof(int), "Mounted object", "Monitor only: retains the normal monitor behavior, including currently unfinished reward types.", null,
				Choices("Eggman", "Rings", "Regular shield", "Bubble shield", "Fire shield", "Lightning shield", "Speed shoes", "Invincibility", "Double life (Sonic)", "Extra life (Tails)"),
				obj => MountGroup(MountSettings(obj)) == 4 ? MountSettings(obj) - 22 : 0,
				(obj, value) => { if (MountGroup(MountSettings(obj)) == 4) SetMount(obj, 22 + Math.Max(0, Math.Min(9, Convert.ToInt32(value)))); }));
		}
		private static Sprite PayloadSprite(byte id, int subtype)
		{
			ObjectEntry entry = LevelData.ObjectFormat.CreateObject();
			byte[] data = entry.GetBytes();
			data[4] = id;
			ByteConverter.GetBytes((ushort)subtype).CopyTo(data, 6);
			entry.FromBytes(data);
			return LevelData.ObjTypes[id].GetSprite(entry);
		}
		private Sprite MountedPreview(Sprite body, int settings, int shape, int interaction, int x = 0, int y = 0)
		{
			if (settings == 0 || settings >= 32) return body;
			int height = shape == 4 ? 24 : shape == 2 || shape == 3 ? (Setting("platformmaterial", "") == "SLZ" ? 16 : 8) : new[] { 1, 2, 4, 5, 7, 9, 11 }.Contains(interaction) ? 48 : 8;
			List<Sprite> pieces = new List<Sprite> { body };
			if (settings <= 16) pieces.Add(new Sprite(Load("../art/nemesis/Platform button.nem", CompressionType.Nemesis, "Platform button.bin", 0)[0], x, y - height - 5));
			else if (settings <= 20)
			{
				pieces.Add(new Sprite(PayloadSprite(0x14, ((settings - 17) >> 1) * 2), x - 16, y - height - 8));
				pieces.Add(new Sprite(PayloadSprite(0x14, ((settings - 17) & 1) * 2), x + 16, y - height - 8));
			}
			else if (settings == 21) pieces.Add(new Sprite(PayloadSprite(0x15, 0x80), x, y - height - 16));
			else pieces.Add(new Sprite(PayloadSprite(0x12, settings - 22), x, y - height - 15));
			return new Sprite(pieces);
		}

		private void PlatformInteraction()
		{
			Bits("Interaction", 8, 15, "Shared by regular and swinging platforms. Conveyors move riders 2 px/update; X flip reverses direction. Hanging profiles permit standing above and hanging below. Harmful full-solid bodies remain physical during invulnerability. Reserved C-F use safe top solidity.",
				"Safe: top solid", "Safe: full solid", "Safe top: harmful bottom",
				"Conveyor: top solid", "Conveyor: full solid", "Conveyor: harmful bottom",
				"Hanging: top solid", "Hanging: full solid", "Conveyor + hanging: top solid", "Conveyor + hanging: full solid", "Harmful", "Harmful: full solid");
		}

		private static void SetSubtype(ObjectEntry obj, int subtype)
		{
			byte[] data = obj.GetBytes();
			ByteConverter.GetBytes((ushort)subtype).CopyTo(data, 6);
			obj.FromBytes(data);
		}

		private string Setting(string key, string fallback)
		{
			string value;
			return data.CustomProperties != null && data.CustomProperties.TryGetValue(key, out value) ? value : fallback;
		}
		private static Dictionary<string, int> Choices(params string[] names)
		{
			Dictionary<string, int> result = new Dictionary<string, int>();
			for (int i = 0; i < names.Length; i++) result.Add(names[i], i);
			return result;
		}
		private void Bits(string name, int shift, int mask, string description, params string[] names)
		{
			Func<ObjectEntry, object> get = obj => (Subtype(obj) >> shift) & mask;
			Action<ObjectEntry, object> set = (obj, value) => SetSubtype(obj, (ushort)((Subtype(obj) & ~(mask << shift)) | (((int)value & mask) << shift)));
			// The enum overload always installs StringEnumConverter, even for a
			// null dictionary. Numeric fields need the ordinary int converter.
			properties.Add(names.Length == 0
				? new PropertySpec(name, typeof(int), "Object settings", description, null, get, set)
				: new PropertySpec(name, typeof(int), "Object settings", description, null, Choices(names), get, set));
		}
		private void SignedNibble(string name, string description)
		{
			properties.Add(new PropertySpec(name, typeof(int), "Object settings", description, null,
				obj => ((Subtype(obj) >> 12) & 7) - ((Subtype(obj) >> 12) & 8),
				(obj, value) => SetSubtype(obj, (ushort)((Subtype(obj) & ~0xF000) | (((int)value & 15) << 12)))));
		}
		private static int HogMode(int subtype)
		{
			// Match the handler's word CMP/BPL, including its signed upper range.
			return subtype < 0x10 ? 0 : subtype == 0x10 ? 1 : ((subtype - 0x1F) & 0x8000) == 0 ? 3 : 2;
		}
		private static int LConMode(int subtype) { return subtype == 0x7F ? 2 : (subtype & 0x80) != 0 ? 1 : 0; }
		private static double BombSeconds(int subtype)
		{
			int mode = HogMode(subtype);
			int delay = mode == 0 ? subtype : mode == 2 ? (subtype - 0x10) : (subtype - 0x20) & 65535;
			return mode == 1 ? 255 / 60.0 : ((delay * 60) & 65535) / 60.0;
		}
		private static ushort HogSubtype(int mode, int seconds)
		{
			if (mode == 0) return (byte)Math.Max(0, Math.Min(15, seconds));
			if (mode == 1) return 0x10;
			if (mode == 2) return (ushort)(0x10 + Math.Max(1, Math.Min(14, seconds)));
			return (ushort)(0x20 + Math.Max(0, Math.Min(1092, seconds)));
		}
		private Sprite[] RenderBossCockpits(byte[] pod, byte[] mappings, int palette, int frameCount)
		{
			byte[] eggman = ObjectHelper.OpenArtFile(Setting("headart", "../art/moduled kosinski/Eggman face.kospm"), CompressionType.KosinskiPlusM);
			byte[] robo = ObjectHelper.OpenArtFile(Setting("roboheadart", "../art/moduled kosinski/Egg Robo head.kospm"), CompressionType.KosinskiPlusM);
			byte[] cues = LevelData.ASMToBin(Setting("headdplc", "../mappings/spriteDPLC/Boss heads.asm"), Setting("headdplclabel", "DPLC_BossHeads"), EngineVersion.S3K);
			int headOffset = int.Parse(Setting("headtileoffset", "0")) * 32;
			if (headOffset < pod.Length) throw new InvalidDataException("Shared head overlaps the cockpit art.");
			Sprite[] result = new Sprite[frameCount];
			for (int frame = 0; frame < frameCount; frame++)
			{
				byte[] pixels = new byte[headOffset + 8 * 32];
				Array.Copy(pod, pixels, pod.Length);
				byte[] source = frame < 7 ? eggman : robo;
				int cue = ByteConverter.ToUInt16(cues, frame * 2);
				int count = ByteConverter.ToUInt16(cues, cue);
				int destination = headOffset;
				for (int run = 0; run < count; run++)
				{
					int word = ByteConverter.ToUInt16(cues, cue + 2 + run * 2);
					int size = ((word >> 12) + 1) * 32;
					Array.Copy(source, (word & 0xFFF) * 32, pixels, destination, size);
					destination += size;
				}
				MappingsFrame map = new MappingsFrame(mappings, ByteConverter.ToUInt16(mappings, frame * 2), EngineVersion.S3K, "frame" + frame);
				result[frame] = LevelData.MapFrameToBmp(pixels, map, palette);
			}
			return result;
		}

		private static Sprite[] Render(byte[] art, byte[] mappings, int palette, byte[] dplc, EngineVersion dplcVersion = EngineVersion.S2, int frameCount = 0)
		{
			MappingsFrame[] maps = frameCount == 0 ? MappingsFrame.Load(mappings, EngineVersion.S3K).ToArray()
				: Enumerable.Range(0, frameCount).Select(i => new MappingsFrame(mappings, ByteConverter.ToUInt16(mappings, i * 2), EngineVersion.S3K, "frame" + i)).ToArray();
			DPLCFrame[] cues = dplc == null ? null : DPLCFrame.Load(dplc, dplcVersion).ToArray();
			Sprite[] result = new Sprite[maps.Length];
			for (int i = 0; i < result.Length; i++) result[i] = cues == null ? LevelData.MapFrameToBmp(art, maps[i], palette) : LevelData.MapFrameToBmp(art, maps[i], cues[i], palette);
			return result;
		}
		private static Sprite[] Load(string art, CompressionType compression, string map, int palette)
		{
			string filename = "../mappings/sprite/" + map;
			return Render(ObjectHelper.OpenArtFile(art, compression), Path.GetExtension(map) == ".asm" ? LevelData.ASMToBin(filename, EngineVersion.S3K) : File.ReadAllBytes(filename), palette, null);
		}
		private static Sprite At(Sprite[] sprites, int frame) { return sprites[Math.Max(0, Math.Min(sprites.Length - 1, frame))]; }

		// SonLVL's mapping parser treats numeric subtraction as a label offset and
		// cannot evaluate multiplication. These runtime tables use both (8-1, 7*4).
		// Read their word directives directly so editor previews follow ASM edits.
		private static byte[] ReadWordTable(string filename, string startLabel, string endLabel = null)
		{
			Dictionary<string, int> labels = new Dictionary<string, int>();
			List<string> words = new List<string>();
			bool started = false;
			foreach (string source in File.ReadAllLines(filename))
			{
				string line = source.Split(';')[0].Trim();
				if (started && endLabel != null && line.StartsWith(endLabel + ":")) break;
				if (!started) { if (!line.StartsWith(startLabel + ":")) continue; started = true; }
				int colon = line.IndexOf(':');
				if (colon >= 0) { labels.Add(line.Substring(0, colon), words.Count * 2); line = line.Substring(colon + 1).Trim(); }
				if (line.Length == 0 || line == "even") continue;
				if (!line.StartsWith("dc.w")) throw new InvalidDataException("Unexpected word-table directive in " + filename + ": " + line);
				words.AddRange(line.Substring(4).Split(',').Select(value => value.Trim()));
			}
			if (!started) throw new InvalidDataException("Missing table " + startLabel + " in " + filename);
			return words.SelectMany(word => ByteConverter.GetBytes(unchecked((ushort)WordValue(word, labels)))).ToArray();
		}
		private static byte[] ReadByteTable(string filename, string startLabel, string endLabel)
		{
			List<byte> bytes = new List<byte>();
			Dictionary<string, int> labels = new Dictionary<string, int>();
			bool started = false;
			foreach (string source in File.ReadAllLines(filename))
			{
				string line = source.Split(';')[0].Trim();
				if (line.StartsWith(endLabel + ":")) break;
				if (!started) { if (!line.StartsWith(startLabel + ":")) continue; started = true; line = line.Substring(startLabel.Length + 1).Trim(); }
				if (line.Length == 0 || line == "even") continue;
				if (!line.StartsWith("dc.b")) throw new InvalidDataException("Unexpected byte-table directive in " + filename + ": " + line);
				bytes.AddRange(line.Substring(4).Split(',').Select(value => unchecked((byte)WordValue(value.Trim(), labels))));
			}
			if (!started) throw new InvalidDataException("Missing table " + startLabel + " in " + filename);
			return bytes.ToArray();
		}
		private static int WordValue(string value, Dictionary<string, int> labels)
		{
			int split = value.IndexOf('-', 1);
			if (split > 0) return WordValue(value.Substring(0, split), labels) - WordValue(value.Substring(split + 1), labels);
			if ((split = value.IndexOf('+')) > 0) return WordValue(value.Substring(0, split), labels) + WordValue(value.Substring(split + 1), labels);
			if ((split = value.IndexOf('*')) > 0) return WordValue(value.Substring(0, split), labels) * WordValue(value.Substring(split + 1), labels);
			if (value.StartsWith("-")) return -WordValue(value.Substring(1), labels);
			int result;
			return labels.TryGetValue(value, out result) ? result : value.StartsWith("$") ? Convert.ToInt32(value.Substring(1), 16) : int.Parse(value);
		}
		private static Sprite Outline(int width, int height)
		{
			BitmapBits bitmap = new BitmapBits(width, height);
			bitmap.DrawRectangle(LevelData.ColorYellow, 0, 0, width - 1, height - 1);
			bitmap.DrawLine(LevelData.ColorWhite, width / 2 - 3, height / 2, width / 2 + 3, height / 2);
			bitmap.DrawLine(LevelData.ColorWhite, width / 2, height / 2 - 3, width / 2, height / 2 + 3);
			return new Sprite(bitmap, -width / 2, -height / 2);
		}
		private void LoadPathSwapperMarkers()
		{
			// SonLVL's S3&K marker art numbers each side's collision path.
			// Repeat the 64-pixel unit to show the full runtime trigger length.
			byte[] art = ObjectHelper.OpenArtFile("Common/pathswapper-art.nem", CompressionType.Nemesis);
			frames = new Sprite[32];
			for (int subtype = 0; subtype < frames.Length; subtype++)
			{
				byte[] tile = art.Skip((subtype & 0x1C) << 5).Take(128).ToArray();
				BitmapBits unit = ObjectHelper.MapASMToBmp(tile, "../mappings/sprite/obj03.asm", subtype & 4, 0).GetBitmap();
				bool horizontal = (subtype & 4) != 0;
				int repeat = 1 << (subtype & 3);
				BitmapBits marker = new BitmapBits(unit.Width * (horizontal ? repeat : 1), unit.Height * (horizontal ? 1 : repeat));
				for (int i = 0; i < repeat; i++) marker.DrawBitmap(unit, horizontal ? i * unit.Width : 0, horizontal ? 0 : i * unit.Height);
				frames[subtype] = new Sprite(marker, true, -marker.Width / 2, -marker.Height / 2);
			}
		}

		private void LoadAutoSpinMarkers()
		{
			frames = new Sprite[8];
			for (int subtype = 0; subtype < frames.Length; subtype++)
			{
				int span = 64 << (subtype & 3);
				bool horizontal = (subtype & 4) != 0;
				BitmapBits line = horizontal ? new BitmapBits(span, 17) : new BitmapBits(17, span);
				int mid = span / 2;
				if (horizontal)
				{
					line.DrawLine(LevelData.ColorWhite, 0, 8, span - 1, 8);
					line.DrawLine(LevelData.ColorWhite, mid, 0, mid, 16);
					line.DrawLine(LevelData.ColorWhite, mid, 16, mid - 4, 12);
					line.DrawLine(LevelData.ColorWhite, mid, 16, mid + 4, 12);
				}
				else
				{
					line.DrawLine(LevelData.ColorWhite, 8, 0, 8, span - 1);
					line.DrawLine(LevelData.ColorWhite, 0, mid, 16, mid);
					line.DrawLine(LevelData.ColorWhite, 16, mid, 12, mid - 4);
					line.DrawLine(LevelData.ColorWhite, 16, mid, 12, mid + 4);
				}
				frames[subtype] = new Sprite(line, -line.Width / 2, -line.Height / 2);
			}
		}

		private Sprite Preview(int subtype, int x, int y, bool yflip, bool xflip = false, int mount = 0, int bodyArt = 2)
		{
			List<Sprite> pieces;
			switch (behavior)
			{
				case "Spring":
					int springOrientation = (subtype >> 4) & 7;
					int springFrame = springOrientation == 1 ? 3 : springOrientation == 3 ? 6 : 0;
					return At((subtype & 2) != 0 ? alternate : frames, springFrame);
				case "PathSwapper":
					if (alternate != null && (subtype & 0x8000) != 0)
						return alternate[5];
					return frames[subtype & 0x1F];
				case "AutoSpin":
					Sprite entrance = new Sprite(frames[subtype & 7]);
					entrance.Flip(xflip && (subtype & 4) == 0, xflip && (subtype & 4) != 0);
					return entrance;
				case "Checkpoint": return At(frames, (subtype & 0x300) == 0x100 ? 6 : (subtype & 0x300) == 0x200 ? 8 : (subtype & 0x400) != 0 ? 2 : 0);
				case "FireballSpawner":
					Sprite maker = new Sprite(At(frames, (subtype & 12) == 12 ? 0 : 1));
					maker.Flip(xflip, yflip);
					return maker;
				case "Fireball":
					bool fireHorizontal = (subtype & 12) == 12;
					Sprite fire = new Sprite(At(frames, fireHorizontal ? 3 : 0));
					fire.Flip(xflip, fireHorizontal ? yflip : !yflip);
					return fire;
				case "Harpoon": return At(frames, (subtype & 2) != 0 ? 3 : 0);
				case "Staircase":
					pieces = new List<Sprite>();
					bool stairUp = (subtype & 4) != 0;
					for (int i = 0; i < 4; i++)
					{
						int stairSlot = xflip ? 3-i : i;
						int stairY = (subtype & 1) != 0 ? (4-stairSlot)*32*(stairUp ? -1 : 1) : 0;
						Sprite stairPiece = new Sprite(frames[0]);
						stairPiece.Flip(xflip ^ stairUp ^ yflip, yflip);
						pieces.Add(new Sprite(stairPiece, i*32, stairY));
					}
					return new Sprite(pieces);
				case "Bridge":
					pieces = new List<Sprite>();
					int count = Math.Max(1, (int)subtype);
					for (int i = 0; i < count; i++) pieces.Add(new Sprite(frames[0], i * 16 - count * 8, 0));
					return new Sprite(pieces);
				case "Swing":
					pieces = new List<Sprite> { new Sprite(At(frames, 2)) };
					int links = Math.Min(8, subtype & 15);
					int movement = (subtype >> 4) & 7, interaction = (subtype >> 8) & 15;
					int swingAngle = movement == 3 ? 0 : movement == 6 || movement == 7 ? 128 : 64;
					if (xflip) swingAngle = 128 - swingAngle;
					if (yflip) swingAngle = -swingAngle;
					swingAngle = (swingAngle + ((subtype >> 14) * 64)) & 255;
					int swingSin = ByteConverter.ToInt16(swingSine, swingAngle * 2);
					int swingCos = ByteConverter.ToInt16(swingSine, swingAngle * 2 + 128);
					for (int i = 1; i <= links; i++) pieces.Add(new Sprite(At(frames, 1), (swingCos * i * 16) >> 8, (swingSin * i * 16) >> 8));
					int recipe = interaction < swingPresets.Length / 2 ? interaction : 0;
					int bodyWord = ByteConverter.ToUInt16(swingPresets, recipe * 2), bodyShape = bodyArt;
					Sprite swingBody = new Sprite(PayloadSprite(0x18, bodyWord | (bodyShape << 4)));
					swingBody.Flip(xflip && bodyShape == 3, false);
					pieces.Add(new Sprite(swingBody, (swingCos * (links * 16 + 8)) >> 8, (swingSin * (links * 16 + 8)) >> 8));

					return MountedPreview(new Sprite(pieces), mount, bodyShape, (bodyWord >> 8) & 15, (swingCos * (links * 16 + 8)) >> 8, (swingSin * (links * 16 + 8)) >> 8);
				case "Platform":
					int platformShape = (subtype >> 4) & 7;
					Sprite platform = new Sprite(platformShape >= 2 && platformShape <= 4 ? platformBodies[platformShape - 2] : At(frames, platformShape == 1 ? 1 : 0));
					platform.Flip(platformShape == 3 && xflip, false);
					return MountedPreview(platform, mount, platformShape < 5 ? platformShape : 0, (subtype >> 8) & 15);
				case "CPZLift": return At(frames, (subtype >> 4) & 1);
				case "CPZTube":
					int tubeWidth = (subtype & 3) == 1 ? 256 : (subtype & 3) == 2 ? 288 : 160;
					return new Sprite(Outline(tubeWidth, 128), tubeWidth / 2, 64);
				case "Grabber":
					return new Sprite(new[] { new Sprite(frames[2]), new Sprite(frames[0]), new Sprite(frames[3], 0, 16) });
				case "CPZPlatform":
				case "MovingBlock": return At(frames, subtype >> 4);
				case "HPZWaterfall":
					int top = -120 + subtype * 16;
					// The picker uses the unclamped height; placed waterfalls respect water.
					if (y != 0) top = Math.Min(top, LevelData.Level.WaterHeight - y);
					int length = Math.Max(0, (top + 128) >> 4);
					pieces = new List<Sprite> { new Sprite(At(frames, 18), 0, top), new Sprite(At(frames, Math.Min(15, length))) };
					if (subtype >= 16) pieces.Add(new Sprite(At(frames, 19 + Math.Max(0, length - 15)), 0, 152));
					return new Sprite(pieces);
				case "Scenery": return At(scenery, subtype & 15);
				case "BallHog": return subtype < 0x10 ? frames[0] : alternate[0];
				case "Bubbles": return At(frames, (subtype & 0x80) != 0 ? 19 : subtype == 0 ? 2 : subtype == 1 ? 4 : 6);
				case "Newtron": return subtype == 0 ? At(frames, 3) : At(alternate, 1);
				case "Capsule": return At(frames, subtype == 0 ? 1 : 3);
				case "Collapse":
					return At(frames, subtype);
				case "BreakableWall": return At(frames, subtype + int.Parse(Setting("framebase", "0")));
				case "Bonus": return At(frames, subtype);
				case "EdgeWall":
					pieces = new List<Sprite>();
					bool cap = (subtype & 15) == 2;
					byte[] art = cap ? ObjectHelper.LevelArt : ObjectHelper.OpenArtFile("../art/nemesis/GHZ Edge Wall.nem", CompressionType.Nemesis);
					for (int i = 0; i < 4; i++) pieces.Add(LevelData.MapTileToBmp(art, new MappingsTile(-8, (short)(i * 16 - 32), 2, 2, (ushort)(cap ? 0xD1 : i == 0 && (subtype & 15) == 0 ? 0 : 4), cap, false, 0, false), 2));
					return new Sprite(pieces);
				case "Caterkiller":
					bool kemusi = subtype != 0, damaged = subtype >= 2;
					pieces = new List<Sprite> { new Sprite(kemusi ? alternate[1] : frames[0]) };
					for (int i = 1; i < 4; i++) pieces.Add(new Sprite(kemusi ? alternate[damaged ? 3 : 2] : At(frames, 8), i * 12, kemusi ? (damaged ? 5 : 1) : 0));
					return new Sprite(pieces);
				case "Junction": return new Sprite(frames[0], At(frames, 16));
				case "Eggman": return new Sprite(alternate[0], frames[(subtype & 1) == 0 ? 0 : 7]);
				case "Bomb": return (subtype & 0xF0) == 0x10 ? alternate[0] : frames[0];
				case "Dango": return (subtype & 1) == 0 ? frames[0] : alternate[0];
				case "MMZLaser": return (subtype & 1) == 0 ? frames[1] : alternate[2];
				case "PohBee": return subtype == 0 ? frames[4] : alternate[4];
				case "MMZMechaBu": return new Sprite(frames[0], new Sprite(At(alternate, (subtype & 1) == 0 ? 2 : 0), (subtype & 1) == 0 ? -19 : -25, (subtype & 1) == 0 ? -15 : 0));
				case "MMZCrusher":
					byte[] heights = (subtype & 64) == 0 ? routes : groups;
					return new Sprite(At(frames, (subtype & 3) == 1 ? 1 : 0), 0, unchecked((sbyte)heights[((subtype >> 4) & 3) * 64]));
				case "MMZFloor": return At(frames, FloorColumns(subtype) - 1);
				case "MMZSpikeCrusher":
					int wave = (subtype & 255) <= 4 ? subtype & 255 : 0;
					pieces = new List<Sprite>();
					for (int i = 0; i < 3; i++)
					{
						int panel = routes[wave] + i * 4;
						Sprite crusherPanel = new Sprite(At(frames, groups[panel]));
						crusherPanel.Flip(xflip, yflip);
						pieces.Add(new Sprite(crusherPanel, unchecked((sbyte)groups[panel + 1]), 0));
					}
					return new Sprite(pieces);
				case "MMZSpin":
					pieces = new List<Sprite>();
					bool moving = (subtype & 1) != 0;
					int mmzCount = moving ? 5 : (subtype & 2) == 0 ? 1 : 2;
					for (int i = 0; i < mmzCount; i++)
					{
						Point position = moving ? spinCurve[i * 89] : new Point(i * 32, 0);
						pieces.Add(new Sprite(frames[0], position.X, position.Y));
					}
					return new Sprite(pieces);
				case "VerticalDoor":
					int lamp = subtype & 3;
					return doorPreviews == null ? At(frames, data.Frame) : doorPreviews[(subtype & 0x100) != 0 ? 3 : lamp == 3 ? 0 : lamp];
				case "Saw":
					if (SawHasRail(subtype))
					{
						bool far = (subtype & 128) != 0;
						int railOffset = far ? -80 : 0;
						return new Sprite(new Sprite(At(frames, far ? 16 : 0), 1, 1), new Sprite(alternate[0], railOffset, railOffset));
					}
					if (alternate != null) return frames[frames.Length - 2];
					int sawMode = SawMovement(subtype);
					return At(frames, sawMode >= 0 && sawMode != 3 && sawMode != 4 ? 2 : 0);
				case "SpinTrap": return (subtype & 0x80) != 0 ? frames[0] : alternate[0];
				case "Stomper": return At(frames, (subtype >> 4) & 7);
				case "Flame": return At(frames, yflip ? 0xB : 0);
				case "Conveyor":
					int height = (subtype & 0x80) == 0 ? 48 : 112;
					Sprite belt = Outline(((subtype & 15) + 1) * 16, height); belt.Offset(0, -height / 2); return belt;
				case "InvisibleHazard":
				case "InvisibleSolid": return Outline((((subtype >> 4) & 15) + 1) * 16, ((subtype & 15) + 1) * 16);
				case "RunningDisc": return (subtype & 0x100) != 0 ? Outline(16, 16) : At(frames, data.Frame);
				case "PullChain":
					int chainLength = ((subtype >> 8) & 15) * 16 + ((subtype & 128) != 0 ? (subtype & 127) * 8 : 0);
					int chainLinks = (chainLength + 15) / 16;
					pieces = new List<Sprite>();
					for (int i = 0; i < chainLinks; i++) pieces.Add(new Sprite(frames[15], 0, chainLength - chainLinks * 16 + i * 16 + 8));
					pieces.Add(new Sprite(frames[0], 0, chainLength + 20));
					return new Sprite(pieces);
				case "Hanging":
					int span = (subtype & 63) * 32;
					if (span == 0) span = (subtype & 128) == 0 ? 56 : 32;
					if ((subtype & 0x480) == 0x80)
					{
						pieces = new List<Sprite>();
						for (int i = 0; i < span / 32; i++) pieces.Add(new Sprite(frames[0], 16 - span / 2 + i * 32, -20));
						return new Sprite(pieces);
					}
					Sprite grip = Outline(span, 24);
					grip.Offset(0, (subtype & 128) == 0 ? 36 : 12);
					return grip;
				case "MMZPipe":
					return Outline(32, 32);
				case "Teleporter":
					Sprite trigger = Outline(16, 64); trigger.Offset(8, 0); return trigger;
				case "Unused": return Outline(32, 32);
				case "SpinGroup":
					if ((subtype & 0x100) != 0) goto case "MMZSpin";
					int first = (subtype & 0x80) != 0 ? 0 : subtype & 7, members = (subtype & 0x80) != 0 ? 8 : 1;
					pieces = new List<Sprite>();
					for (int i = 0; i < members; i++) { int entry = (first + i) * 6; pieces.Add(new Sprite(frames[0], (short)ByteConverter.ToUInt16(groups, entry), (short)ByteConverter.ToUInt16(groups, entry + 2))); }
					return new Sprite(pieces);
				case "LabyrinthConveyor":
					if (subtype == 0x7F) return alternate[0];
					if ((subtype & 0x80) == 0)
					{
						int route = ByteConverter.ToUInt16(routes, (subtype >> 4) * 2), phase = (subtype & 15) * 4;
						if (phase >= ByteConverter.ToUInt16(routes, route)) phase = 0;
						return new Sprite(frames[4], LConSigned(routes, route + 6 + phase), LConSigned(routes, route + 8 + phase));
					}
					if ((subtype & 0x3F) >= 8) return frames[4];
					int group = ByteConverter.ToUInt16(groups, (subtype & 0x3F) * 2), countLCon = ByteConverter.ToUInt16(groups, group) + 1;
					pieces = new List<Sprite>();
					for (int i = 0; i < countLCon; i++) { int entry = group + 2 + i * 6; bool spikes = (subtype & 0x40) != 0 || (ByteConverter.ToUInt16(groups, entry + 4) & 0x100) != 0; pieces.Add(new Sprite(frames[spikes ? 5 : 4], LConSigned(groups, entry), LConSigned(groups, entry + 2))); }
					return new Sprite(pieces);
				default: return At(frames, data.Frame);
			}
		}
		public override string Name { get { return data.Name; } }
		public override bool RememberState { get { return data.RememberState; } }
		public override byte DefaultSubtype { get { return data.DefaultSubtype; } }
		public override bool Debug { get { return data.Debug; } }
		public override int GetDepth(ObjectEntry obj) { return behavior == "PathSwapper" ? 5 : data.Depth; }
		public override PropertySpec[] CustomProperties { get { return properties.ToArray(); } }
		public override ReadOnlyCollection<byte> Subtypes { get { return new ReadOnlyCollection<byte>(data.Subtypes ?? new byte[] { data.DefaultSubtype }); } }
		private static int FloorColumns(int subtype)
		{
			int columns = subtype & 127;
			return columns >= 1 && columns <= 8 ? columns : 1;
		}

		public override string SubtypeName(byte subtype)
		{
			if (behavior == "Signpost" && subtype == 8)
				return "Placed, multiple exits ($08)";
			if (behavior == "MMZFloor")
			{
				int columns = FloorColumns(subtype);
				return ((subtype & 128) == 0 ? "Crumbling floor, " : "Solid block, ") + columns
					+ (columns == 1 ? " column" : " columns") + " (" + columns * 16 + " px, $" + subtype.ToString("X2") + ")";
			}
			if (behavior == "MMZCrusher")
				return ((subtype & 3) == 1 ? "Tall launcher" : "Small crusher") + ", "
					+ ((subtype & 64) == 0 ? "32" : "48") + " px amplitude, setting " + ((subtype >> 2) & 3) + " ($" + subtype.ToString("X2") + ")";
			ObjectEntry entry = LevelData.ObjectFormat.CreateObject();
			SetSubtype(entry, subtype);
			List<string> settings = new List<string>();
			foreach (PropertySpec property in properties.Take(2))
			{
				object value = property.GetValue(entry);
				string text = Convert.ToString(value, System.Globalization.CultureInfo.InvariantCulture);
				if (property.Enumeration != null)
					foreach (var choice in property.Enumeration)
						if (choice.Value.Equals(value)) { text = choice.Key; break; }
				settings.Add(property.Name + ": " + text);
			}
			return (settings.Count == 0 ? Name : string.Join(", ", settings)) + " ($" + subtype.ToString("X2") + ")";
		}
		public override Sprite Image { get { return SubtypeImage(DefaultSubtype); } }
		public override Sprite SubtypeImage(byte subtype) { return behavior == "SpinGroup" ? frames[0] : Preview(subtype, 0, 0, false); }
		public override Sprite GetSprite(ObjectEntry obj)
		{
			Sprite sprite = new Sprite(Preview(Subtype(obj), obj.X, obj.Y, obj.YFlip, obj.XFlip, behavior == "Platform" || behavior == "Swing" ? MountSettings(obj) : 0, SwingArt(obj.ID)));
			// The droplet keeps its highlight on the same side in both directions.
			if (behavior == "BlueBalls") return sprite;
			if (behavior == "Teleporter") sprite.Flip(obj.XFlip, false);
			else if (behavior == "Saw")
			{
				int movement = SawMovement(Subtype(obj));
				if (alternate != null || (movement >= 0 && movement <= 2)) sprite.Flip(obj.XFlip, obj.YFlip);
			}
			else if (behavior != "Staircase" && behavior != "MMZSpikeCrusher" && behavior != "FireballSpawner" && behavior != "Fireball" && behavior != "Platform" && behavior != "Swing" && behavior != "LabyrinthConveyor" && behavior != "CPZTube" && behavior != "InvisibleSolid" && behavior != "InvisibleHazard" && behavior != "Conveyor" && behavior != "PathSwapper" && behavior != "AutoSpin" && behavior != "Hanging" && behavior != "PullChain") sprite.Flip(obj.XFlip, obj.YFlip);
			return sprite;
		}
		public override Sprite GetDebugOverlay(ObjectEntry obj)
		{
			if (behavior == "BlueBalls" && (Subtype(obj) & 0xF0) != 0)
				return Travel(0, 0, obj.XFlip ? -96 : 96, 0);
			if (behavior == "SpinGroup" || behavior == "MMZSpin")
			{
				bool rectangle = behavior == "SpinGroup" && (Subtype(obj) & 0x100) == 0;
				if (!rectangle && (Subtype(obj) & 1) == 0) return null;
				Sprite guide = new Sprite(rectangle ? rectangleGuide : curveGuide);
				guide.Flip(obj.XFlip, obj.YFlip);
				// Sprite flips reflect pixel edges. The path marks center coordinates.
				guide.Offset(obj.XFlip ? 1 : 0, obj.YFlip ? 1 : 0);
				return guide;
			}
			if (behavior == "LabyrinthConveyor")
			{
				if (Subtype(obj) == 0x7F) return null;
				int routeLCon = Subtype(obj) >> 4;
				if ((Subtype(obj) & 0x80) != 0)
				{
					if ((Subtype(obj) & 0x3F) >= 8) return null;
					int group = ByteConverter.ToUInt16(groups, (Subtype(obj) & 0x3F) * 2);
					routeLCon = (ByteConverter.ToUInt16(groups, group + 6) & 0x7F) >> 4;
				}
				int route = ByteConverter.ToUInt16(routes, routeLCon * 2), cornersLCon = ByteConverter.ToUInt16(routes, route) / 4;
				List<Sprite> segments = new List<Sprite>();
				for (int i = 0; i < cornersLCon; i++) { int a = route + 6 + i * 4, b = route + 6 + ((i + 1) % cornersLCon) * 4; segments.Add(Travel(LConSigned(routes, a), LConSigned(routes, a + 2), LConSigned(routes, b), LConSigned(routes, b + 2))); }
				return new Sprite(segments);
			}
			int movement = Subtype(obj) & 15;
			if (behavior == "Platform")
			{
				if (movement == 1) return Travel(0, 0, 64, 0);
				if (movement == 2) return Travel(0, 0, 128, 0);
				if (movement == 3) return Travel(0, -32, 0, 32);
				if (movement == 4) return Travel(0, -64, 0, 64);
				if (movement == 5) return Travel(0, 0, 128, -64);
				if (movement == 6) return Travel(0, -64, 128, 0);
				if (movement >= 8 && movement <= 11)
				{
					int half = new[] { 16, 48, 80, 112 }[movement - 8];
					return new Sprite(Travel(-half, -half, half, -half), Travel(half, -half, half, half), Travel(half, half, -half, half), Travel(-half, half, -half, -half));
				}
				if (movement == 12) { bool reverse = ((((Subtype(obj) >> 13) & 1) != 0) ^ obj.XFlip); return Travel(reverse ? -128 : 0, 0, reverse ? 127 : 255, 0); }
				if (movement == 13) return Travel(0, -48, 0, 48);
				if (movement >= 14) return Travel(0, -512, 0, 0);
			}
			if (behavior == "CPZLift")
			{
				if (movement == 1) return Travel(-96, 0, 0, 0);
				if (movement == 2) return Travel(0, -128, 0, 0);
				if (movement == 6 || movement == 7) return Travel(0, -192, 0, 0);
			}
			if (behavior == "CPZPlatform" || behavior == "MovingBlock")
			{
				if (movement == 1) return Travel(-96, 0, 0, 0);
				if (movement == 8) return Travel(0, -128, 0, 0);
				if (movement == 9 || movement == 10) return Travel(0, 0, (obj.XFlip ? -1 : 1) * (frames[(Subtype(obj) >> 4) % frames.Length].Width), 0);
			}
			if (behavior == "Lift") return Travel(0, 0, (obj.XFlip ? -1 : 1) * Subtype(obj) * 16, Subtype(obj) * 8);
			if (behavior == "Saw")
			{
				int subtype = Subtype(obj);
				int sawMode = SawMovement(subtype);
				if (sawMode >= 0 && sawMode <= 2)
				{
					bool rail = SawHasRail(subtype);
					int axis = sawMode + 1;
					int x = obj.XFlip ? -1 : 1, y = obj.YFlip ? -1 : 1;
					int stroke = (rail ? 73 : 80) * ((subtype & 128) != 0 ? -1 : 1);
					int startX = rail ? x : 0, startY = rail ? y : 0;
					return Travel(startX, startY, startX + ((axis & 1) != 0 ? x * stroke : 0),
						startY + ((axis & 2) != 0 ? y * stroke : 0));
				}
				if (sawMode == 3) return Travel(-96, 0, 0, 0);
				if (sawMode == 4) return Travel(0, obj.XFlip ? -128 : -48, 0, obj.XFlip ? -80 : 0);
			}
			if (behavior == "RunningDisc")
			{
				int subtype = Subtype(obj), width = (((subtype >> 4) & 15) + 1) * 16, height = ((subtype & 15) + 1) * 16;
				BitmapBits discEllipse = new BitmapBits(width + 1, height + 1);
				int previousX = width, previousY = height / 2;
				for (int angle = 1; angle <= 256; angle++)
				{
					double phase = angle * Math.PI / 128;
					int x = (int)Math.Round((Math.Cos(phase) + 1) * width / 2), y = (int)Math.Round((Math.Sin(phase) + 1) * height / 2);
					discEllipse.DrawLine(LevelData.ColorYellow, previousX, previousY, x, y);
					previousX = x; previousY = y;
				}
				return new Sprite(discEllipse, -width / 2, -height / 2);
			}
			if (behavior != "Teleporter" && behavior != "MMZPipe") return null;
			int routeIndex = Subtype(obj) & (behavior == "MMZPipe" ? 63 : 7);
			if (behavior == "MMZPipe" && (routeIndex == 0 || routeIndex * 2 >= ByteConverter.ToUInt16(routes, 0)))
				return Outline(32, 32);
			int offset = ByteConverter.ToUInt16(routes, routeIndex * 2), count = ByteConverter.ToUInt16(routes, offset) / 4;
			List<Point> points = new List<Point> { Point.Empty };
			for (int i = 0; i < count; i++) points.Add(new Point(ByteConverter.ToUInt16(routes, offset + 2 + i * 4) - obj.X, ByteConverter.ToInt16(routes, offset + 4 + i * 4) - obj.Y));
			return DrawRoute(points, false);
		}

		private static Sprite DrawRoute(IList<Point> points, bool closed)
		{
			int left = points.Min(p => p.X), top = points.Min(p => p.Y);
			BitmapBits bitmap = new BitmapBits(points.Max(p => p.X) - left + 1, points.Max(p => p.Y) - top + 1);
			for (int i = 1; i < points.Count + (closed ? 1 : 0); i++)
			{
				Point a = points[i - 1], b = points[i % points.Count];
				bitmap.DrawLine(LevelData.ColorWhite, a.X - left, a.Y - top, b.X - left, b.Y - top);
			}
			return new Sprite(bitmap, left, top);
		}
		private static int SawMovement(int subtype)
		{
			int movement = (subtype >> 8) & 15;
			return (subtype & 15) == 0 || movement > 6 ? -1 : movement;
		}

		private bool SawHasRail(int subtype)
		{
			return alternate != null && SawMovement(subtype) == 2;
		}

		private static Sprite Travel(int x1, int y1, int x2, int y2)
		{
			int left = Math.Min(x1, x2) - 3, top = Math.Min(y1, y2) - 3;
			BitmapBits bitmap = new BitmapBits(Math.Abs(x2 - x1) + 7, Math.Abs(y2 - y1) + 7);
			bitmap.DrawLine(LevelData.ColorWhite, x1 - left, y1 - top, x2 - left, y2 - top);
			bitmap.DrawRectangle(LevelData.ColorYellow, x1 - left - 2, y1 - top - 2, 4, 4);
			bitmap.DrawRectangle(LevelData.ColorYellow, x2 - left - 2, y2 - top - 2, 4, 4);
			return new Sprite(bitmap, left, top);
		}
		private static int LConSigned(byte[] data, int offset) { return unchecked((short)ByteConverter.ToUInt16(data, offset)); }
	}

	// Release SonLVL compiles definitions in parallel and names cached DLLs
	// after CodeType. Every object ID needs a distinct type/cache filename,
	// even though its implementation is shared here. Zone overrides keep the
	// same type because they replace that ID before definitions are loaded.
	public sealed class Spring : RuntimeObject { }
	public sealed class PathSwapper : RuntimeObject { }
	public sealed class AutoSpin : RuntimeObject { }
	public sealed class LabyrinthConveyor : RuntimeObject { }
	public sealed class BubbleGenerator : RuntimeObject { }
	public sealed class TiltingPlatform : RuntimeObject { }
	public sealed class FlappingDoor : RuntimeObject { }
	public sealed class Harpoon : RuntimeObject { }
	public sealed class DiagonalLift : RuntimeObject { }
	public sealed class SwingingPlatform : RuntimeObject { }
	public sealed class SwingTerrain0 : RuntimeObject { }
	public sealed class SwingTerrain1 : RuntimeObject { }
	public sealed class SwingRail : RuntimeObject { }
	public sealed class SwingBall : RuntimeObject { }
	public sealed class Platform : RuntimeObject { }
	public sealed class Staircase : RuntimeObject { }
	public sealed class HangingSurface : RuntimeObject { }
	public sealed class PullChain : RuntimeObject { }
	public sealed class ChemicalPlantPlatform : RuntimeObject { }
	public sealed class CPZGate : RuntimeObject { }
	public sealed class CPZCap : RuntimeObject { }
	public sealed class CPZSquare : RuntimeObject { }
	public sealed class CPZBooster : RuntimeObject { }
	public sealed class CPZTube : RuntimeObject { }
	public sealed class CPZLever : RuntimeObject { }
	public sealed class CPZFloat : RuntimeObject { }
	public sealed class CPZExit : RuntimeObject { }
	public sealed class Spiny : RuntimeObject { }
	public sealed class SpinyWall : RuntimeObject { }
	public sealed class Grabber : RuntimeObject { }
	public sealed class CollapsingLedge : RuntimeObject { }
	public sealed class CollapsingFloor : RuntimeObject { }
	public sealed class MechaBu : RuntimeObject { }
	public sealed class PohBee : RuntimeObject { }
	public sealed class Dango : RuntimeObject { }
	public sealed class SizeLaser : RuntimeObject { }
	public sealed class SpikeCrusher : RuntimeObject { }
	public sealed class Scenery : RuntimeObject { }
	public sealed class Bridge : RuntimeObject { }
	public sealed class HiddenPalaceWaterfall : RuntimeObject { }
	public sealed class BlueBalls : RuntimeObject { }
	public sealed class Ballhog : RuntimeObject { }
	public sealed class Chopper : RuntimeObject { }
	public sealed class FireballSpawner : RuntimeObject { }
	public sealed class Fireball : RuntimeObject { }
	public sealed class Jaws : RuntimeObject { }
	public sealed class VerticalDoor : RuntimeObject { }
	public sealed class BreakableWall : RuntimeObject { }
	public sealed class Eggman : RuntimeObject { }
	public sealed class Capsule : RuntimeObject { }
	public sealed class Newtron : RuntimeObject { }
	public sealed class EdgeWall : RuntimeObject { }
	public sealed class EmeraldHillWaterfall : RuntimeObject { }
	public sealed class BBat : RuntimeObject { }
	public sealed class Gator : RuntimeObject { }
	public sealed class Aquis : RuntimeObject { }
	public sealed class Skyhorse : RuntimeObject { }
	public sealed class Piranha : RuntimeObject { }
	public sealed class Caterkiller : RuntimeObject { }
	public sealed class Unused71 : RuntimeObject { }
	public sealed class Checkpoint : RuntimeObject { }
	public sealed class HiddenBonus : RuntimeObject { }
	public sealed class Signpost : RuntimeObject { }
	public sealed class Junction : RuntimeObject { }
	public sealed class RunningDisc : RuntimeObject { }
	public sealed class Conveyor : RuntimeObject { }
	public sealed class SpinTrap : RuntimeObject { }
	public sealed class Saw : RuntimeObject { }
	public sealed class Stomper : RuntimeObject { }
	public sealed class VanishingPlatform : RuntimeObject { }
	public sealed class Flamethrower : RuntimeObject { }
	public sealed class Electrocuter : RuntimeObject { }
	public sealed class ConveyorPlatformGroup : RuntimeObject { }
	public sealed class MovingGirder : RuntimeObject { }
	public sealed class TransportPipe : RuntimeObject { }
	public sealed class InvisibleHazard : RuntimeObject { }
	public sealed class InvisibleSolid : RuntimeObject { }
	public sealed class MovingBlock : RuntimeObject { }
	public sealed class Bomb : RuntimeObject { }
	public sealed class Button : RuntimeObject { }

}
