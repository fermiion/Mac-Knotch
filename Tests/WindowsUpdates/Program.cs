using System.Diagnostics;
using System.Security.Cryptography;
using System.Text.Json;
using Knotch;

static void Check(bool result, string message)
{
    if (!result) throw new Exception(message);
    Console.WriteLine("PASS " + message);
}

if (args is ["--verify", var manifest, var exe])
{
    var published = UpdateFeed.Parse(File.ReadAllText(manifest));
    using var file = File.OpenRead(exe);
    published.Verify(file);
    Console.WriteLine($"Verified signed Windows {published.Version} and {file.Length} bytes");
    return 0;
}

// Only this separate test executable accepts an ephemeral key.
if (args.FirstOrDefault() == UpdateInstaller.Apply)
    return UpdateInstaller.Run(args, Console.Error.WriteLine, Environment.GetEnvironmentVariable("KNOTCH_TEST_KEY")!);

using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
string pub = Convert.ToBase64String(key.ExportSubjectPublicKeyInfo());
UpdateFeed Sign(byte[] content)
{
    var feed = new UpdateFeed(new Version(2, 4, 2, 21), content.Length,
        Convert.ToHexStringLower(SHA256.HashData(content)), new string('a', 40), new string('b', 40), "");
    return feed with { Signature = Convert.ToBase64String(key.SignData(feed.Payload,
        HashAlgorithmName.SHA256, DSASignatureFormat.Rfc3279DerSequence)) };
}

if (args is ["--handoff", var payload])
{
    if (!OperatingSystem.IsWindows() || Environment.GetEnvironmentVariable("GITHUB_ACTIONS") != "true")
        throw new Exception("Run the packaged restart test on a disposable Windows runner.");
    var id = Guid.NewGuid();
    Environment.SetEnvironmentVariable("KNOTCH_TEST_KEY", pub);
    File.Copy(payload, UpdateInstaller.Stage(id));
    var signed = Sign(File.ReadAllBytes(payload));
    await UpdateInstaller.Prepare(id, JsonSerializer.Serialize(signed, JsonSerializerOptions.Web), () => true);
    return 0; // Release the locked fixture. The real WPF build confirms startup to the helper.
}

var good = "signed test download"u8.ToArray();
var info = Sign(good);
UpdateFeed Parse(UpdateFeed f) => UpdateFeed.Parse(JsonSerializer.Serialize(f, JsonSerializerOptions.Web), pub);
Check(Parse(info).Version > new Version(2, 4, 2, 20) && Parse(info).Version <= new Version(2, 4, 2, 21), "Version comparisons");
foreach (var bad in new[] { info with { Version = new Version(2,4,2,22) }, info with { Size = 0 },
    info with { Revision = "../../other" }, info with { Source = new string('f',40) },
    info with { Sha256 = new string('0',64) }, info with { Signature = "" } })
{
    try { Parse(bad); throw new Exception("Accepted tampering"); }
    catch (InvalidDataException) { }
}
Console.WriteLine("PASS Tampered manifests rejected");
var tmp = Directory.CreateTempSubdirectory("Knotch update checks ");
try
{
    var target = Path.Combine(tmp.FullName, "My app.exe");
    var stage = target + ".tmp";
    var backup = target + ".bak";
    File.WriteAllText(target, "original");
    foreach (var bad in new[] { good[1..], new byte[good.Length], new byte[good.Length + 1] })
    {
        using var client = new HttpClient(new Fixture(bad));
        try { await info.DownloadAsync(client, stage, new Progress<int>(), default); throw new Exception("Accepted bad bytes"); }
        catch (InvalidDataException) { }
        File.Delete(stage);
    }
    Check(File.ReadAllText(target) == "original", "Truncated, oversized and modified downloads leave the app alone");
    using var http = new HttpClient(new Fixture(good));
    await info.DownloadAsync(http, stage, new Progress<int>(), default);
    try { UpdateInstaller.Replace(target, stage, backup, info, () => false); throw new Exception("Expected failure"); }
    catch (IOException) { }
    Check(File.ReadAllText(target) == "original" && !File.Exists(backup), "Failed startup rolls back");
    File.WriteAllBytes(stage, good);
    UpdateInstaller.Replace(target, stage, backup, info, () => File.ReadAllText(backup) == "original");
    Check(File.ReadAllBytes(target).SequenceEqual(good) && !File.Exists(backup) && !File.Exists(stage), "Replace at original path and clean up");
}
finally { tmp.Delete(true); }
return 0;

sealed class Fixture(byte[] data) : HttpMessageHandler
{
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token) =>
        Task.FromResult(new HttpResponseMessage { Content = new ByteArrayContent(data) });
}
