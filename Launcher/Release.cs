using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace WorldRace
{
    internal static class Resources
    {
        public static Stream Open(string name)
        {
            return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
        }

        public static string Text(string name)
        {
            using (var reader = new StreamReader(Open(name), Encoding.UTF8)) return reader.ReadToEnd().Trim();
        }

        public static T Parse<T>(byte[] bytes)
        {
            using (var stream = new MemoryStream(bytes, false))
                return (T)new DataContractJsonSerializer(typeof(T)).ReadObject(stream);
        }

        public static readonly string Project = Text("Repository.txt");
        public static readonly string ProjectUrl = "https://github.com/" + Project;
        public static readonly string Releases = ProjectUrl + "/releases/";
        public static readonly string LauncherFeed =
            "https://raw.githubusercontent.com/" + Project + "/main/Launcher/Available.update";
        public static readonly Release Bundled = Parse<Release>(Encoding.UTF8.GetBytes(Text("Notes.json")));
    }

    [DataContract]
    internal sealed class Package
    {
        [DataMember] public string version;
        [DataMember] public string name;
        [DataMember] public string sha;
        [DataMember] public long size;
        [DataMember] public bool raw;
        public string Url { get { return Resources.Releases + "download/v" + version + "/" + name; } }
    }

    [DataContract]
    internal sealed class Block
    {
        [DataMember] public string sha;
        [DataMember] public int length;
        [DataMember] public int pack;
        [DataMember] public long offset;
        [DataMember] public int size;
    }

    [DataContract]
    internal sealed class GameFile
    {
        [DataMember] public string name;
        [DataMember] public string sha;
        [DataMember] public long size;
        [DataMember] public Block[] blocks;
    }

    [DataContract]
    internal sealed class Release
    {
        public const string Manifest = "WorldRace.update";
        public const string Launcher = "WorldRaceLauncher.exe";
        public static readonly string[] LegacyNames = { "WorldRace.exe", "WorldRace.pck", "Licenses.txt" };
        public static readonly string[] Names = {
            "WorldRace.exe", "WorldRace-Data-01.pck", "WorldRace-Data-02.pck",
            "WorldRace-Data-03.pck", "WorldRace-Data-04.pck", "Licenses.txt"
        };
        public const int Limit = 4 * 1024 * 1024;
        [DataMember] public int format;
        [DataMember] public string platform;
        [DataMember] public string version;
        [DataMember] public string[] en;
        [DataMember] public string[] de;
        [DataMember] public Package[] packages;
        [DataMember] public GameFile[] files;
        public byte[] Signed;

        static void Require(bool condition)
        {
            if (!condition) throw new InvalidDataException("Invalid World Race release structure.");
        }

        static bool Hash(string s)
        {
            return s != null && Regex.IsMatch(s, @"\A[a-f0-9]{64}\z");
        }

        static Version Number(string s)
        {
            Require(s != null && Regex.IsMatch(s, @"\A[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}\z"));
            return new Version(s);
        }

        public void Validate()
        {
            var current = Number(version);
            var expected = format == 1 ? LegacyNames : Names;
            Require((format == 1 || (format == 3 && platform == "windows-x86_64")) &&
                    packages != null && packages.Length > 0 && packages.Length <= 1024);
            foreach (var list in new[] { en, de })
                Require(list != null && list.Length > 0 && list.Length <= 3 &&
                    list.All(s => !String.IsNullOrWhiteSpace(s) && s.Length <= 75 && !s.Any(Char.IsControl)));
            foreach (var p in packages)
            {
                Require(p != null && Number(p.version) <= current && p.size > 0 && p.size < 2147483648L &&
                    Hash(p.sha) && p.name != null && (p.raw
                        ? format == 3 && Names.Contains(p.name)
                        : Regex.IsMatch(p.name, @"\AWorldRace-[0-9]{3}\.bin\z")));
            }
            Require(files != null && files.Length == expected.Length);
            for (int i = 0; i < files.Length; i++)
            {
                var file = files[i];
                Require(file != null && file.name == expected[i] && Hash(file.sha) &&
                        file.size > 0 && file.size <= 64L * 1024 * 1024 * 1024 && file.blocks != null);
                long total = 0;
                foreach (var b in file.blocks)
                {
                    Require(b != null && b.pack >= 0 && b.pack < packages.Length && Hash(b.sha));
                    Require(b.length > 0 && b.length <= 16 * 1024 * 1024 &&
                        b.size > 0 && b.size <= 17 * 1024 * 1024 && b.offset >= 0 &&
                        b.offset <= packages[b.pack].size - b.size &&
                        (!packages[b.pack].raw || b.length == b.size));
                    total += b.length;
                }
                Require(total == file.size);
            }
        }

        internal static byte[] Authenticate(byte[] envelope)
        {
            Require(envelope.Length > 0 && envelope.Length <= Limit);
            // Authenticate the exact bytes before parsing any names, URLs or offsets.
            byte[] data, signature;
            using (var reader = new StringReader(Encoding.ASCII.GetString(envelope)))
            {
                signature = Convert.FromBase64String(reader.ReadLine() ?? "");
                data = Convert.FromBase64String(reader.ReadLine() ?? "");
                Require(reader.ReadLine() == null);
            }
            var options = new CspParameters(24) { Flags = CspProviderFlags.CreateEphemeralKey };
            using (var rsa = new RSACryptoServiceProvider(options))
            {
                rsa.PersistKeyInCsp = false;
                rsa.FromXmlString(Resources.Text("UpdateKey.xml"));
                if (!rsa.VerifyData(data, "SHA256", signature))
                    throw new InvalidDataException("Update signature rejected.");
            }
            return data;
        }

        public static Release Verify(byte[] envelope)
        {
            Release release = Resources.Parse<Release>(Authenticate(envelope));
            release.Validate();
            release.Signed = envelope;
            return release;
        }

        public static Release ReadInstalled(string folder)
        {
            string path = Path.Combine(folder, Manifest);
            if (!File.Exists(path)) return null;
            Require(new FileInfo(path).Length <= Limit);
            return Verify(File.ReadAllBytes(path));
        }

        public bool IsNewer(Release other)
        {
            return other == null || Number(version) > Number(other.version);
        }

        public bool Same(Release other)
        {
            return other != null && version == other.version && files.Select(x => x.sha).SequenceEqual(other.files.Select(x => x.sha));
        }
    }
}
