using System;
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Threading;

namespace WorldRace
{
    internal static class Digests
    {
        public static string Hex(byte[] value)
        {
            return BitConverter.ToString(value).Replace("-", "").ToLowerInvariant();
        }

        public static string FileHash(string file, CancellationToken token)
        {
            using (var stream = File.OpenRead(file))
            using (var hash = SHA256.Create())
            {
                var buffer = new byte[1024 * 1024];
                int n;
                while ((n = stream.Read(buffer, 0, buffer.Length)) > 0)
                {
                    token.ThrowIfCancellationRequested();
                    hash.TransformBlock(buffer, 0, n, null, 0);
                }
                hash.TransformFinalBlock(buffer, 0, 0);
                return Hex(hash.Hash);
            }
        }
    }

    internal interface ITransport
    {
        void Fetch(Package package, string path, Action<long> received, CancellationToken token);
    }

    internal class Transport : ITransport
    {
        static HttpWebRequest Request(string url, int timeout)
        {
            var request = (HttpWebRequest)WebRequest.Create(url);
            request.UserAgent = "WorldRace-Launcher/1";
            request.Timeout = timeout;
            request.ReadWriteTimeout = timeout;
            request.MaximumAutomaticRedirections = 5;
            request.AllowAutoRedirect = true;
            request.UseDefaultCredentials = false;
            request.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            return request;
        }

        public static Release Latest(CancellationToken token)
        {
            return Release.Verify(Download(Resources.Releases + "latest/download/" + Release.Manifest,
                Release.Limit, 10000, token));
        }

#if TEST
        internal static Func<string, byte[]> Sample;
#endif
        public static byte[] Download(string url, int limit, int timeout, CancellationToken token)
        {
            token.ThrowIfCancellationRequested();
#if TEST
            if (Sample != null) return Sample(url);
#endif
            var request = Request(url, timeout);
            using (token.Register(request.Abort))
            using (var response = (HttpWebResponse)request.GetResponse())
            using (var input = response.GetResponseStream())
            using (var memory = new MemoryStream())
            {
                if (response.ResponseUri.Scheme != "https" || response.ContentLength > limit)
                    throw new InvalidDataException("Unexpected release response.");
                var buffer = new byte[32768];
                int n;
                while ((n = input.Read(buffer, 0, buffer.Length)) > 0)
                {
                    token.ThrowIfCancellationRequested();
                    if (memory.Length + n > limit) throw new InvalidDataException("Update exceeds size limit.");
                    memory.Write(buffer, 0, n);
                }
                return memory.ToArray();
            }
        }

        protected virtual void Transfer(Package package, string path, long offset, Action<long> received, CancellationToken token)
        {
            var request = Request(package.Url, 45000);
            if (offset > 0) request.AddRange(offset);
            using (token.Register(request.Abort))
            using (var response = (HttpWebResponse)request.GetResponse())
            using (var input = response.GetResponseStream())
            {
                if (response.ResponseUri.Scheme != "https") throw new InvalidDataException("Insecure download.");
                if (response.StatusCode == HttpStatusCode.OK) offset = 0;
                else if (response.StatusCode != HttpStatusCode.PartialContent ||
                    response.Headers["Content-Range"] != "bytes " + offset + "-" + (package.size - 1) + "/" + package.size)
                    throw new InvalidDataException("Unexpected download range.");
                if (response.ContentLength >= 0 && response.ContentLength != package.size - offset)
                    throw new InvalidDataException("Incorrect package length.");
                using (var file = new FileStream(path, offset > 0 ? FileMode.Append : FileMode.Create,
                    FileAccess.Write, FileShare.None, 256 * 1024))
                {
                    var buffer = new byte[256 * 1024];
                    int n;
                    while ((n = input.Read(buffer, 0, buffer.Length)) > 0)
                    {
                        token.ThrowIfCancellationRequested();
                        if (file.Position + n > package.size) throw new InvalidDataException("Oversized download.");
                        file.Write(buffer, 0, n);
                        received(file.Position);
                    }
                }
            }
        }

        public void Fetch(Package package, string path, Action<long> received, CancellationToken token)
        {
            for (int attempt = 0; ; attempt++)
            {
                token.ThrowIfCancellationRequested();
                try
                {
                    long offset = File.Exists(path) ? new FileInfo(path).Length : 0;
                    if (offset > package.size) { File.Delete(path); offset = 0; }
                    received(offset);
                    if (offset < package.size) Transfer(package, path, offset, received, token);
                    if (new FileInfo(path).Length != package.size) throw new IOException("Incomplete download.");
                    if (Digests.FileHash(path, token) != package.sha)
                    {
                        File.Delete(path);
                        throw new IOException("Package checksum mismatch.");
                    }
                    return;
                }
                catch (Exception ex)
                {
                    token.ThrowIfCancellationRequested();
                    if (attempt >= 2 || !(ex is WebException || ex is IOException)) throw;
                    if (token.WaitHandle.WaitOne(1200 << attempt)) token.ThrowIfCancellationRequested();
                }
            }
        }
    }
}
