using System.Runtime.InteropServices;
using System.Text.Json;
using System.Windows.Interop;
using Microsoft.Win32;

namespace Knotch;

internal sealed class Preferences
{
    public bool Hover { get; set; } = true;
    public bool AllDisplays { get; set; } = true;
    public bool Island { get; set; }
    public bool Glass { get; set; } = true;
    public bool Hud { get; set; } = true;
    public bool Reduce { get; set; }
    public bool Caps { get; set; }
    public bool Battery { get; set; }
    public double Delay { get; set; } = .15;
    public double CloseDelay { get; set; } = .40;
    public double Speed { get; set; } = 1;
    public int Focus { get; set; } = 25;
    public int Rest { get; set; } = 5;
    public bool ClipboardOn { get; set; }
    public bool RememberClips { get; set; }
    public string Excluded { get; set; } = "KeePass,1Password,Bitwarden";
    public bool Shortcuts { get; set; }
    public bool AutoCheck { get; set; }
    public string WatchFolder { get; set; } = "";
    public List<string> Home { get; set; } = ["Now Playing"];
    public List<string> Tiles { get; set; } = ["Pomodoro", "Calendar", "Notes", "Clock", "File Tray", "System Stats", "Stay Awake", "Calculator"];
    public Dictionary<string, List<string>> Trays { get; set; } = new() { { "File Tray", new() } };
    public string Tray { get; set; } = "File Tray";
    public List<string> Pins { get; set; } = new();
    public string Notes { get; set; } = "";
    public List<string> Tasks { get; set; } = new();
    public string LastCheck { get; set; } = "";
}

internal static class Native
{
    [DllImport("user32.dll")] internal static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] internal static extern IntPtr GetClipboardOwner();
    [DllImport("user32.dll")] internal static extern uint GetWindowThreadProcessId(IntPtr handle, out int pid);
    [DllImport("user32.dll")] internal static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint key);
    [DllImport("user32.dll")] internal static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, nuint extra);
    [DllImport("kernel32.dll")] internal static extern uint SetThreadExecutionState(uint flags);
    [DllImport("user32.dll")] internal static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int w, int h, uint flags);
    [DllImport("user32.dll")] internal static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] internal static extern bool ShowWindow(IntPtr hwnd, int state);
    [DllImport("user32.dll")] internal static extern bool IsWindow(IntPtr hwnd);
    public static void MediaKey(byte key) { keybd_event(key, 0, 1, 0); keybd_event(key, 0, 3, 0); }
    public static void WindowsKey(byte key) { keybd_event(0x5B, 0, 0, 0); MediaKey(key); keybd_event(0x5B, 0, 2, 0); }
}

internal sealed partial class KnotchApp : Application
{
    internal readonly bool Testing;
    readonly string root;
    readonly Preferences prefs;
    readonly Playback music = new();
    readonly Output output = new();
    readonly List<Shelf> shelves = new();
    readonly Dictionary<string, Window> tools = new();
    readonly DispatcherTimer beat = new() { Interval = TimeSpan.FromMilliseconds(250) };
    readonly DispatcherTimer saveTimer = new() { Interval = TimeSpan.FromMilliseconds(400) };
    readonly Forms.NotifyIcon tray = new();
    readonly Stopwatch uptime = Stopwatch.StartNew();
    readonly Window dashboard = new();
    readonly string[] shortcutTools = ["Launcher", "Clipboard", "Shelf", "Floating Tray", "Command Center"];
    readonly int[] shortcutKeys = [0x20, 0x56, 0x4E, 0x42, 0x43];
    bool stopping, awake, resting;
    DateTime? finish;
    int ticks, held;
    IntPtr previous;
    string status = "";
    internal string Version => typeof(KnotchApp).Assembly.GetName().Version!.ToString();
    int Remaining => finish.HasValue ? Math.Max(0, (int)Math.Ceiling((finish.Value - DateTime.UtcNow).TotalSeconds)) : held;
    internal static string[] Widgets = ["Now Playing", "Calendar", "Audio", "Notes", "Pomodoro", "Camera", "Clipboard", "System Stats", "Launcher", "File Tray"];
    internal const string InstanceName = @"Local\MacKnotch.Windows";
    [STAThread]
    public static int Main(string[] args)
    {
        if (args.FirstOrDefault() == UpdateInstaller.Apply)
            return UpdateInstaller.Run(args, message => MessageBox.Show(message, "Mac Knotch"));
        var test = args.Contains("--self-test");
        if (!test)
        {
            try
            {
                if (Installation.Bootstrap(args) is int result) return result;
            }
            catch (Exception e)
            {
                MessageBox.Show("Couldn’t install or remove Mac Knotch. Quit any running copy and try again.\n" + e.Message, "Mac Knotch");
                return 1;
            }
        }
        using var single = new System.Threading.Mutex(true, InstanceName + (test ? ".Test" : ""), out bool created);
        if (!created) { System.Threading.EventWaitHandle.TryOpenExisting("Local\\MacKnotch.Show" + (test ? ".Test" : ""), out var already); already?.Set(); return 0; }
        try
        {
            var app = new KnotchApp(test);
            if (test) app.DispatcherUnhandledException += (_, e) => { Report(e.Exception.ToString()); e.Handled = true; app.stopping = true; app.Shutdown(1); };
            using var signal = new System.Threading.EventWaitHandle(false, System.Threading.EventResetMode.AutoReset, "Local\\MacKnotch.Show" + (test ? ".Test" : ""));
            var listener = System.Threading.ThreadPool.RegisterWaitForSingleObject(signal, (_, _) => app.Dispatcher.BeginInvoke(() => app.ShowMain()), null, -1, false);
            var code = app.Run(); listener.Unregister(null); return code;
        }
        catch (Exception e) when (test) { Report(e.ToString()); return 1; }
    }
    KnotchApp(bool test)
    {
        Testing = test;
        ShutdownMode = ShutdownMode.OnExplicitShutdown;
        Resources.Source = new Uri("pack://application:,,,/Theme.xaml");
        root = test ? Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString()) : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Mac Knotch");
        Directory.CreateDirectory(root);
        try { prefs = JsonSerializer.Deserialize<Preferences>(File.ReadAllText(Path.Combine(root, "library.json"))) ?? new(); }
        catch (Exception e) when (e is IOException or JsonException) { prefs = new(); }
        held = prefs.Focus * 60;
        saveTimer.Tick += (_, _) => Save();
        Startup += (_, _) => Start();
    }
    void Start()
    {
        dashboard.Title = "Mac Knotch"; dashboard.Icon = Picture("logo.png");
        dashboard.Width = 912; dashboard.Height = 708; dashboard.MinWidth = 760; dashboard.MinHeight = 550;
        dashboard.WindowStartupLocation = WindowStartupLocation.CenterScreen; dashboard.Background = Paint(Ink);
        dashboard.FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI"); dashboard.Foreground = Paint(White);
        dashboard.Closing += (_, e) => { if (!stopping) { e.Cancel = true; dashboard.Hide(); } };
        dashboard.PreviewKeyDown += (_, e) => { if (e.Key == Key.Q && Keyboard.Modifiers == ModifierKeys.Control) Quit(); };
        dashboard.SourceInitialized += (_, _) =>
        {
            var handle = new WindowInteropHelper(dashboard).Handle;
            HwndSource.FromHwnd(handle)?.AddHook(Hook);
            RegisterKeys();
        };
        music.Refresh = () => { foreach (var s in shelves) s.RefreshPlayer(); };
        output.Changed = () => { if (prefs.Hud) foreach (var s in shelves) s.ShowVolume(); };
        BuildDashboard(); MainWindow = dashboard;
        if (!Testing)
        {
            tray.Icon = System.Drawing.Icon.ExtractAssociatedIcon(Environment.ProcessPath!);
            tray.Text = "Mac Knotch"; tray.Visible = true;
            var menu = new Forms.ContextMenuStrip();
            foreach (string name in new[] { "Settings", "Shelf", "Now Playing", "Audio", "Command Center", "File Tray", "Clipboard", "Launcher", "Quit" })
                menu.Items.Add(name, null, (_, _) => { if (name == "Quit") Quit(); else Open(name); });
            tray.ContextMenuStrip = menu;
            tray.MouseClick += (_, e) => { if (e.Button == Forms.MouseButtons.Left) Open("Command Center"); };
            try { Installation.Register(); }
            catch (Exception e) { Balloon("Couldn’t register Mac Knotch in Windows", e.Message); }
            SystemEvents.DisplaySettingsChanged += DisplaysChanged;
            ReadClips(); StartWatcher();
        }
        if (!Environment.GetCommandLineArgs().Contains("--background") || Testing) dashboard.Show();
        else new WindowInteropHelper(dashboard).EnsureHandle();
        RebuildShelves();
        if (Testing) { Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(SelfTest)); return; }
        beat.Tick += (_, _) => Tick(); beat.Start(); Tick();
        var args = Environment.GetCommandLineArgs();
        if (args.Length == 3 && args[1] == UpdateInstaller.Updated && Guid.TryParseExact(args[2], "N", out var id))
        {
            Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(() => UpdateInstaller.ConfirmStartup(id)));
        }
        else if (prefs.AutoCheck) _ = CheckUpdates(true);
    }
    void Tick()
    {
        if (stopping) return;
        if (ticks++ % 3 == 0) _ = music.Poll();
        if (ticks % 2 == 0) output.Poll();
        if (prefs.ClipboardOn) ReadClipboard();
        var hwnd = Native.GetForegroundWindow();
        Native.GetWindowThreadProcessId(hwnd, out int pid);
        if (pid != Environment.ProcessId && hwnd != IntPtr.Zero) previous = hwnd;
        if (finish.HasValue && Remaining <= 0)
        {
            resting = !resting; finish = null; held = (resting ? prefs.Rest : prefs.Focus) * 60;
            Balloon(resting ? "Focus complete" : "Break complete", resting ? "Time for a break." : "Ready to focus?");
        }
        if (ticks % 4 == 0) { ReadStats(); foreach (var shelf in shelves) shelf.Activity(); }
        if (ticks % 345600 == 0 && prefs.AutoCheck) _ = CheckUpdates(true);
    }
    void ToggleTimer()
    {
        if (finish.HasValue) { held = Remaining; finish = null; }
        else finish = DateTime.UtcNow.AddSeconds(held);
        foreach (var shelf in shelves) shelf.Activity();
    }
    void ResetTimer() { finish = null; resting = false; held = prefs.Focus * 60; foreach (var shelf in shelves) shelf.Activity(); }
    void Balloon(string title, string text)
    {
        status = text;
        if (!Testing && tray.Visible) tray.ShowBalloonTip(3500, title, text, Forms.ToolTipIcon.Info);
    }
    void Dirty() { saveTimer.Stop(); saveTimer.Start(); }
    bool Save()
    {
        saveTimer.Stop(); var file = Path.Combine(root, "library.json");
        try { File.WriteAllText(file + ".tmp", JsonSerializer.Serialize(prefs)); File.Move(file + ".tmp", file, true); return true; }
        catch (Exception e) { Balloon("Couldn’t save changes", e.Message); return false; }
    }
    void RegisterKeys()
    {
        if (Testing) return;
        var handle = new WindowInteropHelper(dashboard).Handle;
        for (int i = 0; i < shortcutKeys.Length; i++)
        {
            Native.UnregisterHotKey(handle, i + 1);
            if (!stopping && prefs.Shortcuts && !Native.RegisterHotKey(handle, i + 1, 0x4003, (uint)shortcutKeys[i]))
                Balloon("Shortcut already in use", shortcutTools[i]);
        }
    }
    IntPtr Hook(IntPtr h, int msg, IntPtr w, IntPtr l, ref bool handled)
    {
        if (msg != 0x312) return IntPtr.Zero;
        int id = w.ToInt32() - 1;
        if (id >= 0 && id < shortcutTools.Length) { Open(shortcutTools[id]); handled = true; }
        return IntPtr.Zero;
    }
    void DisplaysChanged(object? sender, EventArgs e) => Dispatcher.BeginInvoke(RebuildShelves);
    void RebuildShelves()
    {
        foreach (var s in shelves) s.Close(); shelves.Clear();
        if (stopping) return;
        foreach (var screen in Forms.Screen.AllScreens.Where(m => m.Primary || prefs.AllDisplays))
        {
            var s = new Shelf(this, screen); shelves.Add(s); s.Show(); s.Place();
        }
    }
    void ShowMain() { dashboard.Show(); dashboard.WindowState = WindowState.Normal; dashboard.Activate(); }
    void Quit()
    {
        if (stopping) return;
        if (updateCancellation != null)
        {
            quitAfterCancellation = true;
            updateCancellation.Cancel();
            return;
        }
        stopping = true; beat.Stop(); RegisterKeys();
        SystemEvents.DisplaySettingsChanged -= DisplaysChanged; watcher?.Dispose();
        StopMemo(); Save(); music.Dispose(); output.Dispose(); Native.SetThreadExecutionState(0x80000000);
        tray.Visible = false; tray.Dispose();
        foreach (var s in shelves) s.Close();
        Shutdown();
    }
}
