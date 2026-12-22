using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json;
using System.Windows.Interop;
namespace Knotch;

internal sealed partial class KnotchApp
{
    List<string> Paths => prefs.Trays[prefs.Tray];
    FileSystemWatcher? watcher;
    int trayVersion, clipVersion;
    void StartWatcher()
    {
        watcher?.Dispose(); watcher = null;
        if (!Directory.Exists(prefs.WatchFolder)) return;
        try
        {
            watcher = new FileSystemWatcher(prefs.WatchFolder);
            void Added(object? sender, FileSystemEventArgs e) => Dispatcher.BeginInvoke(() =>
            {
                if (watcher == sender && File.Exists(e.FullPath)) Collect([e.FullPath]);
            });
            watcher.Created += Added; watcher.Renamed += Added; watcher.EnableRaisingEvents = true;
        }
        catch (Exception e) { Balloon("Folder unavailable", e.Message); }
    }
    void Collect(IEnumerable<string> files)
    {
        foreach (var path in files.Reverse())
        {
            Paths.RemoveAll(p => string.Equals(p, path, StringComparison.OrdinalIgnoreCase));
            Paths.Insert(0, path);
        }
        TrayChanged();
    }
    void TrayChanged() { trayVersion++; Dirty(); }
    void AddFiles()
    {
        var pick = new Microsoft.Win32.OpenFileDialog { Multiselect = true };
        if (pick.ShowDialog() == true) Collect(pick.FileNames);
    }
    void Accept(IDataObject data)
    {
        try
        {
            if (data.GetData(DataFormats.FileDrop) is string[] files) Collect(files);
            else if (data.GetData(DataFormats.UnicodeText) is string text) SaveSnippet(text);
        }
        catch (Exception e) { Balloon("Couldn’t add item", e.Message); }
    }
    string Generated(string name, string ext)
    {
        string dir = Directory.CreateDirectory(Path.Combine(root, "Tray Files")).FullName;
        return Path.Combine(dir, $"{name} {DateTime.Now:yyyy-MM-dd HH-mm-ss-fff}-{Guid.NewGuid().ToString()[..4]}.{ext}");
    }
    void SaveSnippet(string text)
    {
        var file = Generated("Snippet", "txt"); File.WriteAllText(file, text); Collect([file]);
    }
    async void Archive()
    {
        var files = Paths.Where(File.Exists).ToArray();
        if (files.Length == 0) { Balloon("File Tray", "Add files to create a ZIP."); return; }
        var path = Generated("Tray", "zip");
        var trayName = prefs.Tray;
        try
        {
            await Task.Run(() =>
            {
                using var zip = ZipFile.Open(path, ZipArchiveMode.Create);
                foreach (var file in files)
                {
                    string name = Path.GetFileName(file);
                    for (int n = 2; zip.GetEntry(name) != null; n++) name = $"{n} {Path.GetFileName(file)}";
                    zip.CreateEntryFromFile(file, name);
                }
            });
            prefs.Trays[trayName].Insert(0, path); TrayChanged(); Balloon("ZIP created", Path.GetFileName(path));
        }
        catch (Exception e) { Balloon("Couldn’t compress files", e.Message); }
    }
    static void CopyText(string text)
    {
        try { Clipboard.SetText(text); } catch (System.Runtime.InteropServices.ExternalException) { }
    }
    FrameworkElement TrayView(int page, Action<int>? change, bool compact)
    {
        var grid = Cells(5);
        var title = Txt("", 13, White, true);
        Button prev = null!, next = null!;
        prev = Glyph("\uE76B", "Previous page", () => Move(-1), 28, 13);
        next = Glyph("\uE76C", "Next page", () => Move(1), 28, 13);
        var bar = Line(title, Row(prev, next, Glyph("\uE710", "Add files", AddFiles, 28, 14, Tile), Glyph("\uE8B7", "Manage trays", () => ShowSection("File Tray"), 28, 14)), Glyph("\uE7B8", "ZIP files", Archive, 28, 14));
        var panel = Col(bar.Space(0, 0, 0, 6), grid);
        int seen = -1;
        void Move(int offset)
        {
            int target = Math.Clamp(page + offset, 0, Math.Max(0, (Paths.Count - 1) / 10));
            if (target == page) return;
            if (change != null) change(target); else { page = target; Refresh(); }
        }
        void Refresh()
        {
            seen = trayVersion; grid.Children.Clear();
            var paths = Paths.OrderByDescending(p => prefs.Pins.Contains(p)).ToArray();
            int pages = Math.Max(1, (paths.Length + 9) / 10);
            page = Math.Min(page, pages - 1);
            title.Text = $"{Truncate(prefs.Tray, 22)}   {page + 1} / {pages}";
            prev.IsEnabled = page > 0; next.IsEnabled = page + 1 < pages;
            if (paths.Length == 0)
            {
                grid.Columns = 1; grid.Children.Add(Btn(Col(Icon("\uE896", 26, Blue).Center(), Txt("Drop files or text here, or click to browse", 13, Soft).Space(0, 9)), AddFiles, double.NaN, 174, "#10FFFFFF")); return;
            }
            grid.Columns = 5;
            foreach (var path in paths.Skip(page * 10).Take(10))
            {
                bool pin = prefs.Pins.Contains(path);
                var info = Txt(Path.GetFileName(path), 11, White, true); info.Width = 78; info.TextAlignment = TextAlignment.Center;
                var card = Box(Col(Icon(pin ? "\uE718" : Directory.Exists(path) ? "\uE8B7" : "\uE8A5", 25, pin ? Orange : Blue).Center(), info.Space(0, 7)), "#17FFFFFF", 13, 6).Space(3, 3, 3, 3);
                if (!pin && IsImage(path)) LoadThumbnail(card, path);
                card.Height = compact ? 82 : 89; card.Child.SetValue(FrameworkElement.VerticalAlignmentProperty, VerticalAlignment.Center);
                card.Cursor = Cursors.Hand; card.ToolTip = path;
                var menu = new ContextMenu(); card.ContextMenu = menu;
                void Item(string name, Action click) { var entry = new MenuItem { Header = name }; entry.Click += (_, _) => click(); menu.Items.Add(entry); }
                void Reveal() => Launch("explorer.exe", "/select,\"" + path + "\"");
                if (IsImage(path) || Path.GetExtension(path).ToLowerInvariant() is ".txt" or ".md" or ".log" or ".csv")
                    Item("Quick preview", () => Preview(path));
                if (IsImage(path))
                {
                    Item("Convert to PNG", () => _ = ConvertImage(path, false));
                    Item("Convert to JPEG", () => _ = ConvertImage(path, true));
                }
                Item("Show in Explorer", Reveal); Item("Copy path", () => CopyText(path));
                Item(pin ? "Unpin" : "Pin", () => { if (pin) prefs.Pins.Remove(path); else prefs.Pins.Add(path); TrayChanged(); });
                Item("Remove from tray", () => { Paths.Remove(path); prefs.Pins.Remove(path); TrayChanged(); });
                Point? start = null;
                card.MouseLeftButtonDown += (_, e) => { start = e.GetPosition(card); if (e.ClickCount == 2) Reveal(); };
                card.MouseLeftButtonUp += (_, _) => start = null;
                card.MouseMove += (_, e) =>
                {
                    if (e.LeftButton != MouseButtonState.Pressed || start == null || (e.GetPosition(card) - start.Value).Length < 5) return;
                    start = null; var data = new DataObject(); data.SetFileDropList(new() { path });
                    DragDrop.DoDragDrop(card, data, DragDropEffects.Copy);
                };
                grid.Children.Add(card);
            }
        }
        panel.PreviewMouseWheel += (_, e) => { Move(e.Delta > 0 ? -1 : 1); e.Handled = true; };
        Watch(panel, () => { if (seen != trayVersion) Refresh(); }, 120);
        return panel;
    }

    sealed record Clip(string Text, string[]? Files = null, byte[]? Image = null, bool Pinned = false);
    List<Clip> clips = new();
    uint sequence;
    string ClipFile => Path.Combine(root, "clips.dat");
    void ReadClips()
    {
        sequence = Native.GetClipboardSequenceNumber();
        if (!prefs.RememberClips || !File.Exists(ClipFile)) return;
        try { clips = JsonSerializer.Deserialize<List<Clip>>(ProtectedData.Unprotect(File.ReadAllBytes(ClipFile), null, DataProtectionScope.CurrentUser)) ?? new(); }
        catch (Exception e) { Balloon("Clipboard unavailable", e.Message); }
    }
    void ClipsChanged()
    {
        clipVersion++;
        try
        {
            if (!prefs.RememberClips) { File.Delete(ClipFile); return; }
            File.WriteAllBytes(ClipFile + ".tmp", ProtectedData.Protect(JsonSerializer.SerializeToUtf8Bytes(clips), null, DataProtectionScope.CurrentUser));
            File.Move(ClipFile + ".tmp", ClipFile, true);
        }
        catch (Exception e) { Balloon("Couldn’t update clipboard storage", e.Message); }
    }
    void ReadClipboard()
    {
        var id = Native.GetClipboardSequenceNumber(); if (id == sequence) return;
        try
        {
            Native.GetWindowThreadProcessId(Native.GetClipboardOwner(), out int pid);
            if (pid <= 0 || pid == Environment.ProcessId) { sequence = id; return; }
            using var process = Process.GetProcessById(pid);
            if (prefs.Excluded.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                .Any(s => process.ProcessName.Contains(s, StringComparison.OrdinalIgnoreCase))) { sequence = id; return; }
            var data = Clipboard.GetDataObject(); if (data == null) return;
            sequence = id;
            if (data.GetDataPresent("ExcludeClipboardContentFromMonitorProcessing") || data.GetDataPresent("CanIncludeInClipboardHistory") || data.GetDataPresent("Clipboard Viewer Ignore")) return;
            Clip clip;
            if (data.GetData(DataFormats.FileDrop) is string[] paths && paths.Length > 0) clip = new(string.Join("\n", paths), paths);
            else if (data.GetData(DataFormats.UnicodeText) is string text && text.Length is > 0 and < 100000) clip = new(text);
            else if (Clipboard.GetImage() is BitmapSource img && img.PixelWidth * (long)img.PixelHeight <= 4000000)
            {
                var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(img)); using var buffer = new MemoryStream(); encoder.Save(buffer);
                if (buffer.Length > 2000000) return;
                clip = new($"Image {img.PixelWidth} × {img.PixelHeight}", null, buffer.ToArray());
            }
            else return;
            if (id != Native.GetClipboardSequenceNumber()) return;
            if (clip.Image == null)
            {
                if (clips.Any(c => c.Pinned && c.Text == clip.Text)) return;
                clips.RemoveAll(c => c.Text == clip.Text);
            }
            clips.Insert(0, clip); clips = clips.OrderByDescending(c => c.Pinned).Take(30).ToList(); ClipsChanged();
        }
        catch (Exception) {/* The clipboard can be locked briefly by its owner. */}
    }
    FrameworkElement ClipsView(bool compact)
    {
        var list = Cells(compact ? 3 : 1); var search = Field(); int seen = -1; string query = "";
        var title = Line(Txt("Clipboard", 15, White, true), Row(Btn("Clear unpinned", () => { clips.RemoveAll(c => !c.Pinned); ClipsChanged(); }, 116, 28), Glyph("\uE713", "Clipboard settings", () => ShowSection("Clipboard"), 30, 14)));
        var panel = Col(title);
        if (!compact) { panel.Children.Add(search.Space(0, 8, 0, 6)); var scroll = Scroll(list); scroll.Height = 264; panel.Children.Add(scroll); }
        else panel.Children.Add(list.Space(0, 8));
        Watch(panel, () =>
        {
            if (seen == clipVersion && query == search.Text) return;
            query = search.Text; seen = clipVersion; list.Children.Clear();
            foreach (var c in clips.OrderByDescending(x => x.Pinned).Where(x => x.Text.Contains(query, StringComparison.OrdinalIgnoreCase)).Take(compact ? 3 : 30))
            {
                var label = Txt(Truncate(c.Text.Replace('\n', ' '), compact ? 48 : 50), 12); label.TextWrapping = TextWrapping.Wrap;
                void Copy()
                {
                    try
                    {
                        if (c.Files != null) { var paths = new System.Collections.Specialized.StringCollection(); paths.AddRange(c.Files); Clipboard.SetFileDropList(paths); }
                        else if (c.Image != null) Clipboard.SetImage(Decode(c.Image)); else Clipboard.SetText(c.Text);
                        sequence = Native.GetClipboardSequenceNumber(); Balloon("Clipboard", "Copied.");
                    }
                    catch (Exception e) { Balloon("Clipboard busy", e.Message); }
                }
                var item = Btn(label, Copy, double.NaN, compact ? 72 : 40, Clear, "Copy");
                var actions = Row(Glyph("\uE718", c.Pinned ? "Unpin" : "Pin", () => { if (clips.IndexOf(c) is int i && i >= 0) clips[i] = c with { Pinned = !c.Pinned }; ClipsChanged(); }, 26, 12, c.Pinned ? Tile : Clear),
                    Glyph("\uE74D", "Remove", () => { clips.Remove(c); ClipsChanged(); }, 26, 12));
                list.Children.Add(Box(compact ? Col(item, actions.Center()) : Line(item, actions), Gray, 12, 4).Space(2, 2, 2, 2));
            }
            list.Columns = list.Children.Count == 0 ? 1 : compact ? 3 : 1;
            if (list.Children.Count == 0) list.Children.Add(Btn(prefs.ClipboardOn ? "Clipboard settings · No matches" : "Enable clipboard history", () => ShowSection("Clipboard"), double.NaN, 68));
        }, 160);
        return panel;
    }
}
