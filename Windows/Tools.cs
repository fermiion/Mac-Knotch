using System.Windows.Interop;
using System.Runtime.InteropServices;
using System.Net.NetworkInformation;

namespace Knotch;

internal sealed partial class KnotchApp
{
    void CloseTool(string name) { if (tools.TryGetValue(name, out var w)) w.Close(); }
    void Open(string name)
    {
        if (name != "Command Center") CloseTool("Command Center");
        switch (name)
        {
            case "Settings": ShowMain(); return;
            case "Shelf": case "Widgets": case "File Tray": ShelfPage(name); return;
            case "Camera": Launch("microsoft.windows.camera:"); return;
            case "Calculator": Launch("calc.exe"); return;
            case "Screenshot": Launch("ms-screenclip:"); return;
            case "Record Screen": Launch("SnippingTool.exe"); return;
            case "Emoji": Native.WindowsKey(0xBE); return;
            case "Pick Color":
                using (var dialog = new Forms.ColorDialog { FullOpen = true })
                {
                    if (dialog.ShowDialog() == Forms.DialogResult.OK)
                    {
                        string hex = $"#{dialog.Color.R:X2}{dialog.Color.G:X2}{dialog.Color.B:X2}";
                        CopyText(hex); Balloon("Color copied", hex);
                    }
                }
                return;
        }
        if (tools.TryGetValue(name, out var open))
        {
            if (name == "Command Center") open.Close();
            else { open.WindowState = WindowState.Normal; open.Activate(); }
            return;
        }
        bool cc = name == "Command Center", audio = name == "Audio";
        var win = new Window
        {
            Title = name + " · Mac Knotch",
            WindowStyle = WindowStyle.None,
            AllowsTransparency = true,
            ResizeMode = ResizeMode.NoResize,
            Topmost = true,
            ShowInTaskbar = false,
            WindowStartupLocation = WindowStartupLocation.CenterScreen,
            Background = Brushes.Transparent,
            FontFamily = dashboard.FontFamily,
            Foreground = Paint(White),
            SizeToContent = SizeToContent.Height,
            Width = name switch { "Command Center" => 344, "Audio" => 312, "Floating Tray" or "Clipboard" => 524, "Pomodoro" => 222, "Action Ring" => 315, "Calendar" => 300, _ => 392 }
        };
        FrameworkElement content = name switch
        {
            "Command Center" => CommandCenter(),
            "Audio" => AudioView().Space(28, 0, 28),
            "Now Playing" => FullPlayer(),
            "Calendar" => CalendarView(),
            "Floating Tray" => TrayView(0, null, false),
            "Clipboard" => ClipsView(false),
            "System Stats" => StatsView(),
            "Pomodoro" => TimerView(),
            "Notes" => NotesView(),
            "Tasks" => TasksView(),
            "Clock" or "Desk Clock" => ClockView(name == "Desk Clock"),
            "Breather" => Breather(),
            "Teleprompter" => PromptView(),
            "Launcher" => Launcher(),
            "Stay Awake" => Awake(),
            "Window Snap" => Snap(),
            "Action Ring" => Ring(),
            "Voice Memo" => Memo(),
            "Text Capture" => TextCapture(),
            "QR Code" => QRCode(),
            _ => throw new ArgumentException(name)
        };
        if (cc) content.Height = 363;
        var header = Line(Txt(name, 16, White, true).Space(9), Row(
            Glyph("\uE9E9", "Settings", () => ShowSection("Media & tools"), 26, 14).Space(0, 0, 6),
            Glyph("\uE711", "Close", win.Close, 26, 13, Tile)), Box(Icon(Symbol(name), 14, audio ? White : Accent(name)), Tile, 9, 6));
        header.Background = Brushes.Transparent;
        header.MouseLeftButtonDown += (_, e) => { if (e.LeftButton == MouseButtonState.Pressed) win.DragMove(); };
        var frame = Box(cc ? content : Col(header.Space(0, 0, 0, audio ? 4 : 12), content), Clear, cc ? 26 : 20, cc ? 9 : audio ? 11 : 15);
        frame.Background = Glass(!prefs.Glass); frame.BorderThickness = new Thickness(1); frame.BorderBrush = Paint("#50FFFFFF");
        win.Content = frame;
        win.KeyDown += (_, e) => { if (e.Key == Key.Escape) win.Close(); };
        win.Closed += (_, _) => { tools.Remove(name); if (name == "Voice Memo") StopMemo(); };
        if (cc)
        {
            win.WindowStartupLocation = WindowStartupLocation.Manual;
            win.Loaded += (_, _) =>
            {
                var r = Forms.Screen.FromPoint(Forms.Cursor.Position).WorkingArea;
                var dpi = VisualTreeHelper.GetDpi(win);
                Native.SetWindowPos(new WindowInteropHelper(win).Handle, new IntPtr(-1),
                    r.Right - (int)((win.ActualWidth + 12) * dpi.DpiScaleX), r.Bottom - (int)((win.ActualHeight + 12) * dpi.DpiScaleY), 0, 1, 1);
            };
            if (!Testing) win.Deactivated += (_, _) => Dispatcher.BeginInvoke(() => { if (win.IsVisible && !win.IsActive) win.Close(); });
        }
        if (name == "Floating Tray")
        {
            win.AllowDrop = true;
            win.DragOver += (_, e) => { e.Effects = DragDropEffects.Copy; e.Handled = true; };
            win.Drop += (_, e) => Accept(e.Data);
        }
        if (name == "Desk Clock")
        {
            win.SizeToContent = SizeToContent.Manual; win.WindowState = WindowState.Maximized; frame.Child.SetValue(FrameworkElement.VerticalAlignmentProperty, VerticalAlignment.Center);
        }
        tools[name] = win;
        win.Show(); if (!prefs.Reduce) Fade(frame);
    }
    FrameworkElement NotesView()
    {
        var note = Field(prefs.Notes, true); note.Height = 230;
        note.TextChanged += (_, _) => { prefs.Notes = note.Text; Dirty(); };
        return Col(note, Line(Caption("Saved on this PC"), Btn("Teleprompter", () => Open("Teleprompter"), 110)).Space(0, 9));
    }
    FrameworkElement TasksView()
    {
        var entry = Field(); var items = Col();
        void Render()
        {
            items.Children.Clear();
            foreach (var task in prefs.Tasks)
            {
                var row = Line(Txt(task, 14), Glyph("\uE73E", "Complete", () => { prefs.Tasks.Remove(task); Dirty(); Render(); }));
                items.Children.Add(row);
            }
        }
        void Add() { if (string.IsNullOrWhiteSpace(entry.Text)) return; prefs.Tasks.Add(entry.Text.Trim()); entry.Clear(); Dirty(); Render(); }
        Render(); entry.KeyDown += (_, e) => { if (e.Key == Key.Enter) Add(); };
        var list = Scroll(items); list.Height = 180;
        return Col(Line(entry, Btn("Add", Add, 58).Space(8)), list.Space(0, 10));
    }
    FrameworkElement CalendarView()
    {
        var calendar = new Calendar { SelectedDate = DateTime.Today, Background = Brushes.White, Foreground = Brushes.Black };
        var selected = Txt("", 14, Orange, true).Center();
        Watch(selected, () => selected.Text = calendar.SelectedDate?.ToString("dddd, d MMMM yyyy") ?? "");
        return Col(calendar.Center(), selected.Space(0, 9));
    }
    FrameworkElement ClockView(bool desk)
    {
        var time = Txt("", desk ? 108 : 54, White, true).Center(); var date = Txt("", desk ? 24 : 14, Soft).Center();
        var title = Txt("", 16, Orange).Center(); var panel = Col(date, time, title);
        Watch(panel, () => { time.Text = DateTime.Now.ToString("HH:mm:ss"); date.Text = DateTime.Now.ToString("dddd, MMMM d"); title.Text = music.Playing ? music.Title : ""; });
        return panel;
    }
    FrameworkElement Awake()
    {
        var toggle = Btn("", () =>
        {
            bool enable = !awake;
            if (Native.SetThreadExecutionState(enable ? 0x80000003u : 0x80000000u) != 0) awake = enable;
            else Balloon("Stay Awake", "Windows could not change the sleep setting.");
        });
        Watch(toggle, () => toggle.Content = awake ? "Allow sleep" : "Keep display awake");
        return Col(toggle, Caption("Closing this panel keeps your choice until you quit Mac Knotch."));
    }
    FrameworkElement Breather()
    {
        var circle = Box(new Grid(), "#6087D5BE", 90); var label = Txt("", 20, White, true).Center();
        var view = new Grid { Height = 189, Children = { circle, label } };
        var start = Stopwatch.StartNew();
        Watch(view, () =>
        {
            double phase = start.Elapsed.TotalSeconds % 10;
            label.Text = phase < 4 ? "Inhale" : phase < 5 ? "Hold" : "Exhale";
            double t = phase < 4 ? phase / 4 : phase < 5 ? 1 : (10 - phase) / 5;
            circle.Height = circle.Width = prefs.Reduce ? 140 : 90 + 43 * (1 - Math.Cos(t * Math.PI));
        }, 32);
        return view;
    }
    FrameworkElement PromptView()
    {
        var text = Txt(prefs.Notes.Length == 0 ? "Write your script in Notes to get started." : prefs.Notes, 26, White, true);
        text.TextWrapping = TextWrapping.Wrap;
        var reader = Scroll(text); reader.Height = 222;
        double speed = .3; bool playing = false;
        var play = Btn("Start", () => playing = !playing, 80);
        Watch(reader, () => { play.Content = playing ? "Pause" : "Start"; if (playing) { reader.ScrollToVerticalOffset(reader.VerticalOffset + speed * 3); if (reader.VerticalOffset >= reader.ScrollableHeight) playing = false; } }, 32);
        return Col(reader, Line(Bar(speed, v => speed = v, "Speed"), play, Glyph("\uE72C", "Restart", () => reader.ScrollToHome())).Space(0, 8));
    }
    FrameworkElement Launcher()
    {
        var query = Field(); var items = Col(); var scroll = Scroll(items); scroll.Height = 284;
        var all = Catalog.Where(t => t != "Launcher").Select(t => (Name: t, Action: (Action)(() => Open(t)))).ToList();
        void Show()
        {
            items.Children.Clear();
            foreach (var item in all.Where(p => p.Name.Contains(query.Text, StringComparison.OrdinalIgnoreCase)).Take(60))
            {
                var text = Txt(item.Name, 14); text.Width = 306;
                items.Children.Add(Btn(text, () => { CloseTool("Launcher"); item.Action(); }, double.NaN, 35, Clear, item.Name));
            }
        }
        Show(); query.TextChanged += (_, _) => Show();
        query.Loaded += async (_, _) =>
        {
            query.Focus(); if (Testing) return;
            var paths = await Task.Run(() =>
            {
                var found = new HashSet<string>();
                foreach (var folder in new[] { Environment.SpecialFolder.Programs, Environment.SpecialFolder.CommonPrograms })
                {
                    try { foreach (var file in Directory.EnumerateFiles(Environment.GetFolderPath(folder), "*.lnk", new EnumerationOptions { RecurseSubdirectories = true, IgnoreInaccessible = true, AttributesToSkip = FileAttributes.ReparsePoint })) found.Add(file); }
                    catch (IOException) { }
                }
                return found;
            });
            foreach (var path in paths.OrderBy(Path.GetFileNameWithoutExtension)) all.Add((Path.GetFileNameWithoutExtension(path), () => Launch(path)));
            Show();
        };
        query.KeyDown += (_, e) => { if (e.Key == Key.Enter && items.Children.Count > 0) ((Button)items.Children[0]).RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); };
        return Col(query, Caption("Search tools and Start menu apps"), scroll);
    }
    FrameworkElement Snap()
    {
        var target = previous;
        void Place(int index)
        {
            if (target == IntPtr.Zero || !Native.IsWindow(target)) { Balloon("Window Snap", "Select a window first."); return; }
            var area = Forms.Screen.FromHandle(target).WorkingArea;
            Native.ShowWindow(target, 9); int w = index == 2 ? area.Width : area.Width / 2;
            Native.SetWindowPos(target, IntPtr.Zero, area.Left + (index == 1 ? w : 0), area.Top, w, area.Height, 0x0040);
        }
        return Col(Caption("Arrange the last active window"), Cells(3, Btn("Left half", () => Place(0)), Btn("Right half", () => Place(1)), Btn("Fill", () => Place(2))));
    }
    FrameworkElement Ring()
    {
        var canvas = new Canvas { Width = 262, Height = 262 };
        for (int i = 0; i < 8; i++)
        {
            double angle = i * Math.PI / 4;
            string name = prefs.Tiles[i];
            var b = Glyph(Symbol(name), name, () => { CloseTool("Action Ring"); Open(name); }, 48, 19, Tile);
            Canvas.SetLeft(b, 107 + 98 * Math.Sin(angle)); Canvas.SetTop(b, 107 - 98 * Math.Cos(angle)); canvas.Children.Add(b);
        }
        return new Grid { Children = { canvas, Icon("\uECA5", 28, Orange) } };
    }

    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx([In, Out] ulong[] memory);
    long priorIdle, priorTotal, priorBytes, priorRead;
    string stats = "";
    void ReadStats()
    {
        if (!GetSystemTimes(out var idle, out var kernel, out var user)) return;
        long total = kernel + user;
        double cpu = priorTotal == 0 ? 0 : Math.Clamp(1d - (idle - priorIdle) / (double)Math.Max(1, total - priorTotal), 0, 1);
        priorTotal = total; priorIdle = idle;
        var mem = new ulong[8]; mem[0] = 64; GlobalMemoryStatusEx(mem);
        string disk = "", net = "";
        try
        {
            var drive = new DriveInfo(Path.GetPathRoot(root)!);
            disk = $"{drive.AvailableFreeSpace / 1073741824d:N1} GB free";
            long bytes = NetworkInterface.GetAllNetworkInterfaces().Where(n => n.OperationalStatus == OperationalStatus.Up && n.NetworkInterfaceType != NetworkInterfaceType.Loopback)
                .Select(n => n.GetIPStatistics()).Sum(s => s.BytesReceived + s.BytesSent);
            long now = uptime.ElapsedMilliseconds;
            if (priorRead > 0) net = $"{Math.Max(0, bytes - priorBytes) / 1024d * 1000 / Math.Max(1, now - priorRead):N0} KB/s";
            priorBytes = bytes; priorRead = now;
        }
        catch (Exception e) { Debug.WriteLine(e); }
        var power = Forms.SystemInformation.PowerStatus;
        stats = $"CPU      {cpu:P0}\n\nMemory      {mem[0] >> 32}%\n\nStorage      {disk}\n\nNetwork      {net}\n\nPower      {power.PowerLineStatus}";
    }
    FrameworkElement StatsView()
    {
        var text = Txt("", 15, White, true); Watch(text, () => text.Text = stats);
        return Box(text, Gray, 17, 21);
    }
}
