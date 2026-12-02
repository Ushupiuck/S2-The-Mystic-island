using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Linq;
using SonicRetro.SonLVL.API;
using SonicRetro.SonLVL.API.S2;
using ByteConverter = SonicRetro.SonLVL.API.ByteConverter;

namespace MysticIsland.RingLayouts
{
	public enum CollisionPath : ushort
	{
		Shared = 0,
		Primary = 0x4000,
		Secondary = 0x8000
	}

	public sealed class Layout : Ring
	{
		private const int Capacity = 300;

		public override Entry CreateRing()
		{
			return new RingGroup();
		}

		public override List<RingEntry> ReadLayout(byte[] rawdata, out bool startterm, out bool endterm)
		{
			startterm = false;
			endterm = false;
			var rings = new List<RingEntry>();

			for (int offset = 0; offset + 4 <= rawdata.Length;)
			{
				ushort first = ByteConverter.ToUInt16(rawdata, offset);
				ushort second = ByteConverter.ToUInt16(rawdata, offset + 2);
				offset += 4;
				if (first == 0xFFFF && second == 0 && offset == rawdata.Length)
				{
					CheckCapacity(rings);
					endterm = true;
					return rings;
				}
				if ((first & RingGroup.Group) == 0)
				{
					rings.Add(new RingGroup(RingGroup.Group, first, second));
					continue;
				}
				if (offset + 2 > rawdata.Length)
					break;
				rings.Add(new RingGroup(first, second, ByteConverter.ToUInt16(rawdata, offset)));
				offset += 2;
			}
			throw new FormatException("Ring layout needs a complete $FFFF,$0000 end record.");
		}

		public override byte[] WriteLayout(List<RingEntry> rings, bool startterm, bool endterm)
		{
			CheckCapacity(rings);
			var data = new List<byte>(rings.Count * 4 + 4);
			foreach (RingGroup ring in rings)
			{
				// SonLVL clipboard entries are always six bytes. Omit the prefix
				// on disk for a single horizontal ring.
				data.AddRange(ring.GetBytes().Skip(ring.Count == 1 && ring.Direction == Direction.Horizontal ? 2 : 0));
			}
			data.AddRange(new byte[] { 0xFF, 0xFF, 0, 0 });
			return data.ToArray();
		}

		private void CheckCapacity(List<RingEntry> rings)
		{
			if (CountRings(rings) > Capacity)
				throw new FormatException("Ring layout exceeds the " + Capacity + "-ring buffer.");
		}
	}

	[DefaultProperty("Count")]
	[Serializable]
	public sealed class RingGroup : S2RingEntry
	{
		internal const ushort Group = 0x8000;
		private const ushort Vertical = 0x0100;
		private const ushort CountMask = 7;
		private const ushort PathMask = 0xC000;

		[Category("Ring")]
		[DisplayName("Collision Path")]
		[DefaultValue(CollisionPath.Shared)]
		[Description("Shared rings can be picked up on both paths. Primary rings draw above the foreground.")]
		public CollisionPath Path { get; set; }

		public RingGroup() { }

		internal RingGroup(ushort prefix, ushort x, ushort y)
		{
			SetWords(prefix, x, y);
		}

		public override byte[] GetBytes()
		{
			Validate();
			var data = new List<byte>(6);
			data.AddRange(ByteConverter.GetBytes((ushort)(Group | (Direction == Direction.Vertical ? Vertical : 0) | (Count - 1))));
			data.AddRange(ByteConverter.GetBytes(X));
			data.AddRange(ByteConverter.GetBytes((ushort)(Y | (ushort)Path)));
			return data.ToArray();
		}

		public override void FromBytes(byte[] bytes)
		{
			if (bytes.Length != 6)
				throw new FormatException("A ring clipboard entry has three words.");
			SetWords(ByteConverter.ToUInt16(bytes, 0), ByteConverter.ToUInt16(bytes, 2),
				ByteConverter.ToUInt16(bytes, 4));
		}

		private void SetWords(ushort prefix, ushort x, ushort y)
		{
			if ((prefix & ~(Vertical | CountMask)) != Group || (y & 0x3000) != 0)
				throw new FormatException("Invalid ring group or reserved Y bits.");
			X = x;
			Y = (ushort)(y & 0x0FFF);
			Path = (CollisionPath)(y & PathMask);
			Count = (byte)((prefix & CountMask) + 1);
			Direction = (prefix & Vertical) != 0 ? Direction.Vertical : Direction.Horizontal;
			Validate();
		}

		private void Validate()
		{
			int last = (Count - 1) * 24;
			if ((Path != CollisionPath.Shared && Path != CollisionPath.Primary && Path != CollisionPath.Secondary)
				|| X + (Direction == Direction.Horizontal ? last : 0) >= 0x8000
				|| Y + (Direction == Direction.Vertical ? last : 0) >= 0x1000)
				throw new FormatException(string.Format("Invalid ring at 0x{0:X4},0x{1:X4}. Check its path and group bounds.", X, Y));
		}
	}
}
