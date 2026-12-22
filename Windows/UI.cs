global using System;
global using System.Collections.Generic;
global using System.Diagnostics;
global using System.IO;
global using System.Linq;
global using System.Threading.Tasks;
global using System.Windows;
global using System.Windows.Controls;
global using System.Windows.Controls.Primitives;
global using System.Windows.Input;
global using System.Windows.Media;
global using System.Windows.Media.Imaging;
global using System.Windows.Threading;
global using static Knotch.UI;
global using Forms = System.Windows.Forms;
using System.Windows.Media.Animation;
using System.Windows.Automation;

namespace Knotch;

internal static class UI
{
    public const string Ink = "#18181A", Tile = "#25FFFFFF", Orange = "#FFAA62", Soft = "#B1B1B7",
        White = "#FAFAFC", Gray = "#28282B", Clear = "Transparent", Pink = "#F69891", Blue = "#A2C9E7", Mint = "#98D4BD";
    public static readonly Dictionary<string, string> Symbols = new()
    {
        ["Now Playing"] = "\uE8D6",
        ["Audio"] = "\uE767",
        ["File Tray"] = "\uE8B7",
        ["Floating Tray"] = "\uE8A7",
        ["Calendar"] = "\uE787",
        ["Notes"] = "\uE70B",
        ["Camera"] = "\uE722",
        ["Clipboard"] = "\uE77F",
        ["System Stats"] = "\uE9D9",
        ["Launcher"] = "\uE721",
        ["Pomodoro"] = "\uE916",
        ["Clock"] = "\uE823",
        ["Calculator"] = "\uE8EF",
        ["Stay Awake"] = "\uE7C9",
        ["Settings"] = "\uE713",
        ["Command Center"] = "\uECA5",
        ["Live Activities"] = "\uE9D9",
        ["General"] = "\uE713",
        ["Home widgets"] = "\uE80F",
        ["Shortcuts"] = "\uE765",
        ["Tasks"] = "\uE73A",
        ["Breather"] = "\uE81E",
        ["Teleprompter"] = "\uE8C8",
        ["Action Ring"] = "\uE7C1",
        ["Screenshot"] = "\uE722",
        ["Text Capture"] = "\uE8C1",
        ["Record Screen"] = "\uE7C8",
        ["Voice Memo"] = "\uE720",
        ["Window Snap"] = "\uE8A9",
        ["Desk Clock"] = "\uE823",
        ["Emoji"] = "\uE899",
        ["QR Code"] = "\uED14",
        ["Pick Color"] = "\uE8D3",
        ["Media & tools"] = "\uE8D6",
        ["Shelf"] = "\uE80F",
        ["Widgets"] = "\uECA5"
    };
    public static string Symbol(string tool) => Symbols.GetValueOrDefault(tool, "\uE8B7");
    public static string Accent(string name) => name switch
    {
        "Now Playing" or "Calendar" or "Voice Memo" or "Record Screen" => Pink,
        "Audio" or "File Tray" or "Floating Tray" or "Camera" => Blue,
        "Clipboard" or "System Stats" or "Breather" => Mint,
        "Notes" or "Calculator" => "#EBCF8C",
        "Pomodoro" or "Stay Awake" => Orange,
        _ => "#C9C8DF"
    };
    static readonly Dictionary<string, SolidColorBrush> brushes = new();
    public static SolidColorBrush Paint(string code)
    {
        if (!brushes.TryGetValue(code, out var b))
        {
            b = new((Color)ColorConverter.ConvertFromString(code)); b.Freeze(); brushes.Add(code, b);
        }
        return b;
    }
    public static Brush Glass(bool solid = false) => solid ? Paint("#27272A") :
        new LinearGradientBrush(Paint("#F338393E").Color, Paint("#EA1A1B20").Color, 67);
    public static BitmapSource Picture(string name) => new BitmapImage(new Uri("pack://application:,,,/" + name));
    public static BitmapImage Decode(byte[] data, int size = 0)
    {
        using var stream = new MemoryStream(data);
        var image = new BitmapImage(); image.BeginInit(); image.CacheOption = BitmapCacheOption.OnLoad;
        if (size > 0) image.DecodePixelWidth = size;
        image.StreamSource = stream; image.EndInit(); image.Freeze(); return image;
    }
    public static TextBlock Txt(string label, double size = 13, string color = White, bool bold = false) =>
        new()
        {
            Text = label,
            FontSize = size,
            Foreground = Paint(color),
            FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal,
            VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis
        };
    public static TextBlock Icon(string glyph, double size = 16, string color = White)
    {
        var t = Txt(glyph, size, color); t.FontFamily = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets");
        t.HorizontalAlignment = HorizontalAlignment.Center; return t;
    }
    public static TextBlock Caption(string text)
    {
        var t = Txt(text, 12, Soft); t.TextWrapping = TextWrapping.Wrap; t.Margin = new Thickness(4, 7, 4, 7); return t;
    }
    public static T Space<T>(this T obj, double l, double t = 0, double r = 0, double b = 0) where T : FrameworkElement
    {
        obj.Margin = new Thickness(l, t, r, b); return obj;
    }
    public static T Center<T>(this T obj) where T : FrameworkElement { obj.HorizontalAlignment = HorizontalAlignment.Center; return obj; }
    public static Border Box(UIElement child, string bg = Gray, double radius = 16, double pad = 0) =>
        new() { Background = Paint(bg), CornerRadius = new CornerRadius(radius), Padding = new Thickness(pad), Child = child };
    public static StackPanel Col(params UIElement[] kids)
    {
        var panel = new StackPanel(); foreach (var child in kids) panel.Children.Add(child); return panel;
    }
    public static StackPanel Row(params UIElement[] kids)
    {
        var panel = Col(kids); panel.Orientation = Orientation.Horizontal; return panel;
    }
    public static UniformGrid Cells(int cols, params UIElement[] kids)
    {
        var p = new UniformGrid { Columns = cols }; foreach (var c in kids) p.Children.Add(c); return p;
    }
    public static DockPanel Line(UIElement content, UIElement? end = null, UIElement? start = null)
    {
        var panel = new DockPanel();
        if (start != null) { DockPanel.SetDock(start, Dock.Left); panel.Children.Add(start); }
        if (end != null) { DockPanel.SetDock(end, Dock.Right); panel.Children.Add(end); }
        panel.Children.Add(content); return panel;
    }
    public static ScrollViewer Scroll(UIElement child) => new()
    {
        Content = child,
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        CanContentScroll = false
    };
    public static TextBox Field(string value = "", bool multiline = false) =>
        new()
        {
            Text = value,
            AcceptsReturn = multiline,
            MinHeight = 34,
            FontSize = 14,
            VerticalContentAlignment = multiline ? VerticalAlignment.Top : VerticalAlignment.Center,
            TextWrapping = multiline ? TextWrapping.Wrap : TextWrapping.NoWrap,
            VerticalScrollBarVisibility = multiline ? ScrollBarVisibility.Auto : ScrollBarVisibility.Hidden,
            Padding = new Thickness(9, 5, 9, 5),
            Background = Paint("#19191C"),
            CaretBrush = Brushes.White,
            Foreground = Paint(White),
            BorderBrush = Paint("#36FFFFFF"),
            SelectionBrush = Paint("#AC6B35")
        };
    public static Button Btn(object content, Action action, double width = double.NaN, double height = 34, string bg = Tile, string hint = "")
    {
        var b = new Button
        {
            Content = content is string text ? Txt(text, 13, White, true) : content,
            Width = width,
            Height = height,
            Foreground = Paint(White),
            Cursor = Cursors.Hand,
            Background = Paint(bg),
            BorderThickness = new Thickness(0),
            Padding = new Thickness(5, 0, 5, 0),
            RenderTransformOrigin = new Point(.5, .5),
            RenderTransform = new ScaleTransform(1, 1)
        };
        if (hint != "") { b.ToolTip = hint; AutomationProperties.SetName(b, hint); }
        else if (content is string name) AutomationProperties.SetName(b, name);
        b.Click += (_, _) => action();
        return b;
    }
    public static Button Glyph(string symbol, string label, Action action, double size = 32, double font = 16, string bg = Clear) =>
        Btn(Icon(symbol, font), action, size, size, bg, label);
    public static Slider Bar(double value, Action<double> changed, string label = "Volume")
    {
        var slider = new Slider
        {
            Minimum = 0,
            Maximum = 1,
            Value = Math.Clamp(value, 0, 1),
            SmallChange = .04,
            LargeChange = .1,
            IsMoveToPointEnabled = true,
            Height = 26,
            VerticalAlignment = VerticalAlignment.Center
        };
        AutomationProperties.SetName(slider, label);
        void Update(MouseEventArgs e)
        {
            var width = slider.ActualWidth - 23;
            if (width > 0) slider.Value = Math.Clamp((e.GetPosition(slider).X - 11.5) / width, 0, 1);
        }
        slider.PreviewMouseLeftButtonDown += (_, e) =>
        {
            slider.Focus();
            if (slider.CaptureMouse()) { Update(e); e.Handled = true; }
        };
        slider.PreviewMouseMove += (_, e) =>
        {
            if (slider.IsMouseCaptured && e.LeftButton == MouseButtonState.Pressed) Update(e);
        };
        slider.PreviewMouseLeftButtonUp += (_, e) =>
        {
            if (slider.IsMouseCaptured) { Update(e); slider.ReleaseMouseCapture(); e.Handled = true; }
        };
        slider.ValueChanged += (_, e) => changed(e.NewValue);
        return slider;
    }
    public static void Fade(FrameworkElement element)
    {
        if (!SystemParameters.ClientAreaAnimation) return;
        element.BeginAnimation(UIElement.OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(155)));
    }
    // Stop timers when a page gets replaced or a tool closes.
    public static void Watch(FrameworkElement view, Action tick, int ms = 400)
    {
        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(ms) };
        timer.Tick += (_, _) => tick(); view.Loaded += (_, _) => { tick(); timer.Start(); }; view.Unloaded += (_, _) => timer.Stop();
    }
    public static void Launch(string file, string arguments = "")
    {
        try { Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true }); }
        catch (Exception e) { MessageBox.Show(e.Message, "Mac Knotch"); }
    }
    public static string Stamp(double sec) => $"{(int)Math.Max(0, sec) / 60}:{(int)Math.Max(0, sec) % 60:00}";
    public static string Truncate(string value, int n) => value.Length > n ? value[..n] + "…" : value;
}
