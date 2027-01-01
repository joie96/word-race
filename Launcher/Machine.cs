using Microsoft.Win32.SafeHandles;
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text;
using System.Threading;

namespace WorldRace
{
    internal enum Maintenance { Game, Recover, Launcher, Register, Uninstall }

    // Only the maintenance process is elevated. It resolves the destination from
    // Windows itself, never from a path in a command line or in an update file.
    internal static class Machine
    {
        const string Prefix = "WorldRace-";
        const string Switch = "--machine";
        enum Reply : byte { Report, Done, Cancelled, Failed, Switched }

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetNamedPipeClientProcessId(SafePipeHandle handle, out uint pid);

        public static string ProgramFolder(bool x86)
        {
            string parent = Environment.GetFolderPath(x86 ? Environment.SpecialFolder.ProgramFilesX86 :
                Environment.SpecialFolder.ProgramFiles);
            if (String.IsNullOrEmpty(parent)) return null;
            return Path.Combine(parent, "World Race");
        }

        public static bool Same(string a, string b)
        {
            return !String.IsNullOrEmpty(a) && !String.IsNullOrEmpty(b) &&
                String.Equals(Path.GetFullPath(a).TrimEnd('\\'), Path.GetFullPath(b).TrimEnd('\\'),
                    StringComparison.OrdinalIgnoreCase);
        }

        public static bool Protected(string folder)
        {
            return Same(folder, ProgramFolder(false)) || Same(folder, ProgramFolder(true));
        }

        public static string Target(string parent)
        {
            string path = Path.GetFullPath(parent).TrimEnd('\\');
            // Explorer normally resolves localized names itself.
            string common = ProgramFolder(false);
            if (common != null && Same(path, Path.Combine(Path.GetPathRoot(common), "Programme")))
                return common;
            if (String.Equals(Path.GetFileName(path), "World Race", StringComparison.OrdinalIgnoreCase))
                return path;
            return Path.Combine(path + "\\", "World Race");
        }

        public static bool Admin()
        {
            using (var identity = WindowsIdentity.GetCurrent())
                return new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator);
        }

        static string Scope(string folder)
        {
            if (Same(folder, ProgramFolder(false))) return "64";
            if (Same(folder, ProgramFolder(true))) return "86";
            throw new InvalidOperationException("Choose Program Files for an all-users installation.");
        }

        public static ProcessStartInfo Command(string folder, Maintenance action, string id)
        {
            return new ProcessStartInfo(Assembly.GetExecutingAssembly().Location,
                Switch + " " + Scope(folder) + " " + action + " " + id)
            {
                UseShellExecute = true, Verb = "runas", WorkingDirectory = Environment.SystemDirectory,
                WindowStyle = ProcessWindowStyle.Hidden
            };
        }

        static byte[] Read(BinaryReader reader, int limit)
        {
            int length = reader.ReadInt32();
            if (length < 0 || length > limit) throw new InvalidDataException("Invalid maintenance request.");
            byte[] data = reader.ReadBytes(length);
            if (data.Length != length) throw new EndOfStreamException();
            return data;
        }

        static void Write(BinaryWriter writer, byte[] data)
        {
            writer.Write(data == null ? 0 : data.Length);
            if (data != null) writer.Write(data);
        }

        static PipeSecurity LocalAccess()
        {
            var acl = new PipeSecurity();
            acl.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.NetworkSid, null),
                PipeAccessRights.FullControl, AccessControlType.Deny));
            using (var user = WindowsIdentity.GetCurrent())
                acl.AddAccessRule(new PipeAccessRule(user.User, PipeAccessRights.FullControl, AccessControlType.Allow));
            acl.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.BuiltinAdministratorsSid, null),
                PipeAccessRights.FullControl, AccessControlType.Allow));
            return acl;
        }

        public static void Invoke(string folder, Maintenance action, byte[] ticket, byte[] content,
            CancellationToken token, Progress report, Action restart = null)
        {
#if TEST
            throw new InvalidOperationException("Tests must not open UAC.");
#else
            string id = Guid.NewGuid().ToString("N");
            var command = Command(folder, action, id);
            Exchange(command, id, ticket, content, token, report, restart);
#endif
        }

        internal static void Exchange(ProcessStartInfo command, string id, byte[] ticket, byte[] content,
            CancellationToken token, Progress report, Action restart)
        {
            token.ThrowIfCancellationRequested();
            report(Phase.Permission, 0, 0);
            using (var server = new NamedPipeServerStream(Prefix + id, PipeDirection.InOut, 1,
                PipeTransmissionMode.Byte, PipeOptions.Asynchronous, 65536, 65536, LocalAccess()))
            {
                var ready = server.BeginWaitForConnection(null, null);
                Process worker;
                try { worker = Process.Start(command); }
                catch (Win32Exception ex)
                {
                    if (ex.NativeErrorCode == 1223) throw new OperationCanceledException();
                    throw;
                }
                if (worker == null) throw new IOException("Windows did not start the installer.");
                using (worker)
                {
                    var clock = Stopwatch.StartNew();
                    while (!ready.AsyncWaitHandle.WaitOne(100))
                    {
                        token.ThrowIfCancellationRequested();
                        if (worker.HasExited || clock.ElapsedMilliseconds > 30000)
                            throw new IOException("Could not connect to Windows setup.");
                    }
                    server.EndWaitForConnection(ready);
                    uint pid;
                    if (!GetNamedPipeClientProcessId(server.SafePipeHandle, out pid) || pid != worker.Id)
                        throw new IOException("Unexpected setup process.");
                    using (var reader = new BinaryReader(server, Encoding.UTF8, true))
                    using (var writer = new BinaryWriter(server, Encoding.UTF8, true))
                    {
                        Write(writer, ticket);
                        Write(writer, content);
                        writer.Flush();
                        using (token.Register(() =>
                        {
                            try { server.WriteByte(0); }
                            catch (IOException) { }
                            catch (InvalidOperationException) { }
                        }))
                        {
                            while (true)
                            {
                                switch ((Reply)reader.ReadByte())
                                {
                                    case Reply.Report:
                                        report((Phase)reader.ReadByte(), reader.ReadInt64(), reader.ReadInt64());
                                        break;
                                    case Reply.Switched:
                                        if (restart == null) throw new InvalidDataException();
                                        restart();
                                        writer.Write((byte)1);
                                        writer.Flush();
                                        break;
                                    case Reply.Done: return;
                                    case Reply.Cancelled: throw new OperationCanceledException();
                                    case Reply.Failed: throw new IOException(reader.ReadString());
                                    default: throw new InvalidDataException("Unknown setup status.");
                                }
                            }
                        }
                    }
                }
            }
        }

        public static int Run(string[] args)
        {
            Guid id;
            Maintenance action;
            if (args.Length != 4 || args[0] != Switch || (args[1] != "64" && args[1] != "86") ||
                !Enum.TryParse(args[2], out action) || action.ToString() != args[2] ||
                !Enum.IsDefined(typeof(Maintenance), action) || !Guid.TryParseExact(args[3], "N", out id) ||
                !Admin()) return 2;
            string root = ProgramFolder(args[1] == "86");
            if (root == null) return 2;
            return Worker(id.ToString("N"), root, action, new Transport(), Assembly.GetExecutingAssembly().Location);
        }

        // Authenticate the running image before installing anything. Reuse
        // the signed bytes at commit, including on an older installation.
        internal static Action PrepareLauncher(string target, string image, byte[] signed)
        {
            if (!WindowsInstall.NeedsLauncher(target)) return delegate { };
            var proof = LauncherUpdate.Verify(signed);
            if (proof.Number != LauncherUpdate.ImageVersion(image) || proof.Number < WindowsInstall.MenuVersion)
                throw new InvalidDataException("Unexpected setup version.");
            var bootstrap = File.ReadAllBytes(image);
            proof.CheckBytes(bootstrap);
            return delegate
            {
                Installation.CheckPath(target);
                if (File.Exists(target))
                {
                    proof.Install(target, bootstrap);
                    LauncherUpdate.RetireBackup(target);
                    return;
                }
                string temp = target + "." + Guid.NewGuid().ToString("N") + ".new";
                try
                {
                    using (var output = new FileStream(temp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        output.Write(bootstrap, 0, bootstrap.Length);
                        output.Flush(true);
                    }
                    File.Move(temp, target);
                }
                finally { if (File.Exists(temp)) File.Delete(temp); }
            };
        }

        // The helper never starts a game, requests credentials or accepts a
        // command to execute. The only possible output names are fixed in code.
        internal static int Worker(string id, string root, Maintenance action, ITransport transport, string image)
        {
            try
            {
                using (var channel = new NamedPipeClientStream(".", Prefix + id, PipeDirection.InOut,
                    PipeOptions.Asynchronous, TokenImpersonationLevel.Identification))
                {
                    channel.Connect(15000);
                    using (var reader = new BinaryReader(channel, Encoding.UTF8, true))
                    using (var writer = new BinaryWriter(channel, Encoding.UTF8, true))
                    using (var stop = new CancellationTokenSource())
                    {
                        try
                        {
                            byte[] ticket = Read(reader, Release.Limit);
                            byte[] content = Read(reader, action == Maintenance.Launcher ?
                                LauncherUpdate.MaxImage : LauncherUpdate.Limit);
                            var clock = Stopwatch.StartNew();
                            Progress report = (stage, done, total) =>
                            {
                                if (done != total && done != 0 && clock.ElapsedMilliseconds < 100) return;
                                clock.Restart();
                                writer.Write((byte)Reply.Report);
                                writer.Write((byte)stage);
                                writer.Write(done);
                                writer.Write(total);
                                writer.Flush();
                            };
                            // EOF also cancels a download if the launcher goes away.
                            var response = new byte[1];
                            var ack = channel.ReadAsync(response, 0, 1);
                            ack.ContinueWith(t =>
                            {
                                if (t.Status != System.Threading.Tasks.TaskStatus.RanToCompletion ||
                                    t.Result != 1 || response[0] != 1)
                                    try { stop.Cancel(); } catch (ObjectDisposedException) { }
                            });
#if TEST
                            Installation.CheckLocation(root);
#else
                            ValidateDirectory(root);
#endif
                            string launcher = Path.Combine(root, Release.Launcher);
                            if (action == Maintenance.Launcher)
                            {
                                var update = LauncherUpdate.Verify(ticket);
                                if (update.Number <= LauncherUpdate.Current || !Same(image, launcher))
                                    throw new InvalidDataException("This launcher cannot be upgraded.");
                                report(Phase.Switch, 1, 1);
                                update.Install(launcher, content);
                                try
                                {
                                    writer.Write((byte)Reply.Switched);
                                    writer.Flush();
                                    if (!ack.Wait(15000) || ack.Result != 1 || response[0] != 1)
                                        throw new IOException("Launcher restart failed.");
                                }
                                catch { LauncherUpdate.Restore(launcher); throw; }
                                try { LauncherUpdate.RetireBackup(launcher); } catch (IOException) { }
                                catch (UnauthorizedAccessException) { }
                            }
                            else if (action == Maintenance.Recover)
                            {
                                if (Installation.Pending(root)) Installation.Recover(root);
                            }
                            else if (action == Maintenance.Register || action == Maintenance.Uninstall)
                            {
                                if (ticket.Length != 0 || (action == Maintenance.Uninstall && content.Length != 0))
                                    throw new InvalidDataException("Unexpected maintenance data.");
                                stop.Token.ThrowIfCancellationRequested();
                                report(Phase.Switch, 1, 1);
                                if (action == Maintenance.Register)
                                {
                                    var app = new WindowsInstall(root);
                                    app.CheckGame();
                                    PrepareLauncher(launcher, image, content)();
                                    app.Register();
                                }
                                else Removal.Game(root);
                            }
                            else if (action == Maintenance.Game)
                            {
                                var next = Release.Verify(ticket);
                                var bootstrap = PrepareLauncher(launcher, image, content);
                                if (Removal.Playing())
                                    throw new IOException("Close World Race first.");
                                Installation.Recover(root);
                                var previous = Release.ReadInstalled(root);
                                if (previous == null && Directory.Exists(root) &&
                                    Directory.EnumerateFileSystemEntries(root).Any(p =>
                                        !Same(p, launcher) && !Same(p, Path.Combine(root, Installation.Work))))
                                    throw new IOException("Choose an empty installation folder.");
                                new Installer(root, previous, next, transport, stop.Token, report).Run();
                                bootstrap();
                                new WindowsInstall(root).Register();
                                // A protected backup can stay locked until both old
                                // processes exit. Reclaim it on the next maintenance.
                                try { LauncherUpdate.RetireBackup(launcher); } catch (IOException) { }
                                catch (UnauthorizedAccessException) { }
                                catch (BadImageFormatException) { }
                            }
                            else throw new InvalidDataException("Unknown setup action.");
                            writer.Write((byte)Reply.Done);
                            writer.Flush();
                            return 0;
                        }
                        catch (OperationCanceledException) { writer.Write((byte)Reply.Cancelled); }
                        catch (Exception ex) { writer.Write((byte)Reply.Failed); writer.Write(ex.Message); }
                        return 1;
                    }
                }
            }
            catch { return 2; }
        }

        internal static void ValidateDirectory(string root)
        {
            Installation.CheckPath(Path.GetDirectoryName(root));
            Installation.CheckLocation(root);
            // Do not elevate writes through a pre-existing, user-writable setup
            // directory. Newly created folders inherit Program Files permissions.
            foreach (var dir in new[] { root, Path.Combine(root, Installation.Work) })
            {
                if (!Directory.Exists(dir)) continue;
                var acl = Directory.GetAccessControl(dir);
                foreach (FileSystemAccessRule rule in acl.GetAccessRules(true, true, typeof(SecurityIdentifier)))
                {
                    if (rule.AccessControlType != AccessControlType.Allow ||
                        (rule.PropagationFlags & PropagationFlags.InheritOnly) != 0) continue;
                    var sid = (SecurityIdentifier)rule.IdentityReference;
                    // The Windows servicing identity (TrustedInstaller) also owns system files.
                    if (sid.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid) ||
                        sid.IsWellKnown(WellKnownSidType.LocalSystemSid) ||
                        sid.Value == "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464") continue;
                    const FileSystemRights modify = FileSystemRights.Write | FileSystemRights.Delete |
                        FileSystemRights.DeleteSubdirectoriesAndFiles | FileSystemRights.TakeOwnership |
                        FileSystemRights.ChangePermissions;
                    if ((rule.FileSystemRights & modify) != 0)
                        throw new IOException("Choose a protected Program Files directory.");
                }
            }
        }
    }
}
