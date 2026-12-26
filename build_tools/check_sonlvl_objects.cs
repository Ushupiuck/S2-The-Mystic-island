// Compile alongside a released SonLVLAPI.dll; see SonLVL INI Files/README.md.
// Loads the actual editor definitions, including XML and CodeDOM compilation.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Globalization;
using System.IO;
using System.Linq;
using SonicRetro.SonLVL.API;
using ByteConverter = SonicRetro.SonLVL.API.ByteConverter;

class CheckSonLVLObjects
{
	static int failures, placements, definitions, subtypes, properties;
	static string current;
	static readonly List<string> logs = new List<string>();
	static readonly HashSet<string> previewed = new HashSet<string>();

	class GridContext : ITypeDescriptorContext
	{
		public IContainer Container { get { return null; } }
		public object Instance { get; private set; }
		public PropertyDescriptor PropertyDescriptor { get; private set; }
		public GridContext(Entry entry, PropertyDescriptor property) { Instance = entry; PropertyDescriptor = property; }
		public object GetService(Type serviceType) { return null; }
		public bool OnComponentChanging() { return true; }
		public void OnComponentChanged() { }
	}

	static SonicRetro.SonLVL.API.S3K.S3KObjectEntry NewEntry(byte id, ushort subtype, bool xflip = false, bool yflip = false, bool anyY = false)
	{
		ObjectEntry entry = LevelData.ObjectFormat.CreateObject();
		entry.ID = id;
		entry.GetType().GetProperty("FullSubType").SetValue(entry, subtype, null);
		entry.XFlip = xflip;
		entry.YFlip = yflip;
		((SonicRetro.SonLVL.API.S3K.S3KObjectEntry)entry).LoadAtAnyYPos = anyY;
		return (SonicRetro.SonLVL.API.S3K.S3KObjectEntry)entry;
	}

	static void Fail(string message)
	{
		Console.Error.WriteLine(current + ": " + message);
		failures++;
	}

	static bool IsUnknown(Sprite sprite)
	{
		return sprite.Size == LevelData.UnknownSprite.Size
			&& sprite.GetBitmap().Bits.SequenceEqual(LevelData.UnknownSprite.GetBitmap().Bits);
	}

	static void CheckImage(Sprite sprite, string context)
	{
		if (sprite == null || sprite.Width == 0 || sprite.Height == 0 || IsUnknown(sprite))
			Fail("Missing preview: " + context);
	}

	static void RoundTripProperties(ObjectDefinition definition, byte id)
	{
		// Exercise the same descriptor/converter path as the property grid.
		// Direct getter/setter checks alone miss invalid enum converters.
		ObjectEntry gridEntry = NewEntry(id, definition.DefaultSubtype);
		PropertyDescriptorCollection descriptors = TypeDescriptor.GetProperties(gridEntry);
		foreach (PropertySpec property in definition.CustomProperties)
		{
			PropertyDescriptor descriptor = descriptors[property.Name];
			var context = new GridContext(gridEntry, descriptor);
			TypeConverter converter = descriptor.Converter;
			if (converter.GetStandardValuesSupported(context)) converter.GetStandardValues(context);
			object value = descriptor.GetValue(gridEntry);
			string text = converter.ConvertToString(context, CultureInfo.InvariantCulture, value);
			if (string.IsNullOrEmpty(text)) Fail("Blank property-grid value: $" + id.ToString("X2") + " " + property.Name);
			byte[] before = gridEntry.GetBytes();
			descriptor.SetValue(gridEntry, converter.ConvertFromString(context, CultureInfo.InvariantCulture, text));
			if (!gridEntry.GetBytes().SequenceEqual(before)) Fail("Property-grid conversion changed " + property.Name);
		}
		IEnumerable<byte> values = definition.GetType().Namespace == "MysticIsland.ObjectDefinitions"
			? Enumerable.Range(0, 256).Select(i => (byte)i) : definition.Subtypes;
		foreach (int upper in new[] { 0, 0xA500 })
		foreach (byte subtype in values)
			foreach (PropertySpec property in definition.CustomProperties)
			{
				ObjectEntry entry = NewEntry(id, (ushort)(upper | subtype), true, true, true);
				byte[] before = entry.GetBytes();
				object value = property.GetValue(entry);
				property.SetValue(entry, value);
				if (!entry.GetBytes().SequenceEqual(before))
					Fail("Property round trip changed $" + id.ToString("X2") + "/$" + subtype.ToString("X2") + " " + property.Name);
				properties++;
			}
	}

	static Bitmap PreviewBitmap(Sprite sprite)
	{
		BitmapBits pixels = sprite.GetBitmap();
		// Explicit ARGB keeps transparent palette entries portable to libgdiplus.
		Bitmap image = new Bitmap(pixels.Width, pixels.Height);
		for (int y = 0; y < pixels.Height; y++)
			for (int x = 0; x < pixels.Width; x++)
				image.SetPixel(x, y, pixels[x, y] == 0 ? Color.Transparent : Color.FromArgb(255, LevelData.BmpPal.Entries[pixels[x, y]]));
		return image;
	}

	static void Preview(string directory)
	{
		string list = string.Join("-", LevelData.Level.ObjectList ?? new string[0]);
		if (!previewed.Add(list)) return;
		List<KeyValuePair<byte, ObjectDefinition>> items = LevelData.ObjTypes.OrderBy(p => p.Key).ToList();
		const int columns = 4, width = 260, height = 160;
		using (Bitmap sheet = new Bitmap(columns * width, ((items.Count + columns - 1) / columns) * height))
		using (Graphics graphics = Graphics.FromImage(sheet))
		using (Font font = new Font(FontFamily.GenericSansSerif, 10))
		{
			graphics.Clear(Color.FromArgb(35, 39, 45));
			graphics.InterpolationMode = InterpolationMode.NearestNeighbor;
			graphics.PixelOffsetMode = PixelOffsetMode.Half;
			for (int i = 0; i < items.Count; i++)
			{
				var item = items[i];
				int x = (i % columns) * width, y = (i / columns) * height;
				graphics.DrawString("$" + item.Key.ToString("X2") + " " + item.Value.Name, font, Brushes.White, x + 8, y + 8);
				Sprite sprite = item.Value.Image;
				if (sprite.Width == 0 || sprite.Height == 0) continue;
				using (Bitmap image = PreviewBitmap(sprite))
				{
					float scale = Math.Min(2, Math.Min((width - 16f) / image.Width, (height - 36f) / image.Height));
					graphics.DrawImage(image, x + (width - image.Width * scale) / 2, y + 30 + (height - 36 - image.Height * scale) / 2, image.Width * scale, image.Height * scale);
				}
			}
			Directory.CreateDirectory(directory);
			sheet.Save(Path.Combine(directory, Path.GetFileNameWithoutExtension(list) + ".png"));
		}
	}

	static void CheckSignpost()
	{
		ObjectDefinition definition = LevelData.ObjTypes[0x7E];
		var exits = definition.CustomProperties.Single(p => p.Name == "Multiple exits");
		if (!definition.Subtypes.Contains(8)) Fail("Signpost picker lacks the multiple-exit preset.");
		foreach (bool rawFlag in new[] { false, true })
		{
			var sign = NewEntry(0x7E, 0xA504, true, true, rawFlag);
			byte[] original = sign.GetBytes();
			PropertyDescriptor anyY = TypeDescriptor.GetProperties(sign)["LoadAtAnyYPos"];
			anyY.SetValue(sign, false);
			if (!(bool)anyY.GetValue(sign) || !sign.GetBytes().SequenceEqual(original))
				Fail("Signpost any-Y must stay on without rewriting stored flags.");
			exits.SetValue(sign, 1);
			byte[] saved = LevelData.ObjectFormat.WriteLayout(new List<ObjectEntry> { sign });
			if (ByteConverter.ToUInt16(saved, 2) != 0xE000) Fail("Signpost save lost any-Y or a flip.");
			if (ByteConverter.ToUInt16(saved, 6) != 0xA50C) Fail("Multiple exits changed other settings.");
			exits.SetValue(sign, 0);
			if (!sign.GetBytes().SequenceEqual(original)) Fail("Signpost flags did not round trip.");
			sign.ID = 0x7D;
			if ((bool)anyY.GetValue(sign) != rawFlag) Fail("Signpost any-Y leaked to another object.");
		}
	}

	static void CheckSwitcher()
	{
		var entry = NewEntry(0x0A, 0xE9, true);
		ObjectDefinition definition = LevelData.ObjTypes[0x0A];
		int expected = definition.CustomProperties.Any(p => p.Name == "Appearance") ? 8 : 7;
		if (definition.CustomProperties.Length != expected) Fail("Switcher settings did not load.");
		if (expected == 8)
		{
			var appearance = definition.CustomProperties.Single(p => p.Name == "Appearance");
			for (int low = 0; low < 256; low++)
			{
				var variant = NewEntry(0x0A, (ushort)low);
				appearance.SetValue(variant, 1);
				if (ByteConverter.ToUInt16(variant.GetBytes(), 6) != (0x8000 | low)) Fail("MMZ appearance overwrote the low byte.");
				Sprite assembly = definition.GetSprite(variant);
				if (assembly.Width != 80 || assembly.Height != 192) Fail("MMZ preview omitted a plate or rail.");
				definition.CustomProperties.Single(p => p.Name == "Ground only").SetValue(variant, (low >> 7) ^ 1);
				if (ByteConverter.ToUInt16(variant.GetBytes(), 6) != (0x8000 | (low ^ 0x80))) Fail("Low-byte edit removed the MMZ flag.");
				appearance.SetValue(variant, 0);
				if (ByteConverter.ToUInt16(variant.GetBytes(), 6) != (low ^ 0x80)) Fail("Invisible appearance overwrote shared settings.");
			}
		}
		definition.CustomProperties.Single(p => p.Name == "Direction").SetValue(entry, 1);
		if (entry.SubType != 0xED || !entry.XFlip) Fail("Switcher direction overwrote unrelated flags.");
		definition.CustomProperties.Single(p => p.Name == "Ground only").SetValue(entry, 0);
		if (entry.SubType != 0x6D) Fail("Switcher ground flag overwrote path/priority bits.");
		for (int size = 0; size < 4; size++)
		{
			entry.SubType = (byte)size;
			if (definition.GetSprite(entry).Height != 64 << size) Fail("Incorrect vertical switcher size.");
			entry.SubType |= 4;
			if (definition.GetSprite(entry).Width != 64 << size) Fail("Incorrect horizontal switcher size.");
		}
		for (int subtype = 0; subtype < 256; subtype++)
		{
			entry.SubType = (byte)subtype;
			Sprite marker = definition.GetSprite(entry);
			if (marker.X != -marker.Width / 2 || marker.Y != -marker.Height / 2) Fail("Switcher marker is not centered.");
			if (marker.Strips.Any(strip => !strip.Priority)) Fail("Switcher marker can be hidden behind foreground art.");
			byte[] pixels = marker.GetBitmap().Bits;
			entry.XFlip = !entry.XFlip;
			entry.YFlip = !entry.YFlip;
			if (!pixels.SequenceEqual(definition.GetSprite(entry).GetBitmap().Bits)) Fail("Unused placement flips changed a switcher marker.");
			foreach (byte pathBit in new byte[] { 8, 16 })
			{
				entry.SubType = (byte)(subtype ^ pathBit);
				if (pixels.SequenceEqual(definition.GetSprite(entry).GetBitmap().Bits)) Fail("Switcher path numbers did not change with their bit.");
			}
		}
	}

	static void CheckDefinitionTypes()
	{
		var cacheNames = new HashSet<string>();
		foreach (var item in LevelData.INIObjDefs)
		{
			byte id;
			if (!byte.TryParse(item.Key, System.Globalization.NumberStyles.HexNumber, System.Globalization.CultureInfo.InvariantCulture, out id)
				|| item.Value.CodeFile == null) continue;
			string expected = item.Value.CodeType;
			if (!cacheNames.Add(expected)) Fail("Multiple objects compile into the same DLL cache: " + expected);
			ObjectDefinition definition;
			if (!LevelData.ObjTypes.TryGetValue(id, out definition) || definition.GetType().FullName != expected)
				Fail("Custom definition fell back or failed to load: $" + id.ToString("X2") + " expected " + expected);
		}
	}

	static void CheckConveyor()
	{
		ObjectDefinition definition = LevelData.ObjTypes[0xA2];
		for (int subtype = 0; subtype < 256; subtype++)
		{
			Sprite area = definition.SubtypeImage((byte)subtype);
			int width = ((subtype & 15) + 1) * 16, height = (subtype & 128) == 0 ? 48 : 112;
			if (area.Bounds != new Rectangle(-width / 2, -height, width, height)) Fail("Incorrect terrain-conveyor area.");
		}
		var entry = NewEntry(0xA2, 0xAF, false, true, true);
		definition.CustomProperties.Single(p => p.Name == "Width").SetValue(entry, 6);
		if (entry.SubType != 0xA6) Fail("Conveyor width changed its height or speed.");
		definition.CustomProperties.Single(p => p.Name == "Direction").SetValue(entry, 1);
		if (!entry.XFlip || !entry.YFlip || !entry.LoadAtAnyYPos || entry.SubType != 0xA6) Fail("Conveyor direction changed unrelated flags.");
	}

	static void CheckSpinPlatforms()
	{
		if (!LevelData.ObjTypes.ContainsKey(0xA9)) return;
		ObjectDefinition definition = LevelData.ObjTypes[0xA9];
		bool smz = definition.DefaultSubtype == 0x80;
		ushort single = (ushort)(smz ? 0x100 : 0);
		Sprite flat = definition.GetSprite(NewEntry(0xA9, single));
		int[] forms = smz ? new[] { 0, 2, 7, 0x80, 0x100, 0x101, 0x102 } : new[] { 0, 1, 2 };
		foreach (ushort form in forms)
		{
			Sprite original = definition.GetSprite(NewEntry(0xA9, form));
			Sprite guide = definition.GetDebugOverlay(NewEntry(0xA9, form));
			bool fixedForm = form == single || form == single + 2;
			if ((guide == null) != fixedForm) Fail("Incorrect route overlay for $" + form.ToString("X3"));
			if (form == 0x80 && guide.Bounds != new Rectangle(-108, -86, 220, 173)) Fail("Incorrect rectangle corners.");
			if (form == single + 2 && original.Width != flat.Width + 32) Fail("Incorrect fixed pair spacing.");
			if (form == single + 1 && original.Height <= flat.Height) Fail("Missing curved conveyor.");
			if (form == 0x80 && original.Width != flat.Width + 219) Fail("Missing rectangular conveyor.");
			for (int flip = 1; flip < 4; flip++)
			{
				bool x = (flip & 1) != 0, y = (flip & 2) != 0;
				Sprite expected = new Sprite(original);
				expected.Flip(x, y);
				ObjectEntry entry = NewEntry(0xA9, form, x, y);
				Sprite actual = definition.GetSprite(entry);
				if (guide != null)
				{
					Sprite path = definition.GetDebugOverlay(entry);
					int left = x ? 1 - guide.Bounds.Right : guide.X, top = y ? 1 - guide.Bounds.Bottom : guide.Y;
					if (path.X != left || path.Y != top || path.Size != guide.Size) Fail("Incorrect mirrored route origin.");
				}
				if (actual.Bounds != expected.Bounds || !actual.GetBitmap().Bits.SequenceEqual(expected.GetBitmap().Bits))
					Fail("Incorrect mirrored conveyor $" + form.ToString("X3") + " flags " + flip);
			}
		}
	}

	static void CheckBlueBalls()
	{
		ObjectDefinition definition = LevelData.ObjTypes[0x24];
		var entry = NewEntry(0x24, 0xA50F);
		Sprite drop = definition.GetSprite(entry);
		if (drop.Width != 16 || drop.Height != 16 || definition.GetDebugOverlay(entry) != null)
			Fail("Incorrect Blue Balls arc preview.");
		PropertySpec motion = definition.CustomProperties.Single(p => p.Name == "Motion");
		motion.SetValue(entry, 1);
		if (ByteConverter.ToUInt16(entry.GetBytes(), 6) != 0xA51F) Fail("Blue Balls motion changed the count or upper byte.");
		entry = NewEntry(0x24, 0xA5F5);
		foreach (bool flip in new[] { false, true })
		{
			entry.XFlip = flip;
			if (!definition.GetSprite(entry).GetBitmap().Bits.SequenceEqual(drop.GetBitmap().Bits))
				Fail("Blue Balls travel changed the droplet highlight.");
			Sprite guide = definition.GetDebugOverlay(entry);
			if (guide == null || guide.Width != 101 || guide.X != (flip ? -98 : -2))
				Fail("Incorrect Blue Balls pipe displacement.");
		}
		motion.SetValue(entry, 0);
		if (ByteConverter.ToUInt16(entry.GetBytes(), 6) != 0xA505) Fail("Blue Balls kept a nonzero pipe selector in arc mode.");
	}

	static void CheckBallhog()
	{
		ObjectDefinition definition = LevelData.ObjTypes[0x21];
		PropertySpec mode = definition.CustomProperties.Single(p => p.Name == "Behavior");
		PropertySpec lifetime = definition.CustomProperties.Single(p => p.Name == "Bomb lifetime (seconds)");
		// Boundary cases include the word CMP/BPL range and word timer wrap.
		int[] values = { 0x0F, 0x10, 0x1E, 0x1F, 0x20, 0x30, 0x9E, 0x9F, 0xFF };
		int[] modes = { 0, 1, 2, 3, 3, 3, 3, 3, 3 };
		double[] seconds = { 15, 255 / 60.0, 14, 65476 / 60.0, 0, 16, 126, 127, 223 };
		for (int i = 0; i < values.Length; i++)
		{
			ObjectEntry entry = NewEntry(0x21, (ushort)values[i]);
			if ((int)mode.GetValue(entry) != modes[i] || (double)lifetime.GetValue(entry) != seconds[i]) Fail("Incorrect Ballhog settings for $" + values[i].ToString("X2"));
		}
		ObjectEntry moving = NewEntry(0x21, 0x11);
		lifetime.SetValue(moving, 143.0);
		if (moving.SubType != 0x1E) Fail("Moving Ballhog lifetime did not respect its packed mode range.");
	}

	static void CheckRings()
	{
		var layout = (RingLayoutFormat)LevelData.RingFormat;
		if (!LevelData.ringendterm || LevelData.ringstartterm
			|| !layout.WriteLayout(LevelData.Rings).SequenceEqual(File.ReadAllBytes(LevelData.Level.Rings)))
			Fail("Ring layout did not round trip through the editor.");
		CheckImage(layout.Image, "ring picker");
		foreach (RingEntry ring in LevelData.Rings)
		{
			CheckImage(ring.Sprite, "ring at " + ring.Position);
			var copy = (RingEntry)layout.CreateRing();
			copy.Data = ring.Data;
			if (!copy.GetBytes().SequenceEqual(ring.GetBytes()))
				Fail("Ring clipboard round trip lost data at " + ring.Position);
		}
	}

	static void CheckRingProperties()
	{
		var layout = (RingLayoutFormat)LevelData.RingFormat;
		var ring = (SonicRetro.SonLVL.API.S2.S2RingEntry)layout.CreateRing();
		PropertyDescriptor path = TypeDescriptor.GetProperties(ring)["Path"];
		var context = new GridContext(ring, path);
		if (path.Converter.ConvertToString(context, CultureInfo.InvariantCulture, path.GetValue(ring)) != "Shared")
			Fail("New rings should use both collision paths.");
		ring.X = 0x079F;
		ring.Y = 0x0087;
		var rings = new List<RingEntry> { ring };
		string[] paths = { "Shared", "Primary", "Secondary" };
		byte[] tags = { 0, 0x40, 0x80 };
		for (int i = 0; i < paths.Length; i++)
		{
			path.SetValue(ring, path.Converter.ConvertFromString(context, CultureInfo.InvariantCulture, paths[i]));
			var expected = new byte[] { 0x07, 0x9F, tags[i], 0x87, 0xFF, 0xFF, 0, 0 };
			if (!layout.WriteLayout(rings).SequenceEqual(expected))
				Fail("Changing the collision path wrote incorrect bytes for " + paths[i]);
		}

		ring.Count = 8;
		ring.Direction = Direction.Vertical;
		ring.Y += 24;
		byte[] column = { 0x81, 0x07, 0x07, 0x9F, 0x80, 0x9F, 0xFF, 0xFF, 0, 0 };
		byte[] bytes = layout.WriteLayout(rings);
		var reloaded = layout.ReadLayout(bytes);
		if (!bytes.SequenceEqual(column) || layout.CountRings(reloaded) != 8
			|| !reloaded[0].GetBytes().SequenceEqual(ring.GetBytes()))
			Fail("Moving and saving a secondary column lost its path, position or grouping.");
		var pasted = layout.CreateRing();
		pasted.Data = ring.Data;
		if (!pasted.GetBytes().SequenceEqual(ring.GetBytes()))
			Fail("Pasting a column into a new ring lost its group prefix.");
	}

	static void CheckLevel(string name, string previewDirectory)
	{
		current = name;
		logs.Clear();
		LevelData.LoadLevel(name, true);
		foreach (string diagnostic in logs.Where(line => line.Contains("error CS") || line.Contains("warning CS")).Distinct())
			Console.Error.WriteLine(current + ": " + diagnostic);
		foreach (string line in logs)
			if (line.Contains("Error") || line.Contains("failed") || line.Contains("not found")) Fail(line);
		CheckRings();
		CheckDefinitionTypes();
		foreach (var item in LevelData.ObjTypes)
		{
			ObjectDefinition definition = item.Value;
			string context = "$" + item.Key.ToString("X2") + " " + definition.Name;
			CheckImage(definition.Image, context);
			foreach (byte subtype in definition.Subtypes)
			{
				if (definition.Subtypes.Count > 1 && string.IsNullOrWhiteSpace(definition.SubtypeName(subtype)))
					Fail("Blank subtype name: " + context + "/$" + subtype.ToString("X2"));
				// Hidden bonus 0 intentionally has no graphic or award.
				if (!(item.Key == 0x7D && subtype == 0)) CheckImage(definition.SubtypeImage(subtype), context + "/$" + subtype.ToString("X2"));
				subtypes++;
			}
			RoundTripProperties(definition, item.Key);
			definitions++;
		}
		foreach (ObjectEntry entry in LevelData.Objects)
		{
			ObjectDefinition definition;
			if (!LevelData.ObjTypes.TryGetValue(entry.ID, out definition)) { Fail("Undefined placement $" + entry.ID.ToString("X2")); continue; }
			for (int flip = 0; flip < 4; flip++)
			{
				ObjectEntry copy = LevelData.ObjectFormat.CreateObject();
				copy.FromBytes(entry.GetBytes());
				copy.XFlip = (flip & 1) != 0;
				copy.YFlip = (flip & 2) != 0;
				CheckImage(definition.GetSprite(copy), "$" + entry.ID.ToString("X2") + "/$" + entry.SubType.ToString("X2"));
				definition.GetDebugOverlay(copy);
			}
			placements++;
		}
		bool terminator;
		byte[] original = File.ReadAllBytes(LevelData.Level.Objects);
		var entries = LevelData.ObjectFormat.ReadLayout(original, out terminator);
		if (!LevelData.ObjectFormat.WriteLayout(entries, terminator).SequenceEqual(original)) Fail("Object placement bytes did not round trip.");
		CheckSignpost();
		CheckSwitcher();
		CheckBlueBalls();
		CheckBallhog();
		CheckConveyor();
		CheckSpinPlatforms();
		CheckPlatform();
		CheckWordLayout();
		CheckTerrainLayout();
		CheckPlatformMounts();
		CheckMMZFloors(previewDirectory);
		CheckMMZScenery();
		CheckRunningDiscs();
		if (previewDirectory != null) Preview(previewDirectory);
		Console.WriteLine("PASS " + name + " (" + LevelData.Objects.Count + " placements)");
	}

	static void CheckRunningDiscs()
	{
		ObjectDefinition definition;
		if (!LevelData.ObjTypes.TryGetValue(0xA1, out definition)) return;
		var entry = NewEntry(0xA1, 0xA788, true, true, true);
		byte[] before = entry.GetBytes();
		string[] names = { "Width", "Height", "Rotation speed", "Spot" };
		int[] values = { 15, 2, -8, 0 };
		int[] words = { 0xA7F8, 0xA7F2, 0x87F2, 0x86F2 };
		for (int i = 0; i < names.Length; i++)
		{
			definition.CustomProperties.Single(p => p.Name == names[i]).SetValue(entry, values[i]);
			byte[] actual = entry.GetBytes();
			if (SonicRetro.SonLVL.API.ByteConverter.ToUInt16(actual, 6) != words[i] || !actual.Take(6).SequenceEqual(before.Take(6)))
				Fail("Running-disc setting changed unrelated bits: " + names[i]);
		}
		for (int size = 0; size < 256; size++)
		{
			var probe = NewEntry(0xA1, (ushort)(0xA700 | size));
			Sprite overlay = definition.GetDebugOverlay(probe);
			int width = ((size >> 4) + 1) * 16, height = ((size & 15) + 1) * 16;
			if (overlay == null || overlay.Width != width + 1 || overlay.Height != height + 1)
				Fail("Running-disc ellipse has incorrect dimensions: " + size);
			else
			{
				BitmapBits bitmap = overlay.GetBitmap();
				if (bitmap[0, 0] != 0 || bitmap[width / 2, 0] != LevelData.ColorYellow
					|| bitmap[0, height / 2] != LevelData.ColorYellow || bitmap[width, height / 2] != LevelData.ColorYellow
					|| bitmap[width / 2, height] != LevelData.ColorYellow) Fail("Running-disc overlay is not an ellipse: " + size);
			}
		}
	}

	static void CheckMMZScenery()
	{
		if (Path.GetFileName(LevelData.Level.Objects) != "LV0F_2.bin") return;
		var animals = LevelData.ObjTypes[0x0E];
		if (animals.DefaultSubtype != 1 || !animals.Subtypes.SequenceEqual(new byte[] { 1, 2 }))
			Fail("MMZ2 needs two placed animal subtypes, starting with the dove.");
		var dove = animals.GetSprite(NewEntry(0x0E, 1));
		var sheep = animals.GetSprite(NewEntry(0x0E, 2));
		if (dove.GetBitmap().Bits.SequenceEqual(sheep.GetBitmap().Bits))
			Fail("MMZ2 dove and sheep use the same preview.");
		var goal = LevelData.ObjTypes[0xC3].GetSprite(NewEntry(0xC3, 0));
		if (goal.Width < 30 || goal.Height < 50)
			Fail("MMZ2 goal preview omitted the board or the post.");
	}

	static void CheckMMZFloors(string previewDirectory)
	{
		ObjectDefinition definition;
		if (!LevelData.ObjTypes.TryGetValue(0x1B, out definition)
			|| !definition.CustomProperties.Any(property => property.Name == "Columns")) return;
		for (int columns = 1; columns <= 8; columns++)
		{
			Sprite preview = definition.SubtypeImage((byte)columns);
			if (preview.Width != columns * 16) Fail("MMZ floor preview has the wrong segment count: " + columns);
			foreach (int upper in new[] { 0, 0x800, 0x1000, 0xA500 })
			foreach (int solid in new[] { 0, 128 })
			{
				var entry = NewEntry(0x1B, (ushort)(upper | solid | columns));
				Sprite placed = definition.GetSprite(entry);
				if (placed.Size != preview.Size || !placed.GetBitmap().Bits.SequenceEqual(preview.GetBitmap().Bits))
					Fail("MMZ floor length preview lost high subtype bits or static mode: " + columns);
			}
		}
		if (previewDirectory == null) return;
		using (Bitmap sheet = new Bitmap(1160, 440))
		using (Graphics graphics = Graphics.FromImage(sheet))
		using (Font font = new Font(FontFamily.GenericSansSerif, 9))
		{
			graphics.Clear(Color.FromArgb(35, 39, 45));
			graphics.InterpolationMode = InterpolationMode.NearestNeighbor;
			graphics.PixelOffsetMode = PixelOffsetMode.Half;
			for (int i = 0; i < 16; i++)
			{
				byte subtype = (byte)((i / 8) * 128 + i % 8 + 1);
				int x = (i % 4) * 290, y = (i / 4) * 110;
				graphics.DrawString(definition.SubtypeName(subtype), font, Brushes.White, new RectangleF(x + 4, y + 4, 282, 30));
				using (Bitmap image = PreviewBitmap(definition.SubtypeImage(subtype)))
					graphics.DrawImage(image, x + (290 - image.Width * 2) / 2, y + 38, image.Width * 2, image.Height * 2);
			}
			Directory.CreateDirectory(previewDirectory);
			sheet.Save(Path.Combine(previewDirectory, "MMZ-floor-" + Path.GetFileNameWithoutExtension(LevelData.Level.Objects) + ".png"));
		}

	}

	static void CheckTerrainLayout()
	{
		if (LevelData.LayoutFormat.GetType().FullName != "MysticIsland.LevelLayouts.Layout") return;
		var format = (LayoutFormatCombined)LevelData.LayoutFormat;
		byte[] original = Compression.Decompress(LevelData.Level.Layout, LevelData.Level.LayoutCompression);
		byte[] saved; format.WriteLayout(LevelData.Layout, out saved);
		if (!original.SequenceEqual(saved)) Fail("Terrain layout bytes did not round trip.");
		var probe = new LayoutData { FGLayout = new ushort[37, 25], BGLayout = new ushort[7, 3] };
		probe.FGLayout[36, 24] = 1023; probe.BGLayout[6, 2] = 768;
		format.WriteLayout(probe, out saved);
		var copy = new LayoutData(); format.ReadLayout(saved, copy);
		if (copy.FGLayout.GetLength(0) != 37 || copy.FGLayout.GetLength(1) != 25 ||
			copy.BGLayout.GetLength(0) != 7 || copy.BGLayout.GetLength(1) != 3 ||
			copy.FGLayout[36, 24] != 1023 || copy.BGLayout[6, 2] != 768)
			Fail("Independent terrain dimensions/word IDs did not round trip.");
	}

	static void CheckPlatform()
	{
		ObjectDefinition definition;
		if (!LevelData.ObjTypes.TryGetValue(0x18, out definition) || !definition.CustomProperties.Any(p => p.Name == "Switch channel")) return;
		var entry = NewEntry(0x18, 0x419E, true, true, true);
		byte[] original = entry.GetBytes();
		byte[] image = definition.GetSprite(entry).GetBitmap().Bits;
		string[] names = { "Switch channel", "Rider sag", "Phase / corner", "Interaction", "Movement", "Falling" };
		int[] values = { 15, 0, 3, 0, 5, 1 };
		ushort[] words = { 0xE19E, 0xE11E, 0xE11E, 0xE01E, 0xE015, 0xF015 };
		for (int i = 0; i < names.Length; i++)
		{
			definition.CustomProperties.Single(p => p.Name == names[i]).SetValue(entry, values[i]);
			byte[] actual = entry.GetBytes();
			if (SonicRetro.SonLVL.API.ByteConverter.ToUInt16(actual, 6) != words[i] || !actual.Take(6).SequenceEqual(original.Take(6))) Fail("Platform settings overlap: " + names[i]);
			if (!definition.GetSprite(entry).GetBitmap().Bits.SequenceEqual(image)) Fail("Platform settings changed its shape: " + names[i]);
		}
		for (int shape = 5; shape < 8; shape++)
		{
			var invalid = NewEntry(0x18, (ushort)(0xF180 | (shape << 4)));
			var fallback = NewEntry(0x18, 0xF180);
			if (!definition.GetSprite(invalid).GetBitmap().Bits.SequenceEqual(definition.GetSprite(fallback).GetBitmap().Bits)) Fail("Invalid platform shape differs from runtime fallback.");
		}
	}

	static void CheckPlatformMounts()
	{
		foreach (byte id in new byte[] { 0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE })
		{
			ObjectDefinition definition;
			if (!LevelData.ObjTypes.TryGetValue(id, out definition) || !definition.CustomProperties.Any(p => p.Name == "Carries")) continue;
			for (int mount = 0; mount < 64; mount++)
			for (int era = 0; era < 8; era++)
			{
				ObjectEntry entry = NewEntry(id, id != 0x18 ? (ushort)0x1026 : (ushort)0xF1A2, true, true, true);
				byte[] bytes = entry.GetBytes();
				bytes[5] = (byte)((era << 5) | (mount & 31));
				bytes[2] = (byte)((bytes[2] & 239) | ((mount & 32) >> 1));
				entry.FromBytes(bytes);
				foreach (PropertySpec property in definition.CustomProperties)
				{
					property.SetValue(entry, property.GetValue(entry));
					if (!entry.GetBytes().SequenceEqual(bytes)) Fail("Mount/property round trip changed " + property.Name);
				}
				bool terminator;
				var rows = LevelData.ObjectFormat.ReadLayout(LevelData.ObjectFormat.WriteLayout(new List<ObjectEntry> { entry }), out terminator);
				if (!terminator || rows.Count != 1 || !rows[0].GetBytes().SequenceEqual(bytes)) Fail("Mount bits lost in layout I/O");
				if (era == 7) CheckImage(definition.GetSprite(entry), "mounted platform $" + mount.ToString("X2"));
			}
		}
	}

	static void CheckWordLayout()
	{
		foreach (ushort subtype in new ushort[] { 0, 0xFF, 0x100, 0x1234, 0x8000, 0xFFFF })
		foreach (int era in Enumerable.Range(0, 8))
		{
			ObjectEntry entry = NewEntry(0xFC, subtype, true, true, true);
			var type = entry.GetType();
			type.GetProperty("ShowPresent").SetValue(entry, (era & 2) != 0, null);
			type.GetProperty("ShowPast").SetValue(entry, (era & 1) != 0, null);
			type.GetProperty("ShowFuture").SetValue(entry, (era & 4) != 0, null);
			byte[] bytes = entry.GetBytes();
			if (bytes.Length != 8 || bytes[4] != 0xFC || bytes[5] != era << 5 || bytes[6] != subtype >> 8 || bytes[7] != (subtype & 255))
				Fail("Incorrect eight-byte word subtype / timezone encoding.");
			bool terminator;
			var rows = LevelData.ObjectFormat.ReadLayout(LevelData.ObjectFormat.WriteLayout(new List<ObjectEntry> { entry }), out terminator);
			if (!terminator || rows.Count != 1 || !rows[0].GetBytes().SequenceEqual(bytes)) Fail("Word subtype did not round trip through layout I/O.");
			PropertyDescriptor field = TypeDescriptor.GetProperties(entry)["FullSubType"];
			var context = new GridContext(entry, field);
			string text = field.Converter.ConvertToString(context, CultureInfo.InvariantCulture, field.GetValue(entry));
			field.SetValue(entry, field.Converter.ConvertFromString(context, CultureInfo.InvariantCulture, text));
			if (!entry.GetBytes().SequenceEqual(bytes)) Fail("The 16-bit subtype property grid lost data.");
		}
	}

	static int Main(string[] args)
	{
		if (args.Length == 0) { Console.Error.WriteLine("Usage: check_sonlvl_objects.exe SonLVL.ini [preview-directory]"); return 2; }
		string ini = Path.GetFullPath(args[0]);
		string previewDirectory = args.Length > 1 ? Path.GetFullPath(args[1]) : null;
		LevelData.LogEvent += lines => { lock (logs) logs.AddRange(lines); };
		LevelData.LoadGame(ini);
		foreach (string name in LevelData.Game.Levels.Keys)
		{
			try { CheckLevel(name, previewDirectory); }
			catch (Exception exception) { Fail(exception.ToString()); }
		}
		current = "Ring properties";
		try { CheckRingProperties(); }
		catch (Exception exception) { Fail(exception.ToString()); }
		Console.WriteLine("Checked " + LevelData.Game.Levels.Count + " sections with ring layouts, " + placements + " placements, " + definitions + " definitions, " + subtypes + " subtype previews and " + properties + " property round trips; " + failures + " failures.");
		return failures == 0 ? 0 : 1;
	}
}
