using System.Diagnostics;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

namespace Knotch;

// The running EXE is locked on Windows. A temporary copy of this build waits for
// normal shutdown before replacing it. No shell, elevation or user-supplied destination.
internal static class UpdateInstaller
{
    internal const string Apply = "--apply-update";
    internal const string Updated = "--update-started";
    static string Helper(Guid id) => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Mac Knotch", "Updater", id.ToString("N") + ".exe");
    static string Signal(Guid id, string phase) => $@"Local\MacKnotch.Update.{id:N}.{phase}";
    static string Stage(string target, Guid id) => Path.Combine(Path.GetDirectoryName(target)!, $".knotch-{id:N}.tmp");
    internal static string Stage(Guid id) => Stage(Environment.ProcessPath!, id);
    internal static void Remove(string path)
    {
        try { File.Delete(path); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Debug.WriteLine(e); }
    }

    static Process Launch(string path, params string[] args)
    {
        var start = new ProcessStartInfo(path) { UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(path)! };
        foreach (string arg in args) start.ArgumentList.Add(arg);
        return Process.Start(start) ?? throw new IOException("Could not start Mac Knotch.");
    }

    // Only grant permission to install once the helper has verified the package
    // and the UI has saved the library and confirmed it is safe to restart.
    internal static async Task Prepare(Guid id, string json, Func<bool> canRestart)
    {
        string helper = Helper(id);
        using var ready = new EventWaitHandle(false, EventResetMode.ManualReset, Signal(id, "ready"));
        using var install = new EventWaitHandle(false, EventResetMode.ManualReset, Signal(id, "install"));
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(helper)!);
            await Task.Run(() => File.Copy(Environment.ProcessPath!, helper));
            using var child = Launch(helper, Apply, Environment.ProcessId.ToString(), id.ToString("N"),
                Convert.ToBase64String(Encoding.UTF8.GetBytes(json)));
            var timer = Stopwatch.StartNew();
            while (!ready.WaitOne(0))
            {
                if (child.HasExited || timer.Elapsed > TimeSpan.FromSeconds(40))
                    throw new IOException("The update helper could not prepare the restart.");
                await Task.Delay(100);
            }
            if (child.HasExited || !canRestart()) throw new IOException("Could not restart safely. Please try again.");
            install.Set();
        }
        catch { Remove(helper); throw; }
    }

    internal static int WaitForMigration(Guid id, Process child)
    {
        if (!OperatingSystem.IsWindows() || !EventWaitHandle.TryOpenExisting(Signal(id, "started"), out var started)) return 1;
        using (started)
        {
            for (int i = 0; i < 300; i++)
            {
                if (started.WaitOne(100)) return 0;
                if (child.HasExited) return 1;
            }
        }
        return 1;
    }

    internal static void ConfirmStartup(Guid id)
    {
        if (!OperatingSystem.IsWindows()) return;
        if (!EventWaitHandle.TryOpenExisting(Signal(id, "started"), out var started)) return;
        using (started) started.Set();
        _ = Task.Run(async () =>
        {
            string helper = Helper(id);
            for (int i = 0; i < 60 && File.Exists(helper); i++)
            {
                await Task.Delay(500);
                Remove(helper);
            }
        });
    }

    internal static int Run(string[] args, Action<string> warn, string publicKey = UpdateFeed.PublicKey)
    {
        if (!OperatingSystem.IsWindows() || args.Length != 4 || !int.TryParse(args[1], out int pid) || !Guid.TryParseExact(args[2], "N", out var id)
            || !string.Equals(Environment.ProcessPath, Helper(id), StringComparison.OrdinalIgnoreCase)) return 1;
        string? staged = null;
        try
        {
            using var ready = EventWaitHandle.OpenExisting(Signal(id, "ready"));
            using var install = EventWaitHandle.OpenExisting(Signal(id, "install"));
            using var parent = Process.GetProcessById(pid);
            string target = parent.MainModule!.FileName;
            var info = UpdateFeed.Parse(Encoding.UTF8.GetString(Convert.FromBase64String(args[3])), publicKey);
            if (info.Version <= typeof(UpdateInstaller).Assembly.GetName().Version!) return 1;
            using var self = File.OpenRead(Environment.ProcessPath!);
            var original = SHA256.HashData(self);
            bool SameApp()
            {
                using var current = File.OpenRead(target);
                return SHA256.HashData(current).AsSpan().SequenceEqual(original);
            }
            if (!SameApp()) return 1;
            staged = Stage(target, id);
            using (var file = File.OpenRead(staged)) info.Verify(file);
            ready.Set();
            if (!install.WaitOne(15000)) return 1;
            if (!parent.WaitForExit(30000))
            {
                warn("Mac Knotch is still running. The update was cancelled.");
                return 1;
            }
            if (!SameApp()) return 1;
            string backup = staged + ".bak";
            using var started = new EventWaitHandle(false, EventResetMode.ManualReset, Signal(id, "started"));
            try
            {
                Replace(target, staged, backup, info, () =>
                {
                    using var app = Launch(target, Updated, id.ToString("N"));
                    for (int i = 0; i < 300; i++)
                    {
                        if (started.WaitOne(100)) return true;
                        if (app.HasExited) return false;
                    }
                    // Never overwrite an app that may still be starting.
                    warn($"Startup is taking longer than expected. Your previous copy is at {backup}.");
                    return null;
                });
                return 0;
            }
            catch (Exception e)
            {
                if (File.Exists(target) && SameApp())
                {
                    using var previous = Launch(target, Updated, id.ToString("N"));
                    started.WaitOne(15000);
                    warn("The update failed. Your previous version was reopened.\n" + e.Message);
                }
                else warn($"Could not finish updating. Check the backup at {backup}.\n" + e.Message);
                return 1;
            }
        }
        catch (Exception e) { Debug.WriteLine(e); return 1; }
        finally { if (staged != null) Remove(staged); }
    }

    internal static void Replace(string target, string staged, string backup, UpdateFeed info, Func<bool?> restart)
    {
        try
        {
            using (var file = File.OpenRead(staged)) info.Verify(file);
            for (int i = 0; ; i++)
            {
                try { File.Replace(staged, target, backup); break; }
                catch (IOException) when (i < 20 && !File.Exists(backup) && File.Exists(staged)) { Thread.Sleep(150); }
            }
        }
        catch
        {
            if (!File.Exists(target) && File.Exists(backup)) File.Move(backup, target);
            throw;
        }
        try
        {
            using var installed = File.OpenRead(target);
            info.Verify(installed);
            bool? started = restart();
            if (started == null) return;
            if (started == false) throw new IOException("The new version exited during startup.");
        }
        catch
        {
            File.Move(backup, target, true);
            throw;
        }
        Remove(backup);
    }
}
