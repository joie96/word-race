using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Threading;

namespace WorldRace
{
    internal enum Phase { Verify, Download, Assemble, Switch, Launcher, Permission }
    internal delegate void Progress(Phase phase, long done, long total);

    // Every destination name is fixed in the client. Never use a path supplied by a server.
    internal static class Installation
    {
        public const string Work = ".wr-update";
        public const string Journal = "pending";
        public static readonly string[] Names = Release.Names.Concat(Release.LegacyNames)
            .Concat(new[] { Release.Manifest }).Distinct().ToArray();

        public static void CheckPath(string path)
        {
            try
            {
                if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
                    throw new IOException("A link cannot be used for an installation file.");
            }
            catch (FileNotFoundException) { }
            catch (DirectoryNotFoundException) { }
        }

        public static void CheckLocation(string root)
        {
            CheckPath(root);
            string work = Path.Combine(root, Work);
            CheckPath(work);
            foreach (var name in Names)
            {
                CheckPath(Path.Combine(root, name));
                CheckPath(Path.Combine(work, name + ".new"));
                CheckPath(Path.Combine(work, name + ".bak"));
            }
            CheckPath(Path.Combine(root, Release.Launcher));
            CheckPath(Path.Combine(work, Journal));
            CheckPath(Path.Combine(work, Journal + ".tmp"));
        }

        public static bool Pending(string root)
        {
            return File.Exists(Path.Combine(root, Work, Journal));
        }

        // Reading a healthy installation must not open it for writing or require UAC.
        public static bool Matches(string root, Release expected, CancellationToken token, Progress report)
        {
            CheckLocation(root);
            long count = 0;
            foreach (var file in expected.files)
            {
                token.ThrowIfCancellationRequested();
                report(Phase.Verify, count++, expected.files.Length);
                var path = Path.Combine(root, file.name);
                if (!File.Exists(path) || new FileInfo(path).Length != file.size ||
                    Digests.FileHash(path, token) != file.sha) return false;
            }
            return true;
        }

        public static void Recover(string root)
        {
            CheckLocation(root);
            var work = Path.Combine(root, Work);
            var journal = Path.Combine(work, Journal);
            if (!File.Exists(journal)) return;
            var files = File.ReadAllLines(journal);
            if (files.Length == 0 || files.Length > Names.Length ||
                files.Any(s => s.Length < 2 || "01".IndexOf(s[0]) < 0 || !Names.Contains(s.Substring(1))))
                throw new InvalidDataException("Invalid update journal.");
            foreach (var line in files.Reverse())
            {
                string name = line.Substring(1), old = Path.Combine(work, name + ".bak");
                string current = Path.Combine(root, name);
                if (line[0] == '1' && File.Exists(old))
                {
                    if (File.Exists(current)) File.Replace(old, current, null);
                    else File.Move(old, current);
                }
                else if (line[0] == '0' && !File.Exists(Path.Combine(work, name + ".new")))
                    File.Delete(current);
            }
            File.Delete(journal);
        }

        public static void Commit(string root, List<string> files, string retired = null)
        {
            string work = Path.Combine(root, Work);
            string journal = Path.Combine(work, Journal);
            string temp = journal + ".tmp";
            CheckLocation(root);
            CheckPath(temp);
            if (retired != null && (retired != "WorldRace.pck" || files.Contains(retired)))
                throw new InvalidDataException("Invalid retired game file.");
            if (retired != null && File.Exists(Path.Combine(root, retired))) files.Add(retired);
            if (File.Exists(journal) || files.Count == 0 || files.Any(n => !Names.Contains(n)))
                throw new InvalidDataException("Update is not ready.");
            File.Delete(temp);
            foreach (var name in files) File.Delete(Path.Combine(work, name + ".bak"));
            File.WriteAllLines(temp, files.Select(n => (File.Exists(Path.Combine(root, n)) ? "1" : "0") + n));
            File.Move(temp, journal);
            try
            {
                foreach (var name in files)
                {
                    var current = Path.Combine(root, name);
                    var staged = Path.Combine(work, name + ".new");
                    if (name == retired) File.Move(current, Path.Combine(work, name + ".bak"));
                    else if (File.Exists(current)) File.Replace(staged, current, Path.Combine(work, name + ".bak"));
                    else File.Move(staged, current);
                }
                File.Delete(journal);
            }
            catch { Recover(root); throw; }
        }

        public static void Cleanup(string root)
        {
            string work = Path.Combine(root, Work);
            if (!Directory.Exists(work) || File.Exists(Path.Combine(work, Journal))) return;
            try
            {
                foreach (var name in Names)
                {
                    File.Delete(Path.Combine(work, name + ".bak"));
                    File.Delete(Path.Combine(work, name + ".new"));
                }
                foreach (var piece in Directory.GetFiles(work, "*.wrpart"))
                    if (System.Text.RegularExpressions.Regex.IsMatch(Path.GetFileName(piece), @"\A[a-f0-9]{64}\.wrpart\z"))
                        File.Delete(piece);
                if (!Directory.EnumerateFileSystemEntries(work).Any()) Directory.Delete(work);
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }

    internal sealed class Installer
    {
        readonly string root, work;
        readonly Release next, previous;
        readonly ITransport source;
        readonly CancellationToken token;
        readonly Progress progress;
        readonly HashSet<int> downloaded = new HashSet<int>();
        readonly HashSet<string> identical = new HashSet<string>();

        sealed class LocalBlock
        {
            public string path;
            public long offset;
        }
        readonly Dictionary<string, LocalBlock> local = new Dictionary<string, LocalBlock>();

        public Installer(string folder, Release current, Release latest, ITransport transport, CancellationToken cancel, Progress report)
        {
            root = Path.GetFullPath(folder);
            work = Path.Combine(root, Installation.Work);
            next = latest;
            previous = current;
            source = transport;
            token = cancel;
            progress = report;
            if (previous != null)
            {
                foreach (var file in previous.files)
                {
                    string path = Path.Combine(root, file.name);
                    if (!File.Exists(path) || new FileInfo(path).Length != file.size) continue;
                    long offset = 0;
                    foreach (var block in file.blocks)
                    {
                        local[block.sha] = new LocalBlock { path = path, offset = offset };
                        offset += block.length;
                    }
                }
            }
        }

        IEnumerable<int> Required()
        {
            return next.files.SelectMany(f => f.blocks).Where(b => !local.ContainsKey(b.sha)).
                Select(b => b.pack).Distinct().OrderBy(i => i);
        }

        public long Estimate { get { return Required().Sum(i => next.packages[i].size); } }
        string Archive(int id) { return Path.Combine(work, next.packages[id].sha + ".wrpart"); }

        void Fetch(int id, long before, long total)
        {
            if (downloaded.Contains(id)) return;
            var package = next.packages[id];
            string archive = Archive(id);
            Installation.CheckPath(archive);
            source.Fetch(package, archive, n => progress(Phase.Download, before + n, total), token);
            downloaded.Add(id);
        }

        // An intact full-release package already is the requested file. Move it
        // after verification instead of reserving a second copy of every PCK.
        int DirectPackage(GameFile file)
        {
            var id = file.blocks[0].pack;
            var p = next.packages[id];
            return p.raw && p.name == file.name && p.size == file.size && p.sha == file.sha ? id : -1;
        }

        void CheckSpace()
        {
            var drive = new DriveInfo(Path.GetPathRoot(root));
            var required = new HashSet<int>(Required());
            long needed = next.files.Where(f => !identical.Contains(f.name) && !required.Contains(DirectPackage(f)))
                                    .Sum(f => f.size) + 32*1024*1024;
            foreach (int i in required)
            {
                var file = new FileInfo(Archive(i));
                needed += next.packages[i].size - (file.Exists ? Math.Min(file.Length, next.packages[i].size) : 0L);
            }
            if (drive.IsReady && drive.AvailableFreeSpace < needed)
                throw new IOException("Insufficient disk space for the staged update.");
        }

        static bool ReadExactly(Stream stream, byte[] buffer)
        {
            int read = 0;
            while (read < buffer.Length)
            {
                int n = stream.Read(buffer, read, buffer.Length - read);
                if (n == 0) return false;
                read += n;
            }
            return true;
        }

        byte[] Read(Block block)
        {
            var buffer = new byte[block.length];
            LocalBlock present;
            using (var sha = SHA256.Create())
            {
                if (local.TryGetValue(block.sha, out present) && File.Exists(present.path))
                {
                    using (var input = File.OpenRead(present.path))
                    {
                        input.Position = present.offset;
                        if (ReadExactly(input, buffer) && Digests.Hex(sha.ComputeHash(buffer)) == block.sha)
                            return buffer;
                    }
                }
                // A missing or corrupt local block can be repaired from its original pack.
                Fetch(block.pack, 0, next.packages[block.pack].size);
                var encoded = new byte[block.size];
                using (var input = File.OpenRead(Archive(block.pack)))
                {
                    input.Position = block.offset;
                    if (!ReadExactly(input, encoded)) throw new EndOfStreamException();
                }
                if (next.packages[block.pack].raw) buffer = encoded;
                else
                {
                    using (var input = new MemoryStream(encoded, false))
                    using (var inflate = new DeflateStream(input, CompressionMode.Decompress))
                    {
                        if (!ReadExactly(inflate, buffer) || inflate.ReadByte() != -1)
                            throw new InvalidDataException("Invalid block length.");
                    }
                }
                if (Digests.Hex(sha.ComputeHash(buffer)) != block.sha)
                    throw new InvalidDataException("Block hash mismatch.");
                return buffer;
            }
        }

        void Stage()
        {
            var changed = new List<string>();
            var ready = new Dictionary<string, int>();
            long written = 0;
            long total = next.files.Where(f => !identical.Contains(f.name)).Sum(f => f.size);
            foreach (var file in next.files)
            {
                if (identical.Contains(file.name)) continue;
                var staged = Path.Combine(work, file.name + ".new");
                File.Delete(staged);
                int id = DirectPackage(file);
                if (downloaded.Contains(id))
                {
                    ready.Add(staged, id);
                    changed.Add(file.name);
                    written += file.size;
                    progress(Phase.Assemble, written, total);
                    continue;
                }
                using (var stream = new FileStream(staged, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                using (var sha = SHA256.Create())
                {
                    foreach (var block in file.blocks)
                    {
                        token.ThrowIfCancellationRequested();
                        byte[] bytes = Read(block);
                        stream.Write(bytes, 0, bytes.Length);
                        sha.TransformBlock(bytes, 0, bytes.Length, null, 0);
                        written += bytes.Length;
                        progress(Phase.Assemble, written, total);
                    }
                    stream.Flush(true);
                    sha.TransformFinalBlock(new byte[0], 0, 0);
                    if (stream.Length != file.size || Digests.Hex(sha.Hash) != file.sha)
                        throw new InvalidDataException("Assembled file checksum mismatch.");
                }
                changed.Add(file.name);
            }
            string receipt = Path.Combine(work, Release.Manifest + ".new");
            File.Delete(receipt);
            File.WriteAllBytes(receipt, next.Signed);
            changed.Add(Release.Manifest);
            token.ThrowIfCancellationRequested();
            progress(Phase.Switch, 1, 1);
            if (previous == null) WindowsInstall.RequireAvailable(root);
            // Keep downloaded packages resumable until the last moment. No block
            // reader will need these archives once the other files are staged.
            foreach (var item in ready) File.Move(Archive(item.Value), item.Key);
            string retired = previous != null && previous.format == 1 && next.format == 3
                ? "WorldRace.pck" : null;
            Installation.Commit(root, changed, retired);
            Installation.Cleanup(root);
        }

        public void Run()
        {
            token.ThrowIfCancellationRequested();
            if (previous == null) WindowsInstall.RequireAvailable(root);
            Directory.CreateDirectory(root);
            Installation.Recover(root);
            var onDisk = Release.ReadInstalled(root);
            if ((onDisk == null && (previous != null || Installation.Names.Any(n => File.Exists(Path.Combine(root, n))))) ||
                (onDisk != null && (!onDisk.Same(previous) || (!next.IsNewer(onDisk) && !next.Same(onDisk)))))
                throw new IOException("Local files have changed or belong to an unmanaged installation.");
            Directory.CreateDirectory(work);
            for (int i = 0; i < next.files.Length; i++)
            {
                progress(Phase.Verify, i, next.files.Length);
                var file = next.files[i];
                string installed = Path.Combine(root, file.name);
                if (previous != null && previous.files.Any(f => f.name == file.name && f.sha == file.sha) &&
                    File.Exists(installed) &&
                    new FileInfo(installed).Length == file.size && Digests.FileHash(installed, token) == file.sha)
                    identical.Add(file.name);
            }
            if (identical.Count == next.files.Length && next.Same(previous)) return;
            CheckSpace();
            long done = 0, total = Estimate;
            foreach (int id in Required())
            {
                Fetch(id, done, total);
                done += next.packages[id].size;
            }
            Stage();
        }
    }
}
