using Microsoft.Win32;

namespace Knotch;

internal sealed partial class KnotchApp
{
    static readonly string[] sections = ["Live Activities", "General", "Home widgets", "Command Center", "File Tray", "Clipboard", "Media & tools", "Shortcuts"];
    string section = "Live Activities";
    void ShowSection(string name) { section = name; BuildDashboard(); ShowMain(); }
    void BuildDashboard()
    {
        var sidebar = Col();
        var logo = new Image { Source = Picture("logo.png"), Width = 42, Height = 42 };
        sidebar.Children.Add(Row(logo, Col(Txt("Mac Knotch", 18, White, true), Txt($"Windows · {Version}", 11, Soft)).Space(8)).Space(7, 8, 0, 28));
        foreach (var name in sections)
        {
            bool selected = section == name;
            var label = Row(Icon(Symbol(name), 15, selected ? Orange : Soft).Space(0, 0, 12), Txt(name, 14, White, selected));
            label.Width = 157;
            sidebar.Children.Add(Btn(label, () => ShowSection(name), double.NaN, 39, selected ? Tile : Clear, name).Space(0, 1, 0, 1));
        }
        var bottom = Col(Btn("Open shelf", () => Open("Shelf")), Btn("Quit Mac Knotch", Quit, double.NaN, 38, Clear).Space(0, 6));
        bottom.VerticalAlignment = VerticalAlignment.Bottom;
        var nav = Box(new Grid { Children = { sidebar, bottom } }, "#303033", 23, 10).Space(12, 12, 12, 12); nav.Width = 208;
        var heading = Line(Txt(section, 25, White, true), Btn("Test notch", () => Open("Shelf"), 108, 32, "#343437"));
        var content = section switch
        {
            "General" => General(),
            "Home widgets" => Customize(false),
            "Command Center" => Customize(true),
            "File Tray" => TraySettings(),
            "Clipboard" => ClipSettings(),
            "Media & tools" => ToolList(),
            "Shortcuts" => Shortcuts(),
            _ => Live()
        };
        var page = Col(heading.Space(0, 0, 0, 18), content).Space(14, 24, 28, 24);
        if (!prefs.Reduce) Fade(page);
        dashboard.Content = Box(Line(Scroll(page), null, nav), Ink, 0);
    }
    FrameworkElement Live()
    {
        var heading = Txt("", 21, White, true).Center();
        var sub = Txt("", 13, White, true).Center().Space(0, 8);
        var banner = Box(Col(heading, sub), Gray, 21);
        banner.Child.SetValue(FrameworkElement.VerticalAlignmentProperty, VerticalAlignment.Center);
        banner.Height = 136;
        bool? active = null;
        Watch(banner, () =>
        {
            bool live = music.Playing;
            if (active == live) return;
            active = live;
            banner.Background = new ImageBrush(Picture(live ? "live.png" : "idle.png")) { Stretch = Stretch.UniformToFill };
            heading.Text = live ? "Now playing" : "Your music, up top";
            sub.Text = live ? "Open the shelf for playback controls." : "Play a song to see controls in the notch.";
        });
        var timer = Box(TimerView(), Gray, 19, 13).Space(10); timer.Width = 175;
        var player = Box(PlayerView(() => Open("Now Playing")), Gray, 19, 13);
        var row = Cells(5);
        foreach (string tool in new[] { "File Tray", "Clipboard", "Launcher", "Notes", "Command Center" })
        {
            row.Children.Add(Btn(Col(Icon(Symbol(tool), 18), Txt(tool == "Command Center" ? "Controls" : tool, 11).Center().Space(0, 7)), () => Open(tool), double.NaN, 57, Clear, tool));
        }
        return Col(banner, Line(player, timer).Space(0, 14, 0, 14),
            Box(Col(Line(Txt("Follow Windows playback", 14, White, true), Btn("Reconnect", music.Follow, 104)),
            Toggle("Show volume changes", prefs.Hud, v => prefs.Hud = v),
            Toggle("Show battery level", prefs.Battery, v => prefs.Battery = v)), Gray, 18, 14), Box(row, "#343436", 20, 2).Space(0, 15));
    }
    FrameworkElement Toggle(string label, bool value, Action<bool> changed)
    {
        var dot = new System.Windows.Shapes.Ellipse { Width = 17, Height = 17, Fill = Brushes.White };
        var track = Box(dot, Tile, 12, 2); track.Width = 40;
        void Update() { track.Background = Paint(value ? Orange : "#59595C"); dot.HorizontalAlignment = value ? HorizontalAlignment.Right : HorizontalAlignment.Left; }
        Update();
        return Line(Txt(label, 14), Btn(track, () => { value = !value; Update(); changed(value); Dirty(); }, 54, 37, Clear, label));
    }
    FrameworkElement Range(string name, double start, double low, double high, Action<double> set, string unit = "", int decimals = 2)
    {
        var value = Txt(start + unit, 13, Soft); value.Width = 65;
        var title = Txt(name, 14); title.Width = 156;
        return Line(Bar((start - low) / (high - low), v =>
        {
            double n = Math.Round(low + v * (high - low), decimals); set(n); value.Text = n + unit; Dirty();
        }, name), value.Space(14), title).Space(0, 5, 0, 5);
    }
    FrameworkElement General()
    {
        var last = Caption("");
        var check = Btn("Check for Updates", () => _ = CheckUpdates(false), 152, 34, "#573E2A");
        Watch(last, () =>
        {
            check.IsEnabled = updateCancellation == null;
            last.Text = updateStatus ?? "Last successful check · " + (prefs.LastCheck == "" ? "Never" : prefs.LastCheck);
        });
        const string run = Installation.RunKey;
        bool login = false;
        if (!Testing) { using var key = Registry.CurrentUser.OpenSubKey(run); login = key?.GetValue("Mac Knotch") != null; }
        var pages = Cells(4);
        void DrawPages()
        {
            pages.Children.Clear();
            foreach (var page in Preferences.Pages)
                pages.Children.Add(Btn(page == "Shelf" ? "Home" : page, () =>
                {
                    prefs.StartPage = page; Dirty(); DrawPages();
                }, double.NaN, 32, prefs.StartPage == page ? "#654124" : Gray).Space(2));
        }
        DrawPages();
        return Col(Line(Txt("Software updates", 16, White, true), check),
            Toggle("Check daily for updates", prefs.AutoCheck, v => prefs.AutoCheck = v), last,
            Caption("START PAGE"), pages, Caption("TOP OF SCREEN"), Toggle("Floating island", prefs.Island, v => { prefs.Island = v; RebuildShelves(); }),
            Toggle("Show on every display", prefs.AllDisplays, v => { prefs.AllDisplays = v; RebuildShelves(); }),
            Toggle("Open on hover", prefs.Hover, v => prefs.Hover = v),
            Range("Hover delay", prefs.Delay, 0, 1, v => prefs.Delay = v, "s"), Range("Close delay", prefs.CloseDelay, .1, 2, v => prefs.CloseDelay = v, "s"),
            Toggle("Show Caps Lock when enabled", prefs.Caps, v => prefs.Caps = v),
            Caption("MOTION"), Range("Animation speed", prefs.Speed, .5, 2, v => prefs.Speed = v, "×"),
            Toggle("Glass effects", prefs.Glass, v => { prefs.Glass = v; RebuildShelves(); }),
            Toggle("Reduce motion", prefs.Reduce, v => prefs.Reduce = v),
            Toggle("Start in the background at sign-in", login, v =>
            {
                if (Testing) return;
                try
                {
                    using var key = Registry.CurrentUser.CreateSubKey(run);
                    if (v) key.SetValue("Mac Knotch", "\"" + Environment.ProcessPath + "\" --background"); else key.DeleteValue("Mac Knotch", false);
                }
                catch (Exception e) { Balloon("Startup unavailable", e.Message); BuildDashboard(); }
            }));
    }
    static string[] Catalog => Symbols.Keys.Except(sections.Where(x => x != "File Tray" && x != "Clipboard")).Except(["Settings", "Shelf", "Widgets"]).ToArray();
    FrameworkElement Customize(bool center)
    {
        var items = center ? prefs.Tiles : prefs.Home;
        var grid = Cells(center ? 4 : 2);
        var choices = Cells(3); int selected = 0;
        void Changed()
        {
            Dirty(); Draw();
            if (center) { CloseTool("Command Center"); CloseTool("Action Ring"); }
            else foreach (var shelf in shelves) shelf.RefreshHome();
        }
        void Move(int delta)
        {
            int target = selected + delta;
            if (target < 0 || target >= items.Count) return;
            (items[selected], items[target]) = (items[target], items[selected]);
            selected = target; Changed();
        }
        void Preset(bool work)
        {
            var defaults = new Preferences();
            items.Clear();
            if (center) items.AddRange(work ? new[] { "Notes", "Tasks", "Pomodoro", "Clipboard", "Launcher", "Audio", "Window Snap", "Stay Awake" } : defaults.Tiles);
            else items.AddRange(work ? new[] { "Now Playing", "Pomodoro", "Notes" } : defaults.Home);
            selected = 0; Changed();
        }
        Button left = null!, right = null!;
        left = Btn("Move left", () => Move(-1));
        right = Btn("Move right", () => Move(1));
        void Draw()
        {
            left.IsEnabled = selected > 0;
            right.IsEnabled = selected + 1 < items.Count;
            grid.Children.Clear(); choices.Children.Clear();
            for (int i = 0; i < items.Count; i++)
            {
                int slot = i; string name = items[i];
                var label = Col(Icon(Symbol(name), 20, Accent(name)), Txt(name, 12, White, true).Center().Space(0, 5));
                grid.Children.Add(Btn(label, () => { selected = slot; Draw(); }, double.NaN, 69, slot == selected ? "#654124" : Gray, name).Space(3, 3, 3, 3));
            }
            foreach (string option in center ? Catalog : Widgets)
            {
                choices.Children.Add(Btn(option, () =>
                {
                    if (!center && items.Contains(option)) items.Remove(option);
                    else if (!center && items.Count < 4) items.Add(option);
                    else { int other = items.IndexOf(option); if (other >= 0) items[other] = items[selected]; items[selected] = option; }
                    if (items.Count == 0) items.Add("Now Playing");
                    selected = Math.Min(items.Count - 1, selected);
                    Changed();
                }, double.NaN, 35, items.Contains(option) ? "#604329" : Gray).Space(3, 3, 3, 3));
            }
        }
        Draw();
        return Col(Caption(center ? "Select a tile, then choose a tool to replace it." : "Choose up to four widgets. Click a tool below to add or remove it."), grid,
            Cells(4, left.Space(3), right.Space(3), Btn("Work preset", () => Preset(true)).Space(3), Btn("Reset layout", () => Preset(false)).Space(3)).Space(0, 6),
            Caption("AVAILABLE TOOLS"), choices, Btn(center ? "Open Command Center" : "Show shelf", () => Open(center ? "Command Center" : "Shelf")).Space(3, 10, 3));
    }
    FrameworkElement TraySettings()
    {
        var list = Col();
        foreach (var name in prefs.Trays.Keys)
            list.Children.Add(Btn($"{Truncate(name, 40)}  ·  {prefs.Trays[name].Count}", () => { prefs.Tray = name; TrayChanged(); BuildDashboard(); }, double.NaN, 35, name == prefs.Tray ? "#604329" : Gray).Space(0, 3));
        var text = Field();
        void Add() { var name = text.Text.Trim(); if (name.Length == 0 || !prefs.Trays.TryAdd(name, new())) return; prefs.Tray = name; TrayChanged(); BuildDashboard(); }
        void SetFolder(string path) { prefs.WatchFolder = path; StartWatcher(); Dirty(); BuildDashboard(); }
        return Col(Cells(3, Btn("Add files", AddFiles), Btn("Floating Tray", () => Open("Floating Tray")), Btn("Create ZIP", Archive)),
            Caption("TRAYS"), list, Line(text, Btn("New tray", Add, 100).Space(8)).Space(0, 10),
            Caption("New files in the watched folder are added to the selected tray while Mac Knotch is running."),
            Line(Txt(prefs.WatchFolder == "" ? "No folder selected" : prefs.WatchFolder, 12), Row(Btn("Choose folder", () =>
            {
                var d = new OpenFolderDialog(); if (d.ShowDialog() == true) SetFolder(d.FolderName);
            }, 118), Btn("Stop", () => SetFolder(""), 60).Space(6))),
            Caption("Drag items out to copy them. Double-click to reveal in Explorer. Right-click to pin or remove a reference."),
            Btn("Clear current tray", () => { Paths.Clear(); TrayChanged(); BuildDashboard(); }));
    }
    FrameworkElement ClipSettings()
    {
        var exclude = Field(prefs.Excluded);
        exclude.TextChanged += (_, _) => { prefs.Excluded = exclude.Text; Dirty(); };
        return Col(Toggle("Collect clipboard history", prefs.ClipboardOn, v => { prefs.ClipboardOn = v; sequence = Native.GetClipboardSequenceNumber(); clipVersion++; }),
            Toggle("Remember history with Windows encryption", prefs.RememberClips, v => { prefs.RememberClips = v; ClipsChanged(); }),
            Caption("Keeps up to 30 recent items. Sensitive information can be saved. Pause collection before copying secrets."),
            Caption("Excluded process names, separated by commas"), exclude,
            Btn("Open clipboard", () => Open("Clipboard")).Space(0, 14),
            Btn("Clear all history, including pins", () => { clips.Clear(); ClipsChanged(); }).Space(0, 10));
    }
    FrameworkElement ToolList()
    {
        var grid = Cells(3);
        foreach (var name in Catalog) grid.Children.Add(Btn(name, () => Open(name), double.NaN, 42, Gray).Space(3, 3, 3, 3));
        return Col(Range("Focus", prefs.Focus, 1, 90, v => { prefs.Focus = (int)v; ResetTimer(); }, " min", 0),
            Range("Break", prefs.Rest, 1, 30, v => prefs.Rest = (int)v, " min", 0), Caption("TOOLS"), grid);
    }
    FrameworkElement Shortcuts()
    {
        var list = Col(Toggle("Enable global shortcuts", prefs.Shortcuts, v => { prefs.Shortcuts = v; RegisterKeys(); }));
        for (int i = 0; i < shortcutTools.Length; i++)
            list.Children.Add(Line(Txt(shortcutTools[i], 14), Txt("Ctrl + Alt + " + (i == 0 ? "Space" : ((char)shortcutKeys[i]).ToString()), 14, Orange, true)).Space(0, 18));
        return list;
    }
}
