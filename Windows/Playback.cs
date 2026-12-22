using NAudio.CoreAudioApi;
using Windows.Media.Control;
using System.Runtime.InteropServices;
using Session = Windows.Media.Control.GlobalSystemMediaTransportControlsSession;
using Manager = Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager;

namespace Knotch;

internal sealed class Playback : IDisposable
{
    public Action Refresh = () => { };
    public string Title = "Not playing", Artist = "Start music in a player or browser", Source = "Windows";
    public bool Playing, Local, Repeat, Shuffle;
    public double Duration, Elapsed;
    public BitmapSource? Art;
    public List<string> Queue = new();
    public int Index = -1;
    readonly MediaPlayer player = new();
    Manager? manager;
    Session? current;
    string identity = "";
    bool busy, closed;
    int revision;
    long measured;
    public double Position => Local ? player.Position.TotalSeconds :
        Math.Max(0, Elapsed + (Playing ? (Environment.TickCount64 - measured) / 1000d : 0));
    public Playback()
    {
        player.MediaOpened += (_, _) => { if (Local) { Duration = player.NaturalDuration.HasTimeSpan ? player.NaturalDuration.TimeSpan.TotalSeconds : 0; Refresh(); } };
        player.MediaEnded += (_, _) => { if (!Local) return; if (Repeat) Play(Index); else if (Index + 1 < Queue.Count) Play(Index + 1); else { Playing = false; player.Stop(); Refresh(); } };
        player.MediaFailed += (_, _) => { if (Local) { Playing = false; Artist = "Windows could not play this file"; Refresh(); } };
    }
    public async Task Poll()
    {
        if (Local || busy || closed) return;
        busy = true;
        int request = revision;
        try
        {
            manager ??= await Manager.RequestAsync();
            if (Local || closed || request != revision) return;
            var session = manager.GetCurrentSession();
            if (session == null)
            {
                if (identity.Length > 0 || current != null) Reset();
                return;
            }
            var status = session.GetPlaybackInfo();
            var timeline = session.GetTimelineProperties();
            var info = await session.TryGetMediaPropertiesAsync();
            if (Local || closed || request != revision) return;
            current = session;
            bool play = status.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
            string key = session.SourceAppUserModelId + "\n" + info.Title + "\n" + info.Artist;
            bool change = key != identity;
            Duration = Math.Max(0, (timeline.EndTime - timeline.StartTime).TotalSeconds);
            double elapsed = (timeline.Position - timeline.StartTime).TotalSeconds;
            if (play) elapsed += Math.Clamp((DateTimeOffset.UtcNow - timeline.LastUpdatedTime).TotalSeconds, 0, Duration);
            Elapsed = Math.Clamp(elapsed, 0, Duration);
            measured = Environment.TickCount64;
            if (!change && play == Playing) return;
            Playing = play;
            identity = key;
            Title = string.IsNullOrWhiteSpace(info.Title) ? "Now Playing" : info.Title;
            Source = Truncate(session.SourceAppUserModelId.Split('!').Last().Split('_').First(), 30);
            Artist = string.IsNullOrWhiteSpace(info.Artist) ? Source : info.Artist;
            if (change) Art = null;
            Refresh();
            if (change && info.Thumbnail != null)
            {
                using var stream = await info.Thumbnail.OpenReadAsync();
                if (stream.Size is 0 or > 8000000) return;
                using var input = stream.AsStreamForRead();
                using var data = new MemoryStream();
                await input.CopyToAsync(data);
                if (!closed && !Local && request == revision && identity == key) { Art = Decode(data.ToArray(), 192); Refresh(); }
            }
        }
        catch (Exception ex) { Debug.WriteLine(ex); manager = null; }
        finally { busy = false; }
    }
    void Reset()
    {
        current = null; identity = ""; Art = null; Playing = false; Title = "Not playing"; Artist = "Start music in a player or browser";
        Source = "Windows"; Duration = Elapsed = 0; Refresh();
    }
    public void Follow()
    {
        revision++; Local = false; player.Close(); Reset(); _ = Poll();
    }
    public void Add()
    {
        var picker = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Filter = "Audio files|*.mp3;*.m4a;*.aac;*.wav;*.wma;*.flac;*.mp4" };
        if (picker.ShowDialog() != true) return;
        var start = Queue.Count;
        Queue.AddRange(picker.FileNames);
        if (!Local || Index < 0) Play(start); else Refresh();
    }
    public void Play(int index)
    {
        if (index < 0 || index >= Queue.Count) return;
        revision++; Index = index; Local = true; Source = "Local audio"; current = null; Art = null;
        Title = Path.GetFileNameWithoutExtension(Queue[index]); Artist = Source;
        player.Open(new Uri(Queue[index])); player.Play(); Playing = true; Duration = Elapsed = 0; Refresh();
    }
    public void ToggleShuffle()
    {
        if (!Local) return;
        Shuffle = !Shuffle;
        if (Shuffle)
        {
            var pending = Queue.Skip(Index + 1).ToArray(); Random.Shared.Shuffle(pending);
            Queue.RemoveRange(Index + 1, pending.Length); Queue.AddRange(pending);
        }
        Refresh();
    }
    public async void Transport(int direction = 0)
    {
        if (Local)
        {
            if (direction != 0) { Play((Index + direction + Queue.Count) % Queue.Count); return; }
            if (Playing) player.Pause(); else player.Play();
            Playing = !Playing; Refresh(); return;
        }
        bool handled = false;
        try
        {
            if (current != null) handled = direction switch
            {
                1 => await current.TrySkipNextAsync(),
                -1 => await current.TrySkipPreviousAsync(),
                _ => await current.TryTogglePlayPauseAsync()
            };
        }
        catch (Exception e) { Debug.WriteLine(e); }
        if (!handled) Native.MediaKey(direction switch { 1 => 0xB0, -1 => 0xB1, _ => 0xB3 });
        await Task.Delay(140); await Poll();
    }
    public async void Seek(double fraction)
    {
        if (Duration <= 0) return;
        var time = TimeSpan.FromSeconds(Math.Clamp(fraction, 0, 1) * Duration);
        if (Local) player.Position = time;
        else if (current != null) try { await current.TryChangePlaybackPositionAsync(time.Ticks); } catch (Exception e) { Debug.WriteLine(e); }
    }
    public void Dispose() { closed = true; player.Close(); }
}

// A single worker owns the endpoint. Rapid drags replace the pending level.
internal sealed class Output : IDisposable
{
    readonly object gate = new();
    double? pending;
    bool toggle, writing, closed;
    public double Level { get; private set; } = -1;
    public bool Muted { get; private set; }
    public Action Changed = () => { };
    public void Set(double target) { lock (gate) { pending = Math.Clamp(target, 0, 1); Level = pending.Value; } Poll(); }
    public void Mute() { lock (gate) toggle = !toggle; Poll(); }
    public void Poll()
    {
        if (writing || closed) return;
        writing = true;
        _ = Run();
    }
    async Task Run()
    {
        try
        {
            var result = await Task.Run(() =>
            {
                try
                {
                    using var devices = new MMDeviceEnumerator();
                    using var endpoint = devices.GetDefaultAudioEndpoint(DataFlow.Render, Role.Multimedia);
                    var volume = endpoint.AudioEndpointVolume;
                    while (true)
                    {
                        double? next; bool mute;
                        lock (gate) { next = pending; pending = null; mute = toggle; toggle = false; }
                        if (!next.HasValue && !mute) break;
                        if (mute) volume.Mute = !volume.Mute;
                        if (next.HasValue) volume.MasterVolumeLevelScalar = (float)next.Value;
                        System.Threading.Thread.Sleep(15);
                    }
                    return ((double)volume.MasterVolumeLevelScalar, volume.Mute);
                }
                catch (Exception e) { Debug.WriteLine(e); return (-1d, false); }
            });
            if (closed) return;
            bool changed;
            lock (gate)
            {
                if (result.Item1 < 0) { pending = null; toggle = false; }
                if (pending.HasValue || toggle) return;
                changed = Math.Abs(Level - result.Item1) > .002 || Muted != result.Item2;
                var prior = Level; Level = result.Item1; Muted = result.Item2;
                if (prior < 0 || Level < 0) changed = false;
            }
            if (changed) Changed();
        }
        finally { writing = false; if (pending != null || toggle) Poll(); }
    }
    public void Dispose() { closed = true; }
}
