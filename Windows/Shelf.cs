using System.Windows.Media.Animation;
using System.Windows.Interop;

namespace Knotch;

internal sealed partial class KnotchApp
{
    internal sealed class Shelf : Window
    {
        readonly KnotchApp app;
        readonly Forms.Screen screen;
        readonly Border face = new()
        {
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Background = Brushes.Black,
            Width = 160,
            Height = 5,
            ClipToBounds = true
        };
        readonly ContentControl contents = new() { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Top };
        readonly StackPanel dock = Row();
        readonly TranslateTransform stripOffset = new();
        ShelfSpring horizontal, vertical;
        double start, duration, vx, vy;
        bool moving, wasExpanded;
        internal bool Settled => !moving && face.Width == width && face.Height == height
            && stripOffset.Y == height + (cfg.Island ? 14 : 9);
        readonly DispatcherTimer hover = new() { Interval = TimeSpan.FromMilliseconds(32) };
        long arrived, departed, hold, hud;
        bool expanded, pinned, queue, context;
        string page = "Shelf", badge = "";
        int trayPage;
        double width = 160, height = 5;
        Preferences cfg => app.prefs;
        long Now => app.uptime.ElapsedMilliseconds;
        bool Animate => !cfg.Reduce && SystemParameters.ClientAreaAnimation;
        public Shelf(KnotchApp app, Forms.Screen screen)
        {
            this.app = app; this.screen = screen;
            Title = "Mac Knotch shelf"; WindowStyle = WindowStyle.None; AllowsTransparency = true;
            Background = null; ShowInTaskbar = false; ShowActivated = false; Topmost = true; ResizeMode = ResizeMode.NoResize;
            Width = 800; Height = 410; AllowDrop = true; FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI");
            face.Child = contents; face.SizeChanged += (_, _) => Shape();
            var strip = Box(dock, "#EF38393F", 19, 3).Center();
            strip.VerticalAlignment = VerticalAlignment.Top; strip.Visibility = Visibility.Hidden;
            strip.RenderTransform = stripOffset;
            strip.Opacity = 0;
            strip.BorderThickness = new Thickness(1); strip.BorderBrush = Paint("#30FFFFFF");
            Content = new Grid { Children = { face, strip } };
            SourceInitialized += (_, _) => HwndSource.FromHwnd(new WindowInteropHelper(this).Handle)?.AddHook(ScrollHorizontal);
            face.MouseLeftButtonUp += (_, _) => { if (!expanded) ShowPage("Shelf"); };
            var menu = new ContextMenu();
            foreach (var name in new[] { "Pin or unpin", "Settings", "Command Center", "Close shelf" })
            {
                var item = new MenuItem { Header = name };
                item.Click += (_, _) =>
                {
                    if (name == "Pin or unpin") { pinned = !pinned; if (pinned) ShowPage(page); }
                    else if (name == "Close shelf") { pinned = false; Collapse(); } else app.Open(name);
                };
                menu.Items.Add(item);
            }
            menu.Opened += (_, _) => context = true; menu.Closed += (_, _) => context = false; face.ContextMenu = menu;
            DragOver += (_, e) =>
            {
                if (!e.Data.GetDataPresent(DataFormats.FileDrop) && !e.Data.GetDataPresent(DataFormats.UnicodeText)) return;
                hold = Now + 1300; if (!expanded || page != "File Tray") ShowPage("File Tray");
                e.Effects = DragDropEffects.Copy; e.Handled = true;
            };
            Drop += (_, e) => { app.Accept(e.Data); e.Handled = true; };
            KeyDown += (_, e) => { if (e.Key == Key.Escape) { pinned = false; Collapse(); } };
            hover.Tick += (_, _) => Track();
            Closed += (_, _) => { hover.Stop(); StopMotion(); };
            if (!app.Testing) hover.Start();
            Activity();
        }
        Border Strip => (Border)((Grid)Content).Children[1];
        public void Place()
        {
            var r = screen.Bounds; var hwnd = new WindowInteropHelper(this).Handle;
            Native.SetWindowPos(hwnd, new IntPtr(-1), r.Left + r.Width / 2 - 200, r.Top, 0, 0, 0x11);
            var dpi = VisualTreeHelper.GetDpi(this);
            Width = Math.Min(800, r.Width / dpi.DpiScaleX);
            int w = (int)Math.Round(Width * dpi.DpiScaleX);
            Native.SetWindowPos(hwnd, new IntPtr(-1), r.Left + (r.Width - w) / 2, r.Top, w, (int)Math.Ceiling(Height * dpi.DpiScaleY), 0x10);
        }
        long lastSlide;
        int delta;
        IntPtr ScrollHorizontal(IntPtr hwnd, int message, IntPtr w, IntPtr l, ref bool handled)
        {
            if (message != 0x20E || !expanded) return IntPtr.Zero;
            handled = true;
            if (Now - lastSlide < 290) return IntPtr.Zero;
            delta += unchecked((short)(w.ToInt64() >> 16));
            if (Math.Abs(delta) < 100) return IntPtr.Zero;
            int direction = Math.Sign(delta); delta = 0; lastSlide = Now;
            if (page == "File Tray")
            {
                int i = Math.Clamp(trayPage + direction, 0, Math.Max(0, (app.Paths.Count - 1) / 10));
                if (i != trayPage) { trayPage = i; ShowPage(page); return IntPtr.Zero; }
            }
            string[] pages = ["Shelf", "File Tray", "Widgets", "Clipboard"];
            ShowPage(pages[(Array.IndexOf(pages, page) + direction + pages.Length) % pages.Length]);
            return IntPtr.Zero;
        }
        void Track()
        {
            var mouse = Forms.Cursor.Position; var r = screen.Bounds; var dpi = VisualTreeHelper.GetDpi(this);
            double x = Math.Abs(mouse.X - r.Left - r.Width * .5) / dpi.DpiScaleX, y = (mouse.Y - r.Top) / dpi.DpiScaleY;
            bool hit = y >= 0 && x <= width / 2 + 3 && y <= height + (expanded ? 54 : cfg.Island ? 8 : 1);
            if (!expanded && y >= 0 && y <= 5 && x < 85) hit = true;
            if (hud != 0 && Now > hud) { hud = 0; badge = ""; Activity(); }
            if (hit)
            {
                departed = 0; if (arrived == 0) arrived = Now;
                if (!expanded && hud == 0 && cfg.Hover && Now - arrived >= cfg.Delay * 1000) ShowPage("Shelf", 250);
            }
            else
            {
                arrived = 0; if (departed == 0) departed = Now;
                if (expanded && !pinned && !context && Now > hold && Now - departed > cfg.CloseDelay * 1000) Collapse();
            }
        }
        void Shape()
        {
            double w = face.ActualWidth, h = face.ActualHeight; if (w < 2 || h < 2) return;
            if (cfg.Island) { face.Clip = new RectangleGeometry(new Rect(0, 0, w, h), Math.Min(h / 2, 28), Math.Min(h / 2, 28)); return; }
            double lip = Math.Min(18, h * .27), corner = Math.Min(30, h * .36);
            var g = new StreamGeometry();
            using (var c = g.Open())
            {
                c.BeginFigure(new Point(0, 0), true, true); c.LineTo(new Point(w, 0), true, false);
                c.QuadraticBezierTo(new Point(w - lip, 0), new Point(w - lip, lip), true, false);
                c.LineTo(new Point(w - lip, h - corner), true, false);
                c.QuadraticBezierTo(new Point(w - lip, h), new Point(w - lip - corner, h), true, false);
                c.LineTo(new Point(lip + corner, h), true, false);
                c.QuadraticBezierTo(new Point(lip, h), new Point(lip, h - corner), true, false);
                c.LineTo(new Point(lip, lip), true, false); c.QuadraticBezierTo(new Point(lip, 0), new Point(0, 0), true, false);
            }
            g.Freeze(); face.Clip = g;
        }
        void ApplySize(double w, double h)
        {
            face.Width = Math.Clamp(w, 1, Width);
            face.Height = Math.Max(1, h);
            stripOffset.Y = face.Height + (cfg.Island ? 14 : 9);
        }
        void StopMotion()
        {
            if (moving) CompositionTarget.Rendering -= RenderMotion;
            moving = false;
            vx = vy = 0;
            if (!expanded) Strip.Visibility = Visibility.Hidden;
        }
        void RenderMotion(object? sender, EventArgs args)
        {
            double elapsed = app.uptime.Elapsed.TotalSeconds - start;
            if (elapsed >= duration || !Animate)
            {
                ApplySize(width, height);
                StopMotion();
                return;
            }
            var x = horizontal.At(elapsed);
            var y = vertical.At(elapsed);
            vx = x.Velocity;
            vy = y.Velocity;
            ApplySize(x.Position, y.Position);
        }
        void FadeTo(UIElement view, double opacity, double seconds, double delay = 0)
        {
            double from = view.Opacity;
            view.BeginAnimation(OpacityProperty, null);
            view.Opacity = from;
            if (!Animate || !IsLoaded || from == opacity) { view.Opacity = opacity; return; }
            view.BeginAnimation(OpacityProperty, new DoubleAnimation(from, opacity, TimeSpan.FromSeconds(seconds / cfg.Speed))
            {
                BeginTime = TimeSpan.FromSeconds(delay / cfg.Speed),
                EasingFunction = new QuadraticEase { EasingMode = opacity > from ? EasingMode.EaseOut : EasingMode.EaseIn }
            });
        }
        void Resize(double w, double h, FrameworkElement child)
        {
            bool toggled = expanded != wasExpanded;
            wasExpanded = expanded;
            face.Margin = new Thickness(0, cfg.Island ? 5 : 0, 0, 0);
            contents.Content = child;
            child.Opacity = 0;
            FadeTo(child, 1, .16, toggled && expanded ? .075 : 0);
            if (toggled)
            {
                Strip.IsHitTestVisible = Strip.IsEnabled = expanded;
                FadeTo(Strip, expanded ? 1 : 0, expanded ? .16 : .085, expanded ? .075 : 0);
            }
            // Keep a nearly transparent hit target at the top edge when idle.
            if ((height <= 5) != (h <= 5) || !IsLoaded)
                FadeTo(face, h <= 5 ? 1.0 / 255 : 1, h <= 5 ? .30 : .09);

            bool sameSize = width == w && height == h;
            width = w; height = h;
            if (!Animate || !IsLoaded)
            {
                ApplySize(w, h);
                StopMotion();
                return;
            }
            if (sameSize) return;
            // Match the Mac shelf. Page switches and HUD changes stay more subdued.
            double response = (toggled ? (expanded ? .36 : .30) : .26) / cfg.Speed;
            double damping = toggled ? (expanded ? .68 : h < 16 ? .81 : .735) : .88;
            horizontal = new ShelfSpring(face.Width, w, vx, response, damping);
            vertical = new ShelfSpring(face.Height, h, vy, response, damping);
            start = app.uptime.Elapsed.TotalSeconds;
            duration = 1.7 * response;
            if (!moving) CompositionTarget.Rendering += RenderMotion;
            moving = true;
        }
        public void ShowPage(string next, int keep = 750)
        {
            if (next != "Shelf") queue = false;
            page = next; expanded = true; hud = 0; hold = Now + keep; departed = 0; badge = "";
            face.Background = cfg.Glass ? new LinearGradientBrush(Colors.Black, Paint("#EA1D2027").Color, 90) : Brushes.Black;
            dock.Children.Clear(); Strip.Visibility = Visibility.Visible;
            foreach (string name in new[] { "Shelf", "File Tray", "Widgets", "Clipboard", "Command Center" })
            {
                dock.Children.Add(Glyph(Symbol(name), name, () =>
                {
                    if (name == "Command Center") { app.Open(name); return; }
                    if (name == page) { pinned = false; Collapse(); return; }
                    ShowPage(name);
                }, 32, 14, name == page ? "#40FFFFFF" : Clear).Space(2));
            }
            switch (page)
            {
                case "File Tray":
                    trayPage = Math.Min(trayPage, Math.Max(0, (app.Paths.Count - 1) / 10));
                    var files = app.TrayView(trayPage, i => { trayPage = i; ShowPage("File Tray"); }, true);
                    files.Width = 470; Resize(548, 264, files.Space(0, 16)); break;
                case "Widgets":
                    var grid = Cells(5);
                    foreach (var tool in Widgets)
                    {
                        var tile = Box(Icon(Symbol(tool), 25, Accent(tool)), "#18" + Accent(tool)[1..], 16, 14).Center();
                        grid.Children.Add(Btn(Col(tile, Txt(tool, 11, White, true).Space(0, 8).Center()), () =>
                        {
                            if (tool == "File Tray") ShowPage(tool); else app.Open(tool);
                        }, 92, 94, Clear, tool));
                    }
                    var bar = Line(Icon("\uECA5", 13, Soft), Glyph("\uE713", "Settings", () => app.ShowSection("Home widgets"), 27, 14, Tile),
                        Glyph("\uE712", "All tools", () => app.Open("Launcher"), 27, 14, Tile));
                    var widgets = Col(bar.Space(6, 0, 6, 8), grid); widgets.Width = 460;
                    Resize(530, 260, widgets.Space(0, 12)); break;
                case "Clipboard":
                    var clips = app.ClipsView(true); clips.Width = 510; Resize(580, 204, clips.Space(0, 15)); break;
                default:
                    var home = Col();
                    var cards = Cells(Math.Min(4, cfg.Home.Count));
                    foreach (var name in cfg.Home.Take(4))
                    {
                        FrameworkElement item = name switch
                        {
                            "Now Playing" => app.PlayerView(() => { queue = !queue; ShowPage("Shelf"); }),
                            "Pomodoro" => app.TimerView(),
                            "Audio" => Col(Txt("Volume", 14, Soft, true).Space(0, 15, 0, 12), app.AudioView()),
                            _ => Btn(Col(Icon(Symbol(name), 25, Accent(name)), Txt(name, 13, White, true).Center().Space(0, 8)), () => app.Open(name), double.NaN, 96, "#12FFFFFF", name)
                        };
                        cards.Children.Add(item.Space(5));
                    }
                    home.Children.Add(cards);
                    if (queue) home.Children.Add(app.QueueView().Space(6, 7, 6));
                    home.Width = cfg.Home.Count == 1 ? 328 : Math.Min(680, cfg.Home.Count * 262);
                    Resize(home.Width + 64, queue ? 264 : 144, home.Space(0, 18)); break;
            }
        }
        public void RefreshPlayer() { if (!expanded) Activity(); }
        public void Collapse() { expanded = false; queue = false; arrived = departed == 0 ? Now + 600 : 0; badge = ""; Activity(); }
        public void ShowVolume()
        {
            if (expanded) return;
            hud = Now + 1000; face.Background = Brushes.Black;
            var level = app.output.Muted ? 0 : Math.Max(0, app.output.Level);
            var meter = new ProgressBar { Value = level, Maximum = 1, Width = 116, Height = 5, Foreground = Brushes.White, Background = Paint(Gray), BorderThickness = new Thickness(0) };
            var line = Row(Icon(level > 0 ? Symbol("Audio") : "\uE74F", 14), meter.Space(9), Txt($"{level * 100:0}%", 11).Space(7)).Space(0, 8);
            if (badge != "hud") { badge = "hud"; Resize(252, 34, line); } else contents.Content = line;
        }
        public void Activity()
        {
            if (expanded || hud > Now) return;
            var power = Forms.SystemInformation.PowerStatus;
            var label = app.finish.HasValue ? Stamp(app.Remaining) : cfg.Battery && power.BatteryLifePercent <= 1 ? $"{power.BatteryLifePercent:P0}" : "";
            if (cfg.Caps && Forms.Control.IsKeyLocked(Forms.Keys.CapsLock)) label = "CAPS";
            if (app.recording != null) label = "● REC";
            var active = app.music.Playing;
            var key = active + "|" + label + "|" + app.music.Title + "|" + app.music.Art?.GetHashCode();
            if (key == badge) return;
            bool updateInPlace = badge.Length > 0 && badge != "hud" && badge.StartsWith(active + "|") && (badge.Split('|')[1].Length > 0) == (label.Length > 0);
            badge = key; face.Background = Brushes.Black;
            if (!active && label == "")
            {
                Resize(170, 5, new Grid()); return;
            }
            var row = Row();
            if (active)
            {
                row.Children.Add(new Image { Source = app.music.Art ?? Picture("logo.png"), Width = 22, Height = 22 });
                row.Children.Add(Icon("\uE9D9", 17, Orange).Space(72));
            }
            if (label != "") row.Children.Add(Txt(label, 12, Orange, true).Space(10));
            if (updateInPlace) { contents.Content = row.Space(0, 6); return; }
            Resize((active ? 171 : 64) + (label.Length > 0 ? 59 : 0), 34, row.Space(0, 6));
        }
    }
    void ShelfPage(string page, int ms = 3000)
    {
        var index = shelves.FindIndex(s => s.IsMouseOver);
        if (shelves.Count > 0) shelves[Math.Max(0, index)].ShowPage(page, ms);
    }
}
