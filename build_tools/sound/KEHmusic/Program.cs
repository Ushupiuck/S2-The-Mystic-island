using IniFile;
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;

namespace KEHmusic
{
	static class Program
	{
		const int BankSize = 0x8000;
		// Keep in sync with Music_StageCapacity in _definitions/s2.constants.asm.
		const int MusicStageSize = 0x2000;
		static string toolsDirectory;
		static string assembler;
		static string converter;

		static byte[] GetTextFileBytes(string path)
		{
			// reads a text file and outputs a string that line endings normalized to \n
			string[] lines = File.ReadAllLines(path, Encoding.Default);
			using(MemoryStream ms = new MemoryStream())
			{
				for (int i = 0; i < lines.Length; i ++)
				{
					byte[] line = Encoding.Default.GetBytes(lines[i] + '\n');
					ms.Write(line, 0, line.Length);
				}
				return ms.ToArray();
			}
		}

		static string GetFileHash(System.Security.Cryptography.HashAlgorithm hashAlgo, string path, bool isText)
		{
			byte[] fileData = isText ? GetTextFileBytes(path) : File.ReadAllBytes(path);
			byte[] hashbytes = hashAlgo.ComputeHash(fileData);
			string hashstr = string.Empty;
			foreach (byte b in hashbytes)
				hashstr += b.ToString("x2");
			return hashstr;
		}

		static string QueryUname(string argument)
		{
			using (Process process = Process.Start(new ProcessStartInfo("uname", argument)
			{
				UseShellExecute = false,
				RedirectStandardOutput = true
			}))
			{
				string result = process.StandardOutput.ReadToEnd().Trim();
				process.WaitForExit();
				if (process.ExitCode != 0)
					throw new IOException("Could not identify this platform; specify --tools-dir.");
				return result;
			}
		}

		static string FindToolsDirectory()
		{
			if (Path.DirectorySeparatorChar == '\\')
				return "build_tools/Windows-x86";
			string system = QueryUname("-s");
			string machine = QueryUname("-m");
			string architecture = machine == "aarch64" || machine == "arm64" ? "aarch64" :
				machine == "x86_64" || machine == "amd64" ? "x86_64" :
				Regex.IsMatch(machine, "^i[3-6]86$") ? "x86" : machine;
			return "build_tools/" + (system.EndsWith("BSD") ? "BSD" : system) + "-" + architecture;
		}

		static void AddDependencies(HashSet<string> files, string filename, bool assembly)
		{
			filename = Path.GetFullPath(filename);
			if (!files.Add(filename))
				return;
			if (!File.Exists(filename))
				throw new FileNotFoundException("Missing music dependency: " + filename);
			if (!assembly)
				return;
			foreach (Match include in Regex.Matches(File.ReadAllText(filename),
				"^\\s*!?(include|binclude|incbin)\\s+\"([^\"]+)\"", RegexOptions.Multiline | RegexOptions.IgnoreCase))
			{
				string path = include.Groups[2].Value.Replace('\\', '/');
				string relative = Path.Combine(Path.GetDirectoryName(filename), path);
				AddDependencies(files, File.Exists(relative) ? relative : path,
					include.Groups[1].Value.Equals("include", StringComparison.OrdinalIgnoreCase));
			}
		}

		static string BuildHash(string filename, MusicBinaryFormat format)
		{
			var files = new HashSet<string>(StringComparer.Ordinal);
			foreach (string input in new[] { filename, "_definitions/s2.macros.asm", "_definitions/_smps2asm_inc.asm", "sound/musicids.gen.asm",
				assembler, converter, Assembly.GetExecutingAssembly().Location })
				AddDependencies(files, input, Path.GetExtension(input).Equals(".asm", StringComparison.OrdinalIgnoreCase) ||
					Path.GetExtension(input).Equals(".68k", StringComparison.OrdinalIgnoreCase));
			using (var hash = System.Security.Cryptography.SHA256.Create())
			{
				var inputs = new StringBuilder(format.ToString());
				foreach (string input in files.OrderBy(p => p, StringComparer.Ordinal))
				{
					string extension = Path.GetExtension(input).ToLowerInvariant();
					inputs.Append('\n').Append(input).Append(':').Append(GetFileHash(hash, input,
						extension == ".asm" || extension == ".68k"));
				}
				return BitConverter.ToString(hash.ComputeHash(Encoding.UTF8.GetBytes(inputs.ToString()))).Replace("-", "").ToLowerInvariant();
			}
		}

		static void RunTool(string filename, string arguments, string output, string log)
		{
			var info = new ProcessStartInfo(Path.GetFullPath(filename), arguments)
			{
				UseShellExecute = false,
				CreateNoWindow = true
			};
			info.EnvironmentVariables["AS_MSGPATH"] = Path.GetFullPath(toolsDirectory);
			info.EnvironmentVariables["USEANSI"] = "n";
			using (Process process = Process.Start(info))
			{
				process.WaitForExit();
				if (File.Exists(log))
					Console.Write(File.ReadAllText(log));
				if (process.ExitCode != 0 || !File.Exists(output))
					throw new IOException(Path.GetFileName(filename) + " failed; see " + log + ".");
			}
		}

		static void Assemble(string path)
		{
			RunTool(assembler, string.Format("-xx -n -q -A -U -E {0}.log -i . -o {0}.p {0}.asm", path),
				path + ".p", path + ".log");
		}

		static byte[] AssembleSong(string filename, string directory)
		{
			string path = directory + "/music";
			using (var writer = new StreamWriter(path + ".asm", false, Encoding.ASCII))
			{
				writer.NewLine = "\r\n";
				writer.WriteLine("\tCPU 68000");
				writer.WriteLine("\tpadding off");
				writer.WriteLine("kehmusic = 1");
				writer.WriteLine("allOptimizations = 1");
				writer.WriteLine("\tinclude \"_definitions/s2.macros.asm\"");
				writer.WriteLine("\tinclude \"_definitions/_smps2asm_inc.asm\"");
				writer.WriteLine("\tinclude \"sound/musicids.gen.asm\"");
				writer.WriteLine("\tinclude \"{0}\"", filename.Replace('\\', '/'));
			}
			Assemble(path);
			RunTool(converter, string.Format("{0}.p {0}.bin", path), path + ".bin", path + ".log");
			return File.ReadAllBytes(path + ".bin");
		}

		static byte[] CompressSong(byte[] data, string directory)
		{
			string path = directory + "/music-kos";
			string raw = directory + "/music-raw.bin";
			File.WriteAllBytes(raw, data);
			using (var writer = new StreamWriter(path + ".asm", false, Encoding.ASCII))
			{
				writer.NewLine = "\r\n";
				writer.WriteLine("\tCPU Z80");
				writer.WriteLine("\torg 0");
				writer.WriteLine("\tbinclude \"{0}\"", raw);
			}
			Assemble(path);
			RunTool(converter, string.Format("-z=0,kosinskiplus,MusicCompressedSize,after {0}.p {0}.bin {0}.h", path),
				path + ".bin", path + ".log");
			byte[] compressed = File.ReadAllBytes(path + ".bin");
			if (!data.SequenceEqual(KosinskiPlus.Decode(compressed, MusicStageSize)))
				throw new InvalidDataException("Music failed its Kosinski+ round-trip check.");
			return compressed;
		}

		static bool BuildSong(string name, MusicInfo song, bool clean)
		{
			string filename = Path.Combine("sound/music", song.File);
			string extension = Path.GetExtension(filename).ToLowerInvariant();
			bool assembly = extension == ".asm" || extension == ".68k";
			if (!assembly && extension != ".bin")
				throw new InvalidDataException("Unsupported music file: " + filename);
			if (assembly && song.BinaryFormat == MusicBinaryFormat.KosinskiPlus)
				throw new InvalidDataException("BinaryFormat=KosinskiPlus requires a precompressed .bin file: " + filename);
			string hash = BuildHash(filename, song.BinaryFormat);
			if (!clean && song.BuildHash == hash && song.Size > 0 && song.Size <= MusicStageSize &&
				(song.OutputFile == null || File.Exists(Path.Combine("sound/music", song.OutputFile))))
				return false;
			Console.WriteLine("Building song \"{0}\"...", song.Title);
			// A Windows handle can keep a deleted wrapper's name unavailable after Delete returns.
			string directory = ".sound-build/music-" + Guid.NewGuid().ToString("N");
			Directory.CreateDirectory(directory);
			try
			{
				RebuildSong(name, song, filename, assembly, directory);
				song.BuildHash = hash;
			}
			catch (Exception error)
			{
				throw new IOException(error.Message + " Music build files: " + directory, error);
			}
			// A file still held open by another process must not turn a successful song into an error.
			try
			{
				Directory.Delete(directory, true);
			}
			catch (IOException) { }
			catch (UnauthorizedAccessException) { }
			return true;
		}

		static void RebuildSong(string name, MusicInfo song, string filename, bool assembly, string directory)
		{
			byte[] data = assembly ? AssembleSong(filename, directory) : File.ReadAllBytes(filename);
			song.OutputFile = null;
			song.IsCompressed = song.BinaryFormat == MusicBinaryFormat.KosinskiPlus;
			if (data.Length == 0 || data.Length > MusicStageSize)
				throw new InvalidDataException(name + " must occupy between 1 and $2000 bytes.");
			int rawSize = song.IsCompressed ? KosinskiPlus.Decode(data, MusicStageSize).Length : data.Length;
			if (song.IsCompressed && (rawSize == 0 || rawSize > MusicStageSize))
				throw new InvalidDataException(name + " decompresses beyond the MD music stage ($2000 bytes).");
			if (!song.IsCompressed)
			{
				byte[] compressed = CompressSong(data, directory);
				if (compressed.Length < data.Length)
				{
					song.OutputFile = "../generated/" + name + "_cmp.bin";
					File.WriteAllBytes(Path.Combine("sound/music", song.OutputFile), compressed);
					data = compressed;
					song.IsCompressed = true;
				}
			}
			song.Size = data.Length;
			song.UncompressedSize = rawSize;
			using (var md5 = System.Security.Cryptography.MD5.Create())
				song.MD5 = GetFileHash(md5, filename, assembly);
		}

		static List<KeyValuePair<string, byte>> WriteMusicIDs(Dictionary<string, MusicInfo> songs)
		{
			foreach (string name in songs.Keys)
				if (!Regex.IsMatch(name, "^[A-Za-z0-9_]+$"))
					throw new InvalidDataException("Invalid music ID: " + name);
			var exports = new List<KeyValuePair<string, byte>>();
			using (StreamWriter sw = new StreamWriter("sound/musicids.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				List<string> musids = new List<string>(songs.Keys) { "_End" };
				sw.WriteLine("MusID__First = 1");
				string last = "_First";
				for (int i = 0; i < musids.Count; i++)
				{
					if (i % 7 == 0)
						sw.Write("\tenum MusID_{0}=MusID_{1}", musids[i], last);
					else
						sw.Write(",MusID_{0}", musids[i]);
					if (i % 7 == 6)
					{
						sw.WriteLine();
						last = musids[i] + "+1";
					}
				}
				// Bind the full song ID and patch before assembling any consumer.
				// Only the compact ROM index lives in a score or a Z80 track.
				int count = 0;
				for (int i = 0; i < songs.Count; i++)
				{
					MusicInfo song = songs[musids[i]];
					if (string.IsNullOrWhiteSpace(song.ExportVoices))
						continue;
					var seen = new HashSet<byte>();
					// Bind to the char[] overload supported by Windows .NET Framework.
					foreach (string token in song.ExportVoices.Split(new[] { ',' }))
					{
						byte voice;
						if (!byte.TryParse(token.Trim(), out voice) || !seen.Add(voice))
							throw new InvalidDataException(musids[i] + ": invalid or repeated ExportVoices index " + token);
						if (count >= 256)
							throw new InvalidDataException("At most 256 shared FM voices fit in the ROM index.");
						if (count == 0 && musids.Count % 7 != 0)
							sw.WriteLine();
						sw.WriteLine("KeHVoice_{0:X}_{1:X} = {2}", i+1, voice, count++);
						exports.Add(new KeyValuePair<string, byte>(musids[i], voice));
					}
				}
			}
			return exports;
		}

		static byte[] ReadVoiceSource(MusicInfo song)
		{
			string file = Path.Combine("sound/music", song.OutputFile ?? song.File);
			if (song.IsCompressed)
				return KosinskiPlus.Decode(File.ReadAllBytes(file), MusicStageSize);
			if (Path.GetExtension(file).Equals(".bin", StringComparison.OrdinalIgnoreCase))
				return File.ReadAllBytes(file);
			// Small uncompressed ASM scores normally go straight into the ROM.
			string directory = ".sound-build/voices-" + Guid.NewGuid().ToString("N");
			Directory.CreateDirectory(directory);
			byte[] raw = AssembleSong(file, directory);
			Directory.Delete(directory, true);
			return raw;
		}

		static void WriteSharedVoices(Dictionary<string, MusicInfo> songs, List<KeyValuePair<string, byte>> exports)
		{
			var output = new StringBuilder("; Generated from ExportVoices in sound/music/music.ini.\r\n");
			string source = null;
			byte[] raw = null;
			foreach (var entry in exports)
			{
				if (source != entry.Key)
				{
					source = entry.Key;
					raw = ReadVoiceSource(songs[source]);
				}
				if (raw.Length < 6)
					throw new InvalidDataException(source + ": missing music header for ExportVoices.");
				int bank = raw[0] | raw[1] << 8;
				int offset = bank + entry.Value * 25;
				if (bank < 6 + raw[2] * 4 + raw[3] * 6 || offset + 25 > raw.Length)
					throw new InvalidDataException(source + ": ExportVoices requires a complete local FM patch at index " + entry.Value);
				output.Append("\tdc.b\t");
				for (int i = 0; i < 25; i++)
					output.Append(i == 0 ? "$" : ",$").Append(raw[offset+i].ToString("X2"));
				output.Append(" ; ").Append(source).Append(" $").Append(entry.Value.ToString("X2")).Append("\r\n");
			}
			File.WriteAllText("sound/generated/shared-voices.gen.asm", output.ToString(), Encoding.ASCII);
		}

		static int Main(string[] args)
		{
			try
			{
				Build(args);
				return 0;
			}
			catch (Exception error)
			{
				Console.Error.WriteLine("KEHmusic: {0}", error.Message);
				return 1;
			}
		}

		static void Build(string[] args)
		{
			bool clean = false;
			string overrideDirectory = Environment.GetEnvironmentVariable("KEH_TOOLS_DIR");
			for (int i = 0; i < args.Length; i++)
			{
				if (args[i].Equals("/clean", StringComparison.OrdinalIgnoreCase) || args[i] == "--clean")
					clean = true;
				else if (args[i] == "--tools-dir" && i + 1 < args.Length)
					overrideDirectory = args[++i];
				else if (args[i] == "--help")
				{
					Console.WriteLine("KEHmusic [/clean | --clean] [--tools-dir PATH]");
					return;
				}
				else
					throw new ArgumentException("Unknown or incomplete argument: " + args[i]);
			}
			if (!File.Exists("md-main.asm"))
				throw new FileNotFoundException("Run KEHmusic from the project directory containing md-main.asm.");
			toolsDirectory = overrideDirectory ?? FindToolsDirectory();
			bool windows = Path.DirectorySeparatorChar == '\\';
			assembler = Path.Combine(toolsDirectory, windows ? "asw.exe" : "asl");
			converter = Path.Combine(toolsDirectory, windows ? "p2bin.exe" : "p2bin");
			foreach (string tool in new[] { assembler, converter })
				if (!File.Exists(tool))
					throw new FileNotFoundException("Missing build tool: " + tool);
			Directory.CreateDirectory(".sound-build");
			Directory.CreateDirectory("sound/generated");
			if (clean)
				Console.WriteLine("Performing clean build of music data.");
			var dacs = IniSerializer.Deserialize<Dictionary<string, DACInfo>>("sound/DAC/DAC.ini");
			var samples = new List<KeyValuePair<string, int>>();
			foreach (var item in dacs.Select(a => a.Value.File).Distinct())
			{
				long size = new FileInfo(Path.Combine("sound/DAC", item)).Length;
				if (size == 0 || size > BankSize)
					throw new InvalidDataException("DAC sample must occupy between 1 and $8000 bytes: " + item);
				samples.Add(new KeyValuePair<string, int>(item, (int)size));
			}
			var sampleSizes = samples.ToDictionary(sample => sample.Key, sample => sample.Value);
			foreach (var item in dacs)
			{
				int offset = item.Value.StartOffset;
				if (offset < 0 || offset >= sampleSizes[item.Value.File])
					throw new InvalidDataException("DAC StartOffset must be inside the sample file: " + item.Key);
			}
			List<int> dacbanksizes = new List<int>() { 0 };
			List<List<string>> dacbanks = new List<List<string>> { new List<string>() };
			foreach (var item in samples.OrderByDescending(a => a.Value))
			{
				bool found = false;
				for (int bank = 0; bank < dacbanksizes.Count; bank++)
					if (dacbanksizes[bank] + item.Value <= 0x8000)
					{
						dacbanks[bank].Add(item.Key);
						dacbanksizes[bank] += item.Value;
						found = true;
						break;
					}
				if (!found)
				{
					dacbanks.Add(new List<string>() { item.Key });
					dacbanksizes.Add(item.Value);
				}
			}
			var samplenums = new Dictionary<string, string>();
			using (var layout = new StreamWriter("sound/dacbanks.gen.asm", false, Encoding.ASCII))
			{
				layout.NewLine = "\r\n";
				for (int b = 0; b < dacbanks.Count; b++)
				{
					string bankFile = string.Format("sound/generated/dac-bank-{0}.gen.asm", b + 1);
					layout.WriteLine("\tinclude \"{0}\"", bankFile);
					using (var sw = new StreamWriter(bankFile, false, Encoding.ASCII))
					{
						sw.NewLine = "\r\n";
						sw.WriteLine("SndDAC{0}_Start:\tstartBank", b + 1);
						foreach (string item in dacbanks[b])
						{
							string label = Path.GetFileNameWithoutExtension(item).Replace(' ', '_').Replace('-', '_');
							samplenums.Add(item, label);
							sw.WriteLine("SndDAC_{0}:\tBINCLUDE \"sound/DAC/{1}\"", label, item);
							sw.WriteLine("SndDAC_{0}_End:", label);
						}
						sw.WriteLine("SndDAC{0}_DataEnd:", b + 1);
						sw.WriteLine("\tSoundBankAssets DAC,{0}", b + 1);
						sw.WriteLine("\tfinishBank");
					}
				}
			}
			List<string> dacids = new List<string>(dacs.Count);
			using (StreamWriter sw = new StreamWriter("sound/dacinfo.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				sw.WriteLine("zDACMasterPlaylist:");
				sw.WriteLine();
				foreach (var item in dacs)
				{
					byte flags = 0;
					if (item.Value.Format == DACFormat.PCM)
						flags |= 1;
					if (item.Value.Priority)
						flags |= 2;

					string startOffset = item.Value.StartOffset == 0 ? "" : "," + item.Value.StartOffset;
					sw.WriteLine("\tDACSample\tSndDAC_{0},{1},{2}{3} ; {4}", samplenums[item.Value.File], item.Value.Rate, flags, startOffset, item.Key);
					dacids.Add(item.Key);
				}
			}
			using (StreamWriter sw = new StreamWriter("sound/dacids.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				string last = "$81";
				for (int i = 0; i < dacids.Count; i++)
				{
					if (i % 7 == 0)
						sw.Write("\tenum {0}={1}", dacids[i], last);
					else
						sw.Write(",{0}", dacids[i]);
					if (i % 7 == 6)
					{
						sw.WriteLine();
						last = dacids[i] + "+1";
					}
				}
			}
			var songs = IniSerializer.Deserialize<Dictionary<string, MusicInfo>>("sound/music/music.ini");
			var exports = WriteMusicIDs(songs);
			const string cacheFile = ".sound-build/music-cache.ini";
			var cache = File.Exists(cacheFile) ? IniSerializer.Deserialize<Dictionary<string, MusicBuildInfo>>(cacheFile) :
				new Dictionary<string, MusicBuildInfo>();
			bool writeini = false;
			foreach (var item in songs)
			{
				MusicBuildInfo previous;
				if (cache.TryGetValue(item.Key, out previous))
					item.Value.BuildHash = previous.Hash;
				try
				{
					writeini |= BuildSong(item.Key, item.Value, clean);
				}
				catch (Exception error)
				{
					throw new InvalidDataException(item.Key + " (" + item.Value.File + "): " + error.Message, error);
				}
				cache[item.Key] = new MusicBuildInfo { Hash = item.Value.BuildHash };
			}
			WriteSharedVoices(songs, exports);
			IniSerializer.Serialize(cache, cacheFile);
			if (writeini)
				IniSerializer.Serialize(songs, "sound/music/music.ini");
			using (var sw = new StreamWriter("sound/musicdata.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				var sources = new Dictionary<string, string>(StringComparer.Ordinal);
				foreach (var item in songs)
				{
					string source = item.Value.BinaryFormat + "|" + Path.GetFullPath(Path.Combine("sound/music", item.Value.File));
					string shared;
					if (sources.TryGetValue(source, out shared))
					{
						sw.WriteLine("Mus_{0} = Mus_{1}", item.Key, shared);
						continue;
					}
					sources.Add(source, item.Key);
					string file = item.Value.OutputFile ?? item.Value.File;
					string directive = item.Value.IsCompressed ? "MusicPacked" :
						Path.GetExtension(file).Equals(".bin", StringComparison.OrdinalIgnoreCase) ? "binclude" : "include";
					sw.WriteLine("Mus_{0}:\t{1} \"sound/music/{2}\" ; ${3:X} bytes", item.Key, directive, file, item.Value.Size);
					sw.WriteLine("\teven");
				}
			}
			using (var sw = new StreamWriter("sound/musicinfo.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				sw.WriteLine("Music_Index:");
				foreach (var item in songs)
				{
					sw.Write("\tMusicEntry\tMus_{0},${1:X},", item.Key, item.Value.UncompressedSize);
					sw.Write(item.Value.IsCompressed ? "0" : "musprop_uncompressed");
					if (item.Value.PALMode)
						sw.Write("|musprop_palmode");
					if (item.Value.ExtraLifeJingle)
						sw.Write("|musprop_1up");
					if (item.Value.NoSpeedUp)
						sw.Write("|musprop_nospeedup");
					sw.WriteLine();
				}
			}
			using (StreamWriter sw = new StreamWriter("sound/musicnames.gen.asm", false, Encoding.ASCII))
			{
				sw.NewLine = "\r\n";
				sw.WriteLine("SongNames:\toffsetTable");
				sw.WriteLine("\toffsetTableEntry.w\tMusNam_Null");
				foreach (var item in songs)
					sw.WriteLine("\toffsetTableEntry.w\tMusNam_{0}", item.Key);
				sw.WriteLine();
				sw.WriteLine("MusNam_Null:\tdc.b 0,' '");
				foreach (var item in songs)
					sw.WriteLine("MusNam_{0}:\tsongtext\t\"{1}\"", item.Key, item.Value.Title.ToUpperInvariant());
				sw.WriteLine("\teven");
			}
		}
	}

	class MusicInfo
	{
		public string Title { get; set; }
		public string Author { get; set; }
		public string File { get; set; }
		public string ExportVoices { get; set; }
		public bool PALMode { get; set; }
		public bool ExtraLifeJingle { get; set; }
		public bool NoSpeedUp { get; set; }
		public bool Reserved { get; set; }
		public int Size { get; set; }
		public int UncompressedSize { get; set; }
		public string MD5 { get; set; }
		[IniIgnore]
		public string BuildHash { get; set; }
		public string OutputFile { get; set; }
		public bool IsCompressed { get; set; }
		public MusicBinaryFormat BinaryFormat { get; set; }
	}

	enum MusicBinaryFormat { Raw, KosinskiPlus }

	class MusicBuildInfo
	{
		public string Hash { get; set; }
	}

	class DACInfo
	{
		public string File { get; set; }
		public int Rate { get; set; }
		public int StartOffset { get; set; }
		public DACFormat Format { get; set; }
		public bool Priority { get; set; }
	}

	enum DACFormat { DPCM, PCM }
}
