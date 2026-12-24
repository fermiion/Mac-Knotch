using System.Threading;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Knotch;

internal sealed record UpdateFeed(Version Version, long Size, string Sha256, string Source, string Revision, string Signature)
{
    const string Repository = "https://raw.githubusercontent.com/fermiion/Mac-Knotch/";
    internal const string Manifest = Repository + "windows-dist/version.json";
    internal const string PublicKey = "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE6yyaPIyOoNovRlfDktQnXXtSNKv9AVMP0z9kZrU0juBsbsdyOclDa0+/9+KAveztFFYq14zmcRXxggbZS+3EIA==";
    // Pin the payload to its Git commit. Cached metadata can never select another build's EXE.
    internal string Download => Repository + Revision + "/Mac-Knotch.exe";
    internal byte[] Payload => Encoding.ASCII.GetBytes(FormattableString.Invariant(
        $"Mac-Knotch/win-x64/v1\n{Version}\n{Size}\n{Sha256}\n{Source}\n{Revision}\n"));

    internal static UpdateFeed Parse(string json, string publicKey = PublicKey)
    {
        static bool Hex(string? text, int count) => text?.Length == count && text.All(char.IsAsciiHexDigit);
        var info = JsonSerializer.Deserialize<UpdateFeed>(json, JsonSerializerOptions.Web);
        if (info?.Version == null || info.Version.Revision < 0 || info.Size is <= 0 or > 104857600 ||
            !Hex(info.Sha256, 64) || !Hex(info.Source, 40) || !Hex(info.Revision, 40) || string.IsNullOrEmpty(info.Signature))
            throw new InvalidDataException("Incomplete Windows update information.");
        using var key = ECDsa.Create();
        key.ImportSubjectPublicKeyInfo(Convert.FromBase64String(publicKey), out _);
        if (!key.VerifyData(info.Payload, Convert.FromBase64String(info.Signature), HashAlgorithmName.SHA256,
            DSASignatureFormat.Rfc3279DerSequence))
            throw new InvalidDataException("The Windows update signature is invalid.");
        return info;
    }

    internal void Verify(Stream file)
    {
        if (file.Length != Size || !SHA256.HashData(file).AsSpan().SequenceEqual(Convert.FromHexString(Sha256)))
            throw new InvalidDataException("The download did not match the signed update.");
    }

    internal async Task DownloadAsync(HttpClient client, string path, IProgress<int> progress, CancellationToken token)
    {
        using var response = await client.GetAsync(Download, HttpCompletionOption.ResponseHeadersRead, token).ConfigureAwait(false);
        response.EnsureSuccessStatusCode();
        if (response.Content.Headers.ContentLength is long length && length != Size)
            throw new InvalidDataException("Unexpected download size.");
        using var input = await response.Content.ReadAsStreamAsync(token).ConfigureAwait(false);
        using var output = new FileStream(path, FileMode.CreateNew, FileAccess.ReadWrite, FileShare.None, 65536, true);
        byte[] buffer = new byte[81920];
        int last = -1;
        while (true)
        {
            int count = await input.ReadAsync(buffer, token).ConfigureAwait(false);
            if (count == 0) break;
            if (output.Position + count > Size) throw new InvalidDataException("Download exceeds signed size.");
            await output.WriteAsync(buffer.AsMemory(0, count), token).ConfigureAwait(false);
            int percent = (int)(output.Position * 100 / Size);
            if (percent != last) progress.Report(last = percent);
        }
        output.Flush(true);
        output.Position = 0;
        Verify(output);
    }
}
