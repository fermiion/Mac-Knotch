using Microsoft.Win32;
using System.Runtime.InteropServices;
using System.Threading;

namespace Knotch;

// Single-file builds install for the current user. Keep the program separate
// from the library so uninstalling never removes notes, recordings or tray files.
internal static class Installation
{
    internal const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string UninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\MacKnotch";
    const string Name = "Mac Knotch";
    static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Programs", Name);
    internal static readonly string AppPath = Path.Combine(Folder, "Mac-Knotch.exe");
    static string Shortcut => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs,
        Environment.SpecialFolderOption.Create), Name + ".lnk");
    static bool Installed => string.Equals(Environment.ProcessPath, AppPath, StringComparison.OrdinalIgnoreCase);
    static Version Version => typeof(Installation).Assembly.GetName().Version!;

    // Run before acquiring the single-instance mutex. Only the installed app
    // should own it. An older download must never replace a newer installation.
    internal static int? Bootstrap(string[] args)
    {
        if (args is ["--uninstall"]) return Uninstall();
        if (Installed || File.Exists(Path.ChangeExtension(Environment.ProcessPath, ".runtimeconfig.json"))) return null;
        Directory.CreateDirectory(Folder);
        using var gate = new Mutex(false, @"Local\MacKnotch.Install");
        try { if (!gate.WaitOne(15000)) throw new IOException("Another installation is running."); }
        catch (AbandonedMutexException) { }
        try
        {
            if (!File.Exists(AppPath) || InstalledVersion() < Version)
            {
                var staging = Path.Combine(Folder, Guid.NewGuid().ToString("N") + ".tmp");
                try
                {
                    File.Copy(Environment.ProcessPath!, staging);
                    File.Move(staging, AppPath, true);
                }
                finally { UpdateInstaller.Remove(staging); }
            }
        }
        finally { gate.ReleaseMutex(); }

        var start = new ProcessStartInfo(AppPath) { UseShellExecute = false, WorkingDirectory = Folder };
        foreach (var arg in args) start.ArgumentList.Add(arg);
        using var child = Process.Start(start) ?? throw new IOException("Could not start the installed app.");
        // A portable Build 21/22 updater watches this process until the new
        // dashboard signals readiness. Forward that handshake across migration.
        if (args is [UpdateInstaller.Updated, var token] && Guid.TryParseExact(token, "N", out var id))
            return UpdateInstaller.WaitForMigration(id, child);
        return 0;
    }

    static Version InstalledVersion()
    {
        var info = FileVersionInfo.GetVersionInfo(AppPath);
        if (info.ProductName != "Mac Knotch for Windows")
            throw new IOException($"Another file already occupies {AppPath}.");
        return new Version(info.FileMajorPart, info.FileMinorPart, info.FileBuildPart, info.FilePrivatePart);
    }

    // Refresh the version and repair a missing shortcut after an in-place update.
    internal static void Register()
    {
        if (!Installed) return;
        using var key = Registry.CurrentUser.CreateSubKey(UninstallKey);
        key.SetValue("DisplayName", Name);
        key.SetValue("DisplayVersion", Version.ToString());
        key.SetValue("Publisher", "fermiion");
        key.SetValue("InstallLocation", Folder);
        key.SetValue("DisplayIcon", $"\"{AppPath}\",0");
        key.SetValue("UninstallString", $"\"{AppPath}\" --uninstall");
        key.SetValue("EstimatedSize", (int)((new FileInfo(AppPath).Length + 1023) / 1024));
        key.SetValue("NoModify", 1);
        key.SetValue("NoRepair", 1);

        using var run = Registry.CurrentUser.OpenSubKey(RunKey, writable: true);
        if (run?.GetValue(Name) is string command && command.EndsWith("\" --background", StringComparison.OrdinalIgnoreCase))
            run.SetValue(Name, $"\"{AppPath}\" --background");

        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell", true)!)!;
        try
        {
            dynamic link = shell.CreateShortcut(Shortcut);
            try
            {
                if (link.TargetPath == AppPath && link.Arguments == "" && link.WorkingDirectory == Folder) return;
                link.TargetPath = AppPath;
                link.Arguments = "";
                link.WorkingDirectory = Folder;
                link.IconLocation = AppPath + ",0";
                link.Description = "Open Mac Knotch";
                link.Save();
            }
            finally { Marshal.FinalReleaseComObject(link); }
        }
        finally { Marshal.FinalReleaseComObject(shell); }
    }

    static int Uninstall()
    {
        if (!Installed) return 1;
        if (Mutex.TryOpenExisting(KnotchApp.InstanceName, out var active))
        {
            active.Dispose();
            MessageBox.Show("Quit Mac Knotch from the notification area, then choose Uninstall again.", Name);
            return 1;
        }

        // The current image is locked until we exit. The cleanup process only
        // removes the installed copy and an empty folder, never the download.
        var cleanup = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"))
        {
            UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Environment.SystemDirectory
        };
        cleanup.Environment["KNOTCH_UNINSTALL_PID"] = Environment.ProcessId.ToString();
        cleanup.ArgumentList.Add("-NoProfile");
        cleanup.ArgumentList.Add("-NonInteractive");
        cleanup.ArgumentList.Add("-Command");
        cleanup.ArgumentList.Add("""
            $parent = Get-Process -Id $env:KNOTCH_UNINSTALL_PID -ErrorAction SilentlyContinue
            if ($parent -and !$parent.WaitForExit(15000)) { exit 1 }
            $dir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\Mac Knotch'
            $exe = Join-Path $dir 'Mac-Knotch.exe'
            Remove-Item -LiteralPath $exe -ErrorAction Stop
            try { [IO.Directory]::Delete($dir, $false) } catch {}
            """);
        using var worker = Process.Start(cleanup) ?? throw new IOException("Could not start the uninstaller.");
        File.Delete(Shortcut);
        using var run = Registry.CurrentUser.OpenSubKey(RunKey, writable: true);
        if (run?.GetValue(Name) as string == $"\"{AppPath}\" --background") run.DeleteValue(Name, false);
        Registry.CurrentUser.DeleteSubKey(UninstallKey, false);
        return 0;
    }
}
