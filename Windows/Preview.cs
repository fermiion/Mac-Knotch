namespace Knotch;

internal sealed partial class KnotchApp
{
    static bool IsImage(string path) => Path.GetExtension(path).ToLowerInvariant() is ".png" or ".jpg" or ".jpeg" or ".bmp" or ".tiff" or ".gif";
    static BitmapSource LoadImage(string file, int width = 0)
    {
        using var input = File.OpenRead(file);
        var image = new BitmapImage();
        image.BeginInit(); image.CacheOption = BitmapCacheOption.OnLoad;
        if (width > 0) image.DecodePixelWidth = width;
        image.StreamSource = input; image.EndInit(); image.Freeze(); return image;
    }
    static async void LoadThumbnail(Border card, string path)
    {
        try
        {
            var bitmap = await Task.Run(() => LoadImage(path, 100));
            if (card.Child is StackPanel stack)
            {
                stack.Children.RemoveAt(0);
                stack.Children.Insert(0, new Image { Source = bitmap, Width = 54, Height = 39, Stretch = Stretch.Uniform });
            }
        }
        catch (Exception e) { Debug.WriteLine(e); }
    }
    async void Preview(string path)
    {
        try
        {
            FrameworkElement content;
            if (IsImage(path)) content = new Image { Source = await Task.Run(() => LoadImage(path, 1400)), Stretch = Stretch.Uniform };
            else
            {
                var text = await Task.Run(() =>
                {
                    using var reader = File.OpenText(path);
                    char[] buffer = new char[32000]; return new string(buffer, 0, reader.ReadBlock(buffer, 0, buffer.Length));
                });
                var preview = Field(text, true); preview.IsReadOnly = true; content = preview;
            }
            var win = new Window
            {
                Title = Path.GetFileName(path),
                Width = 620,
                Height = 430,
                Content = content,
                Background = Paint(Ink),
                WindowStartupLocation = WindowStartupLocation.CenterScreen,
                Topmost = true
            };
            win.KeyDown += (_, e) => { if (e.Key == Key.Escape) win.Close(); }; win.Show();
        }
        catch (Exception e) { Balloon("Preview unavailable", e.Message); }
    }
    async Task ConvertImage(string path, bool jpeg)
    {
        string result = Generated("Converted", jpeg ? "jpg" : "png");
        try
        {
            await Task.Run(() =>
            {
                BitmapEncoder encoder = jpeg ? new JpegBitmapEncoder { QualityLevel = 95 } : new PngBitmapEncoder();
                encoder.Frames.Add(BitmapFrame.Create(LoadImage(path)));
                using var output = File.Create(result); encoder.Save(output);
            });
            Collect([result]); Balloon("Image added to tray", Path.GetFileName(result));
        }
        catch (Exception e) { Balloon("Conversion failed", e.Message); }
    }
}
