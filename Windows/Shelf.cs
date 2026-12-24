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
        readonly ContentControl pageLayer = new()
        {
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Top, Opacity = 0,
            HorizontalContentAlignment = HorizontalAlignment.Center, RenderTransformOrigin = new Point(.5, -.24)
        };
        readonly ScaleTransform pageScale = new(), stripScale = new();
        double openHeight;
        bool followSpring;
        readonly StackPanel dock = Row();
        const double StatusWidth = 124, TileSize = 32, TileGap = 5;
        readonly Button companion;
        readonly Border strip;
        readonly TranslateTransform tileOffset = new();
        string? secondary;
        double compactHeight = 5, compactWidth = 160;
        internal bool HasCompanion => secondary != null;
        readonly TranslateTransform stripOffset = new(), compactOffset = new();
        ShelfSpring horizontal, vertical;
        double start, duration, vx, vy;
        bool moving, wasExpanded;
        internal bool Settled => !moving && face.Width == width && face.Height == height
            && (!expanded || (pageScale.ScaleX == 1 && stripScale.ScaleX == 1))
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
            contents.RenderTransform = compactOffset;
            pageLayer.RenderTransform = pageScale;
            face.Child = new Grid { Children = { contents, pageLayer } }; face.SizeChanged += (_, _) => Shape();
            strip = Box(dock, "#EF38393F", 19, 3).Center();
            strip.VerticalAlignment = VerticalAlignment.Top; strip.Visibility = Visibility.Hidden;
            strip.RenderTransformOrigin = new Point(.5, .5);
            strip.RenderTransform = new TransformGroup { Children = { stripScale, stripOffset } };
            strip.Opacity = 0;
            strip.BorderThickness = new Thickness(1); strip.BorderBrush = Paint("#30FFFFFF");
            companion = Btn("", () =>
            {
                if (secondary == "Now Playing" && cfg.Home.Contains("Now Playing")) ShowPage("Shelf");
                else if (secondary != null) app.Open(secondary);
            }, TileSize, TileSize, "#000000");
            companion.VerticalAlignment = VerticalAlignment.Top;
            companion.HorizontalAlignment = HorizontalAlignment.Center;
            companion.Padding = new Thickness(0);
            companion.RenderTransform = tileOffset;
            companion.Opacity = 0;
            companion.IsHitTestVisible = companion.IsEnabled = false;
            Content = new Grid { Children = { companion, face, strip } };
            SourceInitialized += (_, _) => HwndSource.FromHwnd(new WindowInteropHelper(this).Handle)?.AddHook(ScrollHorizontal);
            face.MouseLeftButtonUp += (_, _) => { if (!expanded) ShowPage(cfg.StartPage); };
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
        long lastWheel;
        IntPtr ScrollHorizontal(IntPtr hwnd, int message, IntPtr w, IntPtr l, ref bool handled)
        {
            if (message != 0x20E || !expanded) return IntPtr.Zero;
            handled = true;
            if (Now - lastSlide < 290) return IntPtr.Zero;
            int step = unchecked((short)(w.ToInt64() >> 16));
            if (Now - lastWheel > 220 || Math.Sign(delta) != Math.Sign(step)) delta = 0;
            lastWheel = Now;
            delta += step;
            if (Math.Abs(delta) < 100) return IntPtr.Zero;
            int direction = Math.Sign(delta); delta = 0; lastSlide = Now;
            if (page == "File Tray")
            {
                int i = Math.Clamp(trayPage + direction, 0, Math.Max(0, (app.Paths.Count - 1) / 10));
                if (i != trayPage) { trayPage = i; ShowPage(page); return IntPtr.Zero; }
            }
            var pages = Preferences.Pages;
            ShowPage(pages[(Array.IndexOf(pages, page) + direction + pages.Length) % pages.Length]);
            return IntPtr.Zero;
        }
        void Track()
        {
            var mouse = Forms.Cursor.Position; var r = screen.Bounds; var dpi = VisualTreeHelper.GetDpi(this);
            double x = Math.Abs(mouse.X - r.Left - r.Width * .5) / dpi.DpiScaleX, y = (mouse.Y - r.Top) / dpi.DpiScaleY;
            bool hit = y >= 0 && x <= width / 2 + 3 && y <= height + (expanded ? 54 : cfg.Island ? 8 : 1);
            if (!expanded && height <= 5 && y >= 0 && y <= 5 && x < 85) hit = true;
            if (hud != 0 && Now > hud) { hud = 0; badge = ""; Activity(); }
            if (hit)
            {
                departed = 0; if (arrived == 0) arrived = Now;
                if (!expanded && hud == 0 && cfg.Hover && Now - arrived >= cfg.Delay * 1000) ShowPage(cfg.StartPage, 250);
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
            face.Width = Math.Min(ShelfSpring.Bound(w, compactWidth), Width);
            face.Height = ShelfSpring.Bound(h, compactHeight);
            // Use the same sampled height as the shell, before it clamps the closing undershoot.
            double progress = followSpring && openHeight > compactHeight
                ? (h - compactHeight) / (openHeight - compactHeight) : (expanded ? 1 : 0);
            compactOffset.Y = 9 * progress;
            pageScale.ScaleX = pageScale.ScaleY = ShelfSpring.ContentScale(progress);
            stripScale.ScaleX = stripScale.ScaleY = .64 + .36 * progress;
            stripOffset.Y = face.Height + (cfg.Island ? 14 : 9);
        }
        void StopMotion()
        {
            if (moving) CompositionTarget.Rendering -= RenderMotion;
            moving = false;
            vx = vy = 0;
            followSpring = false;
            if (!expanded)
            {
                strip.Visibility = Visibility.Hidden;
                pageLayer.Content = null;
            }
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
            if (!expanded) { compactHeight = h; compactWidth = w; }
            bool toggled = expanded != wasExpanded;
            wasExpanded = expanded;
            face.Margin = new Thickness(0, cfg.Island ? 5 : 0, 0, 0);
            if (expanded)
            {
                openHeight = h;
                contents.Content = null;
                pageLayer.Content = child;
                if (!toggled) pageLayer.Opacity = 0;
            }
            else
            {
                contents.Content = child;
                child.Opacity = 0;
                FadeTo(child, 1, .16, toggled ? .17 : 0);
            }
            // Keep the outgoing controls visible during contraction, but never clickable.
            pageLayer.IsHitTestVisible = pageLayer.IsEnabled = expanded;
            if (expanded || toggled)
                FadeTo(pageLayer, expanded ? 1 : 0, expanded ? .16 : .15, expanded && toggled ? .09 : 0);
            if (toggled)
            {
                strip.IsHitTestVisible = strip.IsEnabled = expanded;
                FadeTo(strip, expanded ? 1 : 0, expanded ? .16 : .15, expanded ? .075 : 0);
            }
            // Keep a nearly transparent hit target at the top edge when idle.
            if ((height <= 5) != (h <= 5) || !IsLoaded)
                FadeTo(face, h <= 5 ? 1.0 / 255 : 1, h <= 5 ? .46 : .09);

            bool sameSize = width == w && height == h;
            width = w; height = h;
            if (!Animate || !IsLoaded)
            {
                ApplySize(w, h);
                StopMotion();
                return;
            }
            if (sameSize) return;
            followSpring = toggled;
            if (toggled) ApplySize(face.Width, face.Height);
            // Match the Mac shelf. Page switches and HUD changes stay more subdued.
            double response = (toggled ? (expanded ? .40 : .36) : .26) / cfg.Speed;
            double damping = toggled ? (expanded ? .47 : .46) : .88;
            horizontal = new ShelfSpring(face.Width, w, vx, response, damping);
            vertical = new ShelfSpring(face.Height, h, vy, response, damping);
            start = app.uptime.Elapsed.TotalSeconds;
            duration = (toggled ? 2.6 : 1.7) * response;
            if (!moving) CompositionTarget.Rendering += RenderMotion;
            moving = true;
        }
        public void ShowPage(string next, int keep = 750)
        {
            SetCompanion(null);
            if (next != "Shelf") queue = false;
            page = next; expanded = true; hud = 0; hold = Now + keep; departed = 0; badge = "";
            face.Background = cfg.Glass ? new LinearGradientBrush(Colors.Black, Paint("#EA1D2027").Color, 90) : Brushes.Black;
            dock.Children.Clear(); strip.Visibility = Visibility.Visible;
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
                    // Reserve space for the five transport controls even in a four-card layout.
                    var cards = new Grid();
                    foreach (var name in cfg.Home.Take(4))
                    {
                        FrameworkElement item = name switch
                        {
                            "Now Playing" => app.PlayerView(() => { queue = !queue; ShowPage("Shelf"); }),
                            "Pomodoro" => app.TimerView(),
                            "Audio" => Col(Txt("Volume", 14, Soft, true).Space(0, 15, 0, 12), app.AudioView()),
                            _ => Btn(Col(Icon(Symbol(name), 25, Accent(name)), Txt(name, 13, White, true).Center().Space(0, 8)), () => app.Open(name), double.NaN, 96, "#12FFFFFF", name)
                        };
                        cards.ColumnDefinitions.Add(new ColumnDefinition
                        {
                            Width = name == "Now Playing" && cfg.Home.Count >= 3
                                ? new GridLength(246) : new GridLength(1, GridUnitType.Star)
                        });
                        Grid.SetColumn(item, cards.Children.Count);
                        cards.Children.Add(item.Space(5));
                    }
                    home.Children.Add(cards);
                    if (queue) home.Children.Add(app.QueueView().Space(6, 7, 6));
                    home.Width = cfg.Home.Count == 1 ? 328 : Math.Min(680, cfg.Home.Count * 262);
                    Resize(home.Width + 64, queue ? 264 : 144, home.Space(0, 18)); break;
            }
        }
        public void RefreshHome()
        {
            if (!expanded || page != "Shelf") return;
            if (!cfg.Home.Contains("Now Playing")) queue = false;
            ShowPage("Shelf");
        }
        public void RefreshPlayer() { if (!expanded) Activity(); }
        public void Collapse() { expanded = false; queue = false; arrived = departed == 0 ? Now + 600 : 0; badge = ""; Activity(); }
        public void ShowVolume()
        {
            if (expanded) return;
            SetCompanion(null, immediate: true);
            hud = Now + 1000; face.Background = Brushes.Black;
            var level = app.output.Muted ? 0 : Math.Max(0, app.output.Level);
            var meter = new ProgressBar { Value = level, Maximum = 1, Width = 116, Height = 5, Foreground = Brushes.White, Background = Paint(Gray), BorderThickness = new Thickness(0) };
            var line = Row(Icon(level > 0 ? Symbol("Audio") : "\uE74F", 14), meter.Space(9), Txt($"{level * 100:0}%", 11).Space(7)).Space(0, 8);
            if (badge != "hud") { badge = "hud"; Resize(252, 34, line); } else contents.Content = line;
        }
        void SetCompanion(string? tool, bool immediate = false)
        {
            bool shown = tool != null;
            if (shown)
            {
                companion.ToolTip = tool == "Now Playing" ? app.music.Title : tool;
                System.Windows.Automation.AutomationProperties.SetName(companion, tool + " activity");
                companion.Content = tool == "Now Playing"
                    ? new Image { Source = app.music.Art ?? Picture("logo.png"), Width = 23, Height = 23,
                        Stretch = Stretch.UniformToFill, Clip = new RectangleGeometry(new Rect(0, 0, 23, 23), 6, 6) }
                    : Icon(Symbol(tool!), 15, Orange);
            }
            if (secondary == tool && !immediate) return;
            secondary = tool;
            companion.IsHitTestVisible = companion.IsEnabled = shown;
            tileOffset.Y = cfg.Island ? 6 : 1;
            const double restingX = -(StatusWidth + TileSize) / 2 - TileGap;
            double target = shown ? restingX : restingX + TileSize;
            double from = tileOffset.X == 0 ? restingX + TileSize : tileOffset.X;
            tileOffset.BeginAnimation(TranslateTransform.XProperty, null);
            tileOffset.X = target;
            if (immediate || !Animate || !IsLoaded)
            {
                companion.BeginAnimation(OpacityProperty, null);
                companion.Opacity = shown ? 1 : 0;
                return;
            }
            double delay = shown && wasExpanded ? .20 : 0;
            tileOffset.X = from;
            tileOffset.BeginAnimation(TranslateTransform.XProperty,
                new DoubleAnimation(from, target, TimeSpan.FromSeconds((shown ? .34 : .11) / cfg.Speed))
                {
                    BeginTime = TimeSpan.FromSeconds(delay / cfg.Speed),
                    EasingFunction = shown ? new BackEase { Amplitude = .65, EasingMode = EasingMode.EaseOut }
                        : new QuadraticEase { EasingMode = EasingMode.EaseIn }
                });
            FadeTo(companion, shown ? 1 : 0, .11, delay);
        }
        public void Activity()
        {
            if (expanded || hud > Now) return;
            var power = Forms.SystemInformation.PowerStatus;
            bool caps = cfg.Caps && Forms.Control.IsKeyLocked(Forms.Keys.CapsLock);
            bool timer = app.finish.HasValue;
            var label = app.recording != null ? "● REC" : caps ? "CAPS" : timer ? Stamp(app.Remaining)
                : cfg.Battery && power.BatteryLifePercent <= 1 ? $"{power.BatteryLifePercent:P0}" : "";
            var active = app.music.Playing;
            string? tile = active && label != "" ? "Now Playing"
                : timer && (caps || app.recording != null) ? "Pomodoro" : null;
            var key = $"{active}|{label}|{tile}|{app.music.Title}|{app.music.Art?.GetHashCode()}";
            if (key == badge) return;
            badge = key; face.Background = Brushes.Black;
            SetCompanion(tile);
            if (!active && label == "")
            {
                Resize(170, 5, new Grid()); return;
            }
            var row = Row();
            if (active && tile == null)
            {
                row.Children.Add(new Image { Source = app.music.Art ?? Picture("logo.png"), Width = 22, Height = 22 });
                row.Children.Add(Icon("\uE9D9", 17, Orange).Space(72));
            }
            if (label != "") row.Children.Add(Txt(label, 12, Orange, true).Space(10));
            double w = label.Length > 0 ? StatusWidth : 171;
            if (!wasExpanded && width == w && height == 34) { contents.Content = row.Space(0, 6); return; }
            Resize(w, 34, row.Space(0, 6));
        }
    }
    void ShelfPage(string page, int ms = 3000)
    {
        if (page == "Shelf") page = prefs.StartPage;
        var index = shelves.FindIndex(s => s.IsMouseOver);
        if (shelves.Count > 0) shelves[Math.Max(0, index)].ShowPage(page, ms);
    }
}
