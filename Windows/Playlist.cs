using System.Windows.Automation;
namespace Knotch;

// Read only the active YouTube document in a matching browser window, on explicit request.
// Require both a matching title and indexed links in the same playlist. Ignore suggestions.
internal static class Playlist
{
    static readonly string[] browsers = ["chrome", "msedge", "firefox", "brave", "vivaldi", "opera"];
    internal static string[] Upcoming(string title, IEnumerable<(string Name, string Address)> links)
    {
        var rows = new List<(string Name, string List, int Index)>();
        foreach (var (name, address) in links)
        {
            if (string.IsNullOrWhiteSpace(name) || !Uri.TryCreate(address, UriKind.Absolute, out var url) ||
                url.Scheme != "https" || !(url.Host == "youtube.com" || url.Host.EndsWith(".youtube.com", StringComparison.OrdinalIgnoreCase)) || url.AbsolutePath != "/watch") continue;
            var query = System.Web.HttpUtility.ParseQueryString(url.Query);
            if (string.IsNullOrEmpty(query["list"]) || !int.TryParse(query["index"], out int index) || index < 1) continue;
            rows.Add((name.Trim(), query["list"]!, index));
        }
        var result = new List<string>();
        var current = rows.FirstOrDefault(r => r.Name.Equals(title, StringComparison.OrdinalIgnoreCase) ||
            (title.Length >= 6 && r.Name.StartsWith(title, StringComparison.OrdinalIgnoreCase)));
        if (current.List == null) return [];
        for (int n = 1; n <= 8; n++)
        {
            var next = rows.FirstOrDefault(r => r.List == current.List && r.Index == current.Index + n);
            if (next.Name == null) break;
            result.Add(next.Name);
        }
        return result.ToArray();
    }
    internal static string[] Read(string title)
    {
        foreach (var browser in browsers)
            foreach (var process in Process.GetProcessesByName(browser))
                using (process)
                {
                    try
                    {
                        var caption = process.MainWindowTitle;
                        if (!caption.Contains("YouTube", StringComparison.OrdinalIgnoreCase) || !caption.Contains(title, StringComparison.OrdinalIgnoreCase)) continue;
                        var window = AutomationElement.FromHandle(process.MainWindowHandle);
                        var doc = window.FindFirst(TreeScope.Descendants, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Document));
                        if (doc == null || !doc.Current.Name.Contains("YouTube", StringComparison.OrdinalIgnoreCase)) continue;
                        var request = new CacheRequest();
                        request.Add(AutomationElement.NameProperty); request.Add(ValuePattern.ValueProperty);
                        using (request.Activate())
                        {
                            var links = doc.FindAll(TreeScope.Descendants, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Hyperlink));
                            var upcoming = Upcoming(title, links.Cast<AutomationElement>().Take(500).Select(a => (a.Cached.Name, a.GetCachedPropertyValue(ValuePattern.ValueProperty) as string ?? "")));
                            if (upcoming.Length > 0) return upcoming;
                        }
                    }
                    catch (Exception e) { Debug.WriteLine(e); }
                }
        return [];
    }
}
