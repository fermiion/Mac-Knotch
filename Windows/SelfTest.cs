namespace Knotch;

internal sealed partial class KnotchApp
{
    static string Results => Directory.CreateDirectory(Path.Combine(Environment.CurrentDirectory, "smoke-results")).FullName;
    static void Report(string text) => File.AppendAllText(Path.Combine(Results, "checks.txt"), text + "\n");
    static IEnumerable<T> Visuals<T>(DependencyObject root) where T : DependencyObject
    {
        for (int i = 0; i < VisualTreeHelper.GetChildrenCount(root); i++)
        {
            var child = VisualTreeHelper.GetChild(root, i);
            if (child is T found) yield return found;
            foreach (var item in Visuals<T>(child)) yield return item;
        }
    }
    static void Click(Window w, string name)
    {
        w.UpdateLayout();
        var b = Visuals<Button>(w).FirstOrDefault(b => b.IsVisible && b.IsEnabled && System.Windows.Automation.AutomationProperties.GetName(b) == name)
            ?? throw new InvalidOperationException("Missing button " + name);
        b.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        Report("Clicked " + name);
    }
    static void Capture(Window window, string name)
    {
        window.UpdateLayout();
        var visual = (FrameworkElement)window.Content;
        var bitmap = new RenderTargetBitmap((int)Math.Ceiling(visual.ActualWidth * 2), (int)Math.Ceiling(visual.ActualHeight * 2), 192, 192, PixelFormats.Pbgra32);
        bitmap.Render(visual);
        var png = new PngBitmapEncoder(); png.Frames.Add(BitmapFrame.Create(bitmap));
        using var file = File.Create(Path.Combine(Results, name + ".png")); png.Save(file);
        Report("Rendered " + name);
    }
    async void SelfTest()
    {
        int exit = 1;
        try
        {
            Report("Windows " + Environment.OSVersion + " · " + Version);
            var library = Path.Combine(root, "library.json");
            File.WriteAllText(library, """{"Notes":"Keep me","Tray":"Missing","Tiles":["Audio"],"Home":null,"Speed":0}""");
            var repaired = Preferences.Load(root, Widgets, Catalog, out _, out _);
            if (repaired.Tiles.Count != 8 || repaired.Home.Count == 0 || repaired.Speed <= 0 ||
                !repaired.Trays.ContainsKey(repaired.Tray) || repaired.Notes != "Keep me") throw new Exception("Library repair");
            File.WriteAllText(library, "{broken");
            Preferences.Load(root, Widgets, Catalog, out var warning, out _);
            if (warning == null || File.ReadAllText(Directory.GetFiles(root, "library-recovery-*").Single()) != "{broken")
                throw new Exception("Library recovery");
            Report("Verified incomplete library repair and recovery copy");
            prefs.Reduce = true;
            foreach (var name in sections) { ShowSection(name); dashboard.UpdateLayout(); Report("Opened " + name); }
            var tracks = Playlist.Upcoming("Afterglow", [
                ("Afterglow","https://www.youtube.com/watch?v=a&list=one&index=1"),
                ("Unrelated","https://youtube.com/watch?v=x&list=two&index=2"),
                ("Suggestion","https://youtube.com/watch?v=y"),
                ("Daybreak","https://youtube.com/watch?v=b&list=one&index=2")]);
            if (!tracks.SequenceEqual(new[] { "Daybreak" })) throw new Exception("YouTube playlist matching");
            Report("Verified indexed playlist matching");
            ReadStats(); ToggleTimer(); if (!finish.HasValue) throw new Exception("Timer"); ResetTimer();
            var demo = Enumerable.Range(1, 12).Select(i => Path.Combine(root, $"File {i}.txt")).ToArray();
            foreach (var f in demo) File.WriteAllText(f, "Sample");
            var data = new DataObject(); data.SetData(DataFormats.FileDrop, demo); Accept(data); Accept(data);
            if (Paths.Count != 12) throw new Exception("Tray duplicates");
            var testImage = Path.Combine(root, "sample.png");
            var png = new PngBitmapEncoder(); png.Frames.Add(BitmapFrame.Create(Picture("logo.png")));
            using (var output = File.Create(testImage)) png.Save(output);
            await ConvertImage(testImage, true);
            if (Paths.Count != 13 || !Paths[0].EndsWith(".jpg") || LoadImage(Paths[0]).PixelWidth == 0) throw new Exception("Image conversion");
            Paths.RemoveAt(0);
            Report("Converted a tray image to JPEG");
            clips.Add(new("Sample text")); prefs.RememberClips = true; ClipsChanged(); clips.Clear(); ReadClips();
            if (clips.Count != 1) throw new Exception("Clipboard round trip");
            clips.Clear(); prefs.RememberClips = false; ClipsChanged();
            music.Local = true; music.Index = 0; music.Title = "Afterglow"; music.Artist = "Sample playlist"; music.Source = "Local";
            music.Duration = 238; music.Queue = ["Afterglow.mp3", "Harbour Lights.mp3", "Daybreak.mp3", "Low Tide.mp3"];
            ShowSection("Live Activities"); await Task.Delay(240); Capture(dashboard, "dashboard");
            var shelf = shelves.First();
            prefs.StartPage = "Widgets";
            Open("Shelf"); await Task.Delay(120);
            if (!Visuals<TextBlock>(shelf).Any(t => t.Text == "Launcher")) throw new Exception("Shelf start page");
            prefs.StartPage = "Shelf";
            ShowSection("Home widgets"); Click(dashboard, "Work preset"); Click(dashboard, "Move right");
            if (!prefs.Home.SequenceEqual(new[] { "Pomodoro", "Now Playing", "Notes" })) throw new Exception("Widget order");
            Click(dashboard, "Reset layout"); shelf.Collapse();
            Report("Verified shelf start page, presets and reordering");
            music.Playing = true;
            ToggleTimer();
            if (!shelf.HasCompanion) throw new Exception("Missing music activity");
            Click(shelf, "Now Playing activity");
            if (shelf.HasCompanion) throw new Exception("Companion remained visible");
            ResetTimer(); music.Playing = false;
            shelf.ShowPage("Shelf"); await Task.Delay(160); Click(shelf, "Up Next"); await Task.Delay(100);
            if (!Visuals<TextBlock>(shelf).Any(t => t.Text == "Daybreak")) throw new Exception("Missing next track");
            Capture(shelf, "queue");
            foreach (var page in new[] { "Widgets", "Clipboard", "File Tray" })
            {
                shelf.ShowPage(page); await Task.Delay(180); Capture(shelf, page.Replace(" ", ""));
            }
            Click(shelf, "Next page"); await Task.Delay(160);
            if (!Visuals<TextBlock>(shelf).Any(t => t.Text == "File 12.txt")) throw new Exception("Paging");
            shelf.Collapse();
            Open("Command Center"); await Task.Delay(220);
            var cc = tools["Command Center"]; Capture(cc, "command");
            Click(cc, "System activity"); Click(cc, "Controls"); Click(cc, "More actions"); Click(cc, "Audio output");
            await Task.Delay(220);
            if (tools.ContainsKey("Command Center")) throw new Exception("Menu did not close");
            Capture(tools["Audio"], "audio"); Click(tools["Audio"], "Close");
            foreach (var tool in new[] { "Now Playing", "Notes", "Tasks", "Calendar", "Pomodoro", "Clock", "System Stats", "Stay Awake", "Launcher", "QR Code", "Text Capture", "Voice Memo", "Window Snap", "Breather", "Teleprompter", "Action Ring", "Floating Tray", "Clipboard" })
            {
                Open(tool); await Task.Delay(60); tools[tool].UpdateLayout(); CloseTool(tool); Report("Opened " + tool);
            }
            Open("Command Center"); Click(tools["Command Center"], "More actions"); Click(tools["Command Center"], "Close Command Center");
            if (tools.ContainsKey("Command Center")) throw new Exception("Close action");
            shelf.Collapse();
            if (!shelf.Settled) throw new Exception("Reduced motion did not settle immediately");
            prefs.Reduce = false;
            prefs.Speed = 1;
            shelf.ShowPage("Widgets"); await Task.Delay(80);
            shelf.Collapse(); await Task.Delay(60);
            shelf.ShowPage("Widgets"); await Task.Delay(1250);
            if (!shelf.Settled || !Visuals<TextBlock>(shelf).Any(t => t.Text == "Launcher"))
                throw new Exception("Animated reopen");
            shelf.Collapse(); await Task.Delay(1150);
            if (!shelf.Settled || Visuals<TextBlock>(shelf).Any(t => t.Text == "Launcher"))
                throw new Exception("Animated close");
            Report("Shelf and shortcut bar settle after rapid reversals");
            prefs.Notes = "Persisted"; Save();
            if (!File.ReadAllText(Path.Combine(root, "library.json")).Contains("Persisted")) throw new Exception("Preferences");
            Report("PASS"); exit = 0;
        }
        catch (Exception e) { Report(e.ToString()); }
        finally
        {
            stopping = true; saveTimer.Stop();
            try { Directory.Delete(root, true); } catch (IOException) { }
            Shutdown(exit);
        }
    }
}
