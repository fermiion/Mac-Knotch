using System.Text.Json;

namespace Knotch;

internal sealed class Preferences
{
    internal static readonly string[] Pages = ["Shelf", "File Tray", "Widgets", "Clipboard"];
    public string StartPage { get; set; } = "Shelf";
    public bool Hover { get; set; } = true;
    public bool AllDisplays { get; set; } = true;
    public bool Island { get; set; }
    public bool Glass { get; set; } = true;
    public bool Hud { get; set; } = true;
    public bool Reduce { get; set; }
    public bool Caps { get; set; }
    public bool Battery { get; set; }
    public double Delay { get; set; } = .15;
    public double CloseDelay { get; set; } = .40;
    public double Speed { get; set; } = 1;
    public int Focus { get; set; } = 25;
    public int Rest { get; set; } = 5;
    public bool ClipboardOn { get; set; }
    public bool RememberClips { get; set; }
    public string Excluded { get; set; } = "KeePass,1Password,Bitwarden";
    public bool Shortcuts { get; set; }
    public bool AutoCheck { get; set; }
    public string WatchFolder { get; set; } = "";
    public List<string> Home { get; set; } = ["Now Playing"];
    public List<string> Tiles { get; set; } = ["Pomodoro", "Calendar", "Notes", "Clock", "File Tray", "System Stats", "Stay Awake", "Calculator"];
    public Dictionary<string, List<string>> Trays { get; set; } = new() { { "File Tray", new() } };
    public string Tray { get; set; } = "File Tray";
    public List<string> Pins { get; set; } = new();
    public string Notes { get; set; } = "";
    public List<string> Tasks { get; set; } = new();
    public string LastCheck { get; set; } = "";
    internal static Preferences Load(string root, string[] widgets, string[] tools, out string? warning, out bool writable)
    {
        warning = null;
        writable = true;
        string file = Path.Combine(root, "library.json");
        try
        {
            try
            {
                var prefs = JsonSerializer.Deserialize<Preferences>(File.ReadAllText(file))
                    ?? throw new JsonException("Empty library");
                prefs.Normalize(widgets, tools);
                return prefs;
            }
            catch (FileNotFoundException) { return new(); }
            catch (JsonException)
            {
                // A subsequent save must never replace the only copy of unreadable notes.
                var backup = Path.Combine(root, $"library-recovery-{Guid.NewGuid():N}.json");
                File.Move(file, backup);
                warning = $"Mac Knotch could not read your library. The original is saved at {backup}.";
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            writable = false;
            warning = $"Your library is unavailable. Changes will not be saved until you restart. {e.Message}";
        }
        return new();
    }

    void Normalize(string[] widgets, string[] tools)
    {
        var defaults = new Preferences();
        if (!Pages.Contains(StartPage)) StartPage = "Shelf";
        Delay = Math.Clamp(Delay, 0, 1);
        CloseDelay = Math.Clamp(CloseDelay, .1, 2);
        Speed = Math.Clamp(Speed, .5, 2);
        Focus = Math.Clamp(Focus, 1, 90);
        Rest = Math.Clamp(Rest, 1, 30);
        Notes ??= "";
        Excluded ??= defaults.Excluded;
        WatchFolder ??= "";
        LastCheck ??= "";
        Tasks = (Tasks ?? []).Where(t => !string.IsNullOrWhiteSpace(t)).ToList();
        Home = (Home ?? []).Where(widgets.Contains).Distinct().Take(4).ToList();
        if (Home.Count == 0) Home = defaults.Home;
        Tiles = (Tiles ?? []).Where(tools.Contains).Concat(defaults.Tiles).Distinct().Take(8).ToList();
        Trays ??= defaults.Trays;
        foreach (string name in Trays.Keys.ToArray())
        {
            if (string.IsNullOrWhiteSpace(name)) { Trays.Remove(name); continue; }
            Trays[name] = (Trays[name] ?? []).Where(p => !string.IsNullOrWhiteSpace(p))
                .Distinct(StringComparer.OrdinalIgnoreCase).ToList();
        }
        if (Trays.Count == 0) Trays.Add("File Tray", []);
        if (Tray == null || !Trays.ContainsKey(Tray)) Tray = Trays.Keys.First();
        var paths = Trays.Values.SelectMany(t => t).ToHashSet(StringComparer.OrdinalIgnoreCase);
        Pins = (Pins ?? []).Where(paths.Contains).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
    }
}
