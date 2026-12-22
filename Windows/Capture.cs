using NAudio.Wave;
using Windows.Media.Ocr;
using Windows.Storage;
using Windows.Graphics.Imaging;
using QRCoder;
using ZXing;
namespace Knotch;

internal sealed partial class KnotchApp
{
    readonly object memoLock = new();
    WaveInEvent? recording;
    WaveFileWriter? writer;
    string recordingFile = "";
    void StopMemo()
    {
        var input = recording; recording = null;
        if (input == null) return;
        try { input.StopRecording(); } catch (Exception e) { Debug.WriteLine(e); }
        input.Dispose(); lock (memoLock) { writer?.Dispose(); writer = null; }
        if (File.Exists(recordingFile)) Collect([recordingFile]);
    }
    void StartMemo()
    {
        try
        {
            var input = new WaveInEvent { WaveFormat = new WaveFormat(44100, 1) };
            recordingFile = Generated("Memo", "wav");
            recording = input;
            writer = new WaveFileWriter(recordingFile, input.WaveFormat);
            input.DataAvailable += (_, e) =>
            {
                try { lock (memoLock) if (recording == input) writer?.Write(e.Buffer, 0, e.BytesRecorded); }
                catch (Exception error) { Dispatcher.BeginInvoke(() => { if (input == recording) { StopMemo(); Balloon("Memo failed", error.Message); } }); }
            };
            input.RecordingStopped += (_, e) => Dispatcher.BeginInvoke(() => { if (recording == input) { StopMemo(); if (e.Exception != null) Balloon("Memo failed", e.Exception.Message); } });
            input.StartRecording();
        }
        catch (Exception e) { StopMemo(); Balloon("Microphone unavailable", e.Message); }
    }
    FrameworkElement Memo()
    {
        var button = Btn("Record", () => { if (recording == null) StartMemo(); else StopMemo(); });
        Watch(button, () => button.Content = recording == null ? "Record" : "Stop and save");
        return Col(button, Caption("Uses the default microphone. Closing the panel stops recording and saves a WAV in your tray."));
    }
    static string? ImageFile()
    {
        var d = new Microsoft.Win32.OpenFileDialog { Filter = "Images|*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff" };
        return d.ShowDialog() == true ? d.FileName : null;
    }
    FrameworkElement TextCapture()
    {
        var result = Field("", true); result.Height = 217;
        var state = Caption("Choose an image containing text.");
        async void Read()
        {
            var path = ImageFile(); if (path == null) return;
            try
            {
                state.Text = "Reading…";
                var engine = OcrEngine.TryCreateFromUserProfileLanguages();
                if (engine == null) { state.Text = "Install a Windows OCR language first."; return; }
                var file = await StorageFile.GetFileFromPathAsync(path);
                using var stream = await file.OpenReadAsync();
                var decoder = await global::Windows.Graphics.Imaging.BitmapDecoder.CreateAsync(stream);
                double scale = Math.Min(1, OcrEngine.MaxImageDimension / (double)Math.Max(decoder.PixelWidth, decoder.PixelHeight));
                var transform = new BitmapTransform { ScaledWidth = (uint)(decoder.PixelWidth * scale), ScaledHeight = (uint)(decoder.PixelHeight * scale) };
                using var bitmap = await decoder.GetSoftwareBitmapAsync(BitmapPixelFormat.Bgra8, BitmapAlphaMode.Premultiplied, transform,
                    ExifOrientationMode.RespectExifOrientation, ColorManagementMode.DoNotColorManage);
                result.Text = (await engine.RecognizeAsync(bitmap)).Text;
                state.Text = result.Text.Length == 0 ? "No text detected." : "Text recognized on this PC.";
            }
            catch (Exception e) { state.Text = e.Message; }
        }
        return Col(Cells(2, Btn("Open image", Read), Btn("Copy text", () => CopyText(result.Text))), state, result);
    }
    FrameworkElement QRCode()
    {
        var input = Field(); var image = new Image { Width = 196, Height = 196 }; var state = Caption("Enter text or select a barcode image.");
        void Create()
        {
            if (input.Text.Length == 0) return;
            try
            {
                using var data = QRCodeGenerator.GenerateQrCode(input.Text, QRCodeGenerator.ECCLevel.M);
                using var code = new PngByteQRCode(data);
                var bytes = code.GetGraphic(8); image.Source = Decode(bytes);
                var path = Generated("QR", "png"); File.WriteAllBytes(path, bytes); Collect([path]); state.Text = "Added PNG to File Tray.";
            }
            catch (Exception e) { state.Text = e.Message; }
        }
        async void Scan()
        {
            var file = ImageFile(); if (file == null) return;
            try
            {
                var pic = Decode(await File.ReadAllBytesAsync(file), 1200); image.Source = pic;
                var pixels = new FormatConvertedBitmap(pic, PixelFormats.Bgra32, null, 0);
                int w = pixels.PixelWidth, h = pixels.PixelHeight;
                byte[] raw = new byte[checked(w * h * 4)]; pixels.CopyPixels(raw, w * 4, 0);
                var result = await Task.Run(() => new BarcodeReaderGeneric().Decode(raw, w, h, RGBLuminanceSource.BitmapFormat.BGRA32));
                input.Text = result?.Text ?? ""; state.Text = result == null ? "No barcode found." : "Decoded. Select text to copy.";
            }
            catch (Exception e) { state.Text = e.Message; }
        }
        return Col(input, Cells(2, Btn("Create QR", Create), Btn("Scan image", Scan)).Space(0, 8), state, image);
    }
}
