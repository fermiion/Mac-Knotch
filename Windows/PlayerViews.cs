namespace Knotch;

internal sealed partial class KnotchApp
{
    FrameworkElement AudioView()
    {
        bool syncing = false;
        var icon = Icon("\uE767", 15);
        var button = Btn(icon, output.Mute, 30, 28, Clear, "Mute or unmute");
        var bar = Bar(Math.Max(0, output.Level), v =>
        {
            if (syncing) return;
            output.Set(v);
            if (prefs.Hud) foreach (var s in shelves) s.ShowVolume();
        });
        var row = Line(bar, null, button.Space(0, 0, 6));
        Watch(row, () =>
        {
            icon.Text = output.Muted || output.Level == 0 ? "\uE74F" : "\uE767";
            bar.IsEnabled = output.Level >= 0;
            bar.ToolTip = bar.IsEnabled ? $"{output.Level:P0}" : "No adjustable output";
            if (!bar.IsMouseCaptureWithin)
            {
                syncing = true; bar.Value = Math.Max(0, output.Level); syncing = false;
            }
        }, 100);
        return row;
    }
    FrameworkElement PlayerView(Action queue, bool compact = false)
    {
        var art = new Image { Width = 44, Height = 44, Stretch = Stretch.UniformToFill };
        art.Clip = new RectangleGeometry(new Rect(0, 0, 44, 44), 10, 10);
        var fallback = Icon(Symbol("Now Playing"), 22, Pink);
        var cover = new Grid { Children = { art, fallback } };
        var title = Txt("", 14, White, true); var artist = Txt("", 12, Soft);
        var wave = Row();
        for (int i = 0; i < 6; i++) wave.Children.Add(Box(new Grid(), i == 0 || i == 5 ? Orange : White, 2).Space(1));
        foreach (Border b in wave.Children) { b.Width = 2.5; b.VerticalAlignment = VerticalAlignment.Center; }
        var header = Line(Col(title, artist.Space(0, 2)), wave.Space(6), Box(cover, "#24F69891", 10).Space(0, 0, 10));
        header.Cursor = Cursors.Hand; header.MouseLeftButtonUp += (_, _) => Open("Now Playing");
        var elapsed = Txt("0:00", 11, Soft); var left = Txt("−0:00", 11, Soft);
        elapsed.Width = left.Width = 40; left.TextAlignment = TextAlignment.Right;
        var seek = new Slider { Minimum = 0, Maximum = 1, IsMoveToPointEnabled = true, Height = 19 };
        System.Windows.Automation.AutomationProperties.SetName(seek, "Playback position");
        bool sync = false;
        seek.ValueChanged += (_, _) => { if (!sync && !seek.IsMouseCaptureWithin) music.Seek(seek.Value); };
        seek.PreviewMouseLeftButtonUp += (_, _) => music.Seek(seek.Value);
        var play = Icon("\uE768", 20);
        var controls = Cells(5,
            Btn(Icon("\uE8FD", 15, Soft), queue, double.NaN, 32, Clear, "Up Next"),
            Btn(Icon("\uE892", 19), () => music.Transport(-1), double.NaN, 32, Clear, "Previous"),
            Btn(play, () => music.Transport(), double.NaN, 32, Clear, "Play or pause"),
            Btn(Icon("\uE893", 19), () => music.Transport(1), double.NaN, 32, Clear, "Next"),
            Btn(Icon("\uE7F4", 16, Soft), () => Open("Audio"), double.NaN, 32, Clear, "Audio output"));
        var panel = Col(header, Line(seek, left, elapsed).Space(0, 5, 0, 3), controls);
        void Update()
        {
            title.Text = music.Title; artist.Text = music.Artist; art.Source = music.Art;
            fallback.Visibility = music.Art == null ? Visibility.Visible : Visibility.Hidden;
            play.Text = music.Playing ? "\uE769" : "\uE768";
            double position = Math.Min(music.Duration, music.Position);
            elapsed.Text = Stamp(position); left.Text = "−" + Stamp(music.Duration - position);
            seek.IsEnabled = music.Duration > 0;
            if (!seek.IsMouseCaptureWithin) { sync = true; seek.Value = music.Duration > 0 ? position / music.Duration : 0; sync = false; }
            int i = 0;
            foreach (Border b in wave.Children)
            {
                b.Height = music.Playing ? 3 + Math.Abs(Math.Sin((prefs.Reduce ? 0 : uptime.Elapsed.TotalSeconds) * 5 + i * 1.42)) * 10 : 3; i++;
            }
        }
        Update(); Watch(panel, Update, 110);
        return panel;
    }
    FrameworkElement QueueView(double height = 110)
    {
        var list = Col(); var src = Txt("", 11, Soft);
        var plus = Glyph("\uE710", "Add audio files", music.Add, 25, 13);
        var head = Line(Txt("Up Next", 13, White, true), Row(src.Space(0, 0, 8), plus));
        var scroll = Scroll(list); scroll.Height = height - 32;
        var panel = Col(head, Box(new Grid(), "#42FFFFFF", 0).Space(0, 2, 0, 3), scroll);
        ((Border)panel.Children[1]).Height = 1;
        string? last = null;
        string? requested = null;
        string[] upcoming = [];
        bool reading = false;
        async void ReadPlaylist()
        {
            if (reading) return;
            reading = true;
            string title = music.Title;
            requested = title;
            upcoming = [];
            try { upcoming = await Task.Run(() => Playlist.Read(title)).WaitAsync(TimeSpan.FromSeconds(6)); }
            catch (Exception e) { Debug.WriteLine(e); }
            finally { reading = false; last = null; Render(); }
        }
        void Render()
        {
            string key = $"{music.Local}:{music.Index}:{music.Queue.Count}:{music.Source}:{music.Shuffle}:{music.Title}";
            if (key == last) return;
            last = key; src.Text = music.Source; list.Children.Clear();
            if (music.Local)
            {
                foreach (int i in Enumerable.Range(0, music.Queue.Count).Skip(music.Index + 1))
                {
                    var track = Path.GetFileNameWithoutExtension(music.Queue[i]);
                    var item = Btn(Row(Icon("\uE8D6", 12, Soft), Txt(Truncate(track, 40), 12).Space(8)), () => music.Play(i), double.NaN, 25, Clear, track);
                    item.HorizontalAlignment = HorizontalAlignment.Left; list.Children.Add(item);
                }
            }
            if (!music.Local && music.Title != "Not playing")
            {
                if (requested == music.Title && upcoming.Length > 0)
                    foreach (string title in upcoming) list.Children.Add(Txt(title, 12).Space(2, 4, 2, 4));
                else list.Children.Add(Caption(requested == music.Title && !reading ? "No indexed links found. Show the current YouTube playlist in your browser." : "Windows shares the current track. For YouTube, open the playlist tab."));
                list.Children.Add(Btn(reading ? "Reading…" : "Read YouTube playlist", ReadPlaylist, double.NaN, 26));
            }
            if (list.Children.Count == 0) list.Children.Add(Caption("Choose + to add songs to the queue."));
        }
        Render(); Watch(panel, Render); return panel;
    }
    FrameworkElement FullPlayer()
    {
        var q = QueueView(178);
        var options = Cells(3, Btn("Add music", music.Add), Btn("Shuffle next", music.ToggleShuffle), Btn("Use Windows", music.Follow));
        var repeat = Btn("Repeat", () => { music.Repeat = !music.Repeat; });
        var lyrics = Txt("", 13, Orange, true).Center();
        string? file = null; var lines = new List<(double Time, string Text)>();
        Watch(lyrics, () =>
        {
            var path = music.Local && music.Index >= 0 ? Path.ChangeExtension(music.Queue[music.Index], ".lrc") : null;
            if (path != file)
            {
                file = path; lines.Clear();
                if (File.Exists(path)) try
                    {
                        foreach (var line in File.ReadLines(path).Take(3000))
                        {
                            var m = System.Text.RegularExpressions.Regex.Match(line, @"^\[(\d{1,3}):(\d\d(?:\.\d+)?)\](.*)$");
                            if (m.Success) lines.Add((int.Parse(m.Groups[1].Value) * 60 + double.Parse(m.Groups[2].Value, System.Globalization.CultureInfo.InvariantCulture), m.Groups[3].Value));
                        }
                    }
                    catch (IOException) { }
            }
            lyrics.Text = lines.LastOrDefault(x => x.Time <= music.Position).Text ?? "";
            repeat.Content = music.Repeat ? "Repeat on" : "Repeat off"; repeat.IsEnabled = music.Local;
        });
        return Col(PlayerView(() => q.Visibility = q.IsVisible ? Visibility.Collapsed : Visibility.Visible),
            lyrics.Space(0, 4), Line(AudioView(), repeat.Space(8)).Space(0, 6, 0, 12), options, q.Space(0, 9));
    }
    FrameworkElement TimerView()
    {
        var time = Txt("", 30, White, true);
        var action = Btn("Start", ToggleTimer, 92, 32, "#5ADC792C");
        var state = Txt("Focus", 14, White, true);
        var panel = Col(Row(Icon(Symbol("Pomodoro"), 15, Orange).Space(0, 0, 8), state),
            time.Space(0, 6, 0, 6), Row(action, Glyph("\uE72C", "Reset", ResetTimer, 32, 14, Tile).Space(7)));
        Watch(panel, () => { time.Text = Stamp(Remaining); action.Content = finish.HasValue ? "Pause" : "Start"; state.Text = resting ? "Break" : "Focus"; }, 250);
        return panel;
    }
    FrameworkElement CommandCenter()
    {
        var menus = new Grid();
        var grid = Cells(4);
        foreach (var tool in prefs.Tiles.Take(8))
        {
            var button = Btn(Icon(Symbol(tool), 18), () => Open(tool), double.NaN, 69, "#15FFFFFF", tool);
            grid.Children.Add(button.Space(4, 4, 4, 4));
        }
        var body = new ContentControl();
        var controls = Col(Box(PlayerView(() => Open("Now Playing")), "#171719", 20, 14), grid.Space(0, 6));
        void Page(bool stats)
        {
            body.Content = stats ? StatsView() : controls;
        }
        Page(false);
        var backdrop = Box(new Grid(), "#55000000", 24);
        var list = Col();
        void Hide() { menus.Visibility = Visibility.Collapsed; }
        void Item(string label, string glyph, Action action)
        {
            var row = Row(Icon(glyph, 14, Soft).Space(5, 0, 10), Txt(label, 13, White, true)); row.Width = 186;
            list.Children.Add(Btn(row, () => { Hide(); action(); }, 204, 33, Clear, label));
        }
        Item("Launcher", Symbol("Launcher"), () => Open("Launcher"));
        Item("Audio output", Symbol("Audio"), () => Open("Audio"));
        Item("Close Command Center", "\uE711", () => CloseTool("Command Center"));
        list.Children.Add(new Border { Height = 1, Background = Paint(Tile), Margin = new Thickness(6) });
        Item("Quit Mac Knotch", "\uE7E8", Quit);
        var menu = Box(list, "#303034", 16, 6); menu.BorderBrush = Paint(Tile); menu.BorderThickness = new Thickness(1);
        menu.HorizontalAlignment = HorizontalAlignment.Left; menu.VerticalAlignment = VerticalAlignment.Bottom; menu.Space(4, 0, 0, 47);
        backdrop.MouseLeftButtonUp += (_, _) => Hide(); menus.Children.Add(backdrop); menus.Children.Add(menu); Hide();
        var tabs = Box(Row(Glyph("\uECA5", "Controls", () => Page(false)), Glyph("\uE950", "System activity", () => Page(true))), Tile, 18, 2).Center();
        var footer = Line(tabs, Glyph("\uE713", "Settings", () => Open("Settings"), 36, 17, Tile),
            Glyph("\uE712", "More actions", () => menus.Visibility = Visibility.Visible, 36, 16, Tile));
        footer.VerticalAlignment = VerticalAlignment.Bottom;
        body.VerticalAlignment = VerticalAlignment.Top;
        return new Grid { Children = { body, footer, menus } };
    }
}
