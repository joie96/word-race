using System;
using System.IO;
using System.Reflection;
using System.Runtime.Serialization;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;

namespace WorldRace
{
    // One small signed channel document on main. The game has its own independent
    // release feed. Neither feed is allowed to specify an executable path or URL.
    [DataContract]
    internal sealed class LauncherUpdate
    {
        public const int Limit = 8192;
        public const int MaxImage = 32 * 1024 * 1024;
        [DataMember] public int format;
        [DataMember] public string component;
        [DataMember] public string version;
        [DataMember] public int size;
        [DataMember] public string sha;
        public byte[] Signed;

        public static readonly Version Current = new Version(Assembly.GetExecutingAssembly().GetName().Version.ToString(3));
        public Version Number { get { return new Version(version); } }
        public string Url { get { return Resources.Releases + "download/launcher-v" + version + "/" + Release.Launcher; } }

        public static LauncherUpdate Verify(byte[] envelope)
        {
            if (envelope == null || envelope.Length > Limit) throw new InvalidDataException("Invalid launcher record.");
            var record = Resources.Parse<LauncherUpdate>(Release.Authenticate(envelope));
            Version v;
            if (record == null || record.format != 1 || record.component != "WorldRaceLauncher" ||
                record.size < 1024 || record.size > MaxImage || !Version.TryParse(record.version, out v) ||
                v.Build < 0 || v.Revision != -1 || v.ToString(3) != record.version ||
                v.Major > 65534 || v.Minor > 65534 || v.Build > 65534 ||
                record.sha == null || !Regex.IsMatch(record.sha, @"\A[a-f0-9]{64}\z"))
                throw new InvalidDataException("Invalid launcher update.");
            record.Signed = envelope;
            return record;
        }

        public static LauncherUpdate Latest(CancellationToken token)
        {
            return Verify(Transport.Download(Resources.LauncherFeed, Limit, 6000, token));
        }

        public byte[] Download(CancellationToken token)
        {
            if (Number <= Current) throw new InvalidOperationException("Launcher is already up to date.");
            var content = Transport.Download(Url, size, 30000, token);
            CheckBytes(content);
            return content;
        }

        public void CheckBytes(byte[] content)
        {
            using (var hash = SHA256.Create())
                if (content == null || content.Length != size || Digests.Hex(hash.ComputeHash(content)) != sha)
                    throw new InvalidDataException("Launcher checksum mismatch.");
        }

        public static Version ImageVersion(string path)
        {
            var name = AssemblyName.GetAssemblyName(path);
            if (!String.Equals(name.Name, "WorldRaceLauncher", StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Unexpected launcher executable.");
            return new Version(name.Version.ToString(3));
        }

        public static void Restore(string path)
        {
            string backup = path + ".wrprevious";
            Installation.CheckPath(path);
            Installation.CheckPath(backup);
            if (File.Exists(backup))
            {
                ImageVersion(backup);
                if (File.Exists(path)) File.Replace(backup, path, null);
                else File.Move(backup, path);
            }
        }

        public static void RetireBackup(string path)
        {
            string backup = path + ".wrprevious";
            if (!File.Exists(backup)) return;
            Installation.CheckPath(backup);
            if (ImageVersion(backup) < ImageVersion(path)) File.Delete(backup);
        }

        // The replacement and the backup stay on the same volume. No downloaded
        // code runs in the machine maintenance process.
        public void Install(string path, byte[] content)
        {
            CheckBytes(content);
            Installation.CheckPath(path);
            string backup = path + ".wrprevious";
            Installation.CheckPath(backup);
            if (Number <= ImageVersion(path)) throw new InvalidDataException("Launcher version must increase.");
            RetireBackup(path);
            if (File.Exists(backup)) throw new IOException("Previous launcher backup is still in use.");
            string staged = path + "." + Guid.NewGuid().ToString("N") + ".new";
            try
            {
                using (var output = new FileStream(staged, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    output.Write(content, 0, content.Length);
                    output.Flush(true);
                }
                if (Digests.FileHash(staged, CancellationToken.None) != sha || ImageVersion(staged) != Number)
                    throw new InvalidDataException("Incorrect launcher image or version.");
                try
                {
                    File.Replace(staged, path, backup);
                    if (Digests.FileHash(path, CancellationToken.None) != sha)
                        throw new InvalidDataException("Cannot verify installed launcher.");
                }
                catch
                {
                    if (File.Exists(backup)) Restore(path);
                    throw;
                }
            }
            finally { if (File.Exists(staged)) File.Delete(staged); }
        }
    }
}
