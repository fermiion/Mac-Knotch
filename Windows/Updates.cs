using System.Net.Http;
using System.Threading;

namespace Knotch;

internal sealed partial class KnotchApp
{
    CancellationTokenSource? updateCancellation;
    string? updateStatus;
    bool quitAfterCancellation;

    async Task CheckUpdates(bool quiet)
    {
        if (Testing || stopping || updateCancellation != null) return;
        using var cancel = new CancellationTokenSource(TimeSpan.FromSeconds(45));
        updateCancellation = cancel;
        var id = Guid.NewGuid();
        bool accepted = false, handedOff = false;
        string staged = UpdateInstaller.Stage(id);
        try
        {
            updateStatus = "Checking for updates…";
            using var client = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false })
            {
                Timeout = Timeout.InfiniteTimeSpan, MaxResponseContentBufferSize = 8192
            };
            var json = await client.GetStringAsync(UpdateFeed.Manifest, cancel.Token);
            var info = UpdateFeed.Parse(json);
            if (stopping || quitAfterCancellation) return;
            prefs.LastCheck = DateTime.Now.ToString("g"); Dirty();
            cancel.CancelAfter(Timeout.InfiniteTimeSpan);
            if (info.Version <= System.Version.Parse(Version))
            {
                if (!quiet) MessageBox.Show($"You’re up to date. You have Mac Knotch {Version}.", "Mac Knotch");
                return;
            }
            if (recording != null)
            {
                if (!quiet) MessageBox.Show("Finish your voice memo before installing the update.", "Mac Knotch");
                return;
            }
            if (MessageBox.Show($"Mac Knotch {info.Version} is available. Download, install and restart now?\n\n" +
                "Your saved settings and files will stay in place. Active timers and playback in the app will stop.",
                "Update Mac Knotch", MessageBoxButton.YesNo, MessageBoxImage.Information, MessageBoxResult.No) != MessageBoxResult.Yes || stopping || quitAfterCancellation) return;

            accepted = true;
            ShowSection("General");
            updateStatus = "Downloading update…";
            cancel.CancelAfter(TimeSpan.FromMinutes(15));
            var progress = new Progress<int>(percent =>
            {
                if (updateCancellation == cancel) updateStatus = $"Downloading Mac Knotch {info.Version} · {percent}%";
            });
            await info.DownloadAsync(client, staged, progress, cancel.Token);
            cancel.Token.ThrowIfCancellationRequested();
            cancel.CancelAfter(Timeout.InfiniteTimeSpan);
            updateStatus = "Verifying update and preparing to restart…";
            await UpdateInstaller.Prepare(id, json, () => !quitAfterCancellation && !stopping && recording == null && Save());
            handedOff = true;
            updateCancellation = null;
            Quit();
        }
        catch (Exception e)
        {
            if (!quitAfterCancellation && !stopping && (accepted || !quiet))
            {
                var detail = e switch
                {
                    UnauthorizedAccessException => "Run Mac Knotch from a folder you can write to, then try again.",
                    OperationCanceledException => "The connection timed out. Please try again.",
                    _ => e.Message
                };
                MessageBox.Show((accepted ? "Couldn’t install the update." : "Couldn’t check for updates.") + "\n" + detail, "Mac Knotch");
            }
        }
        finally
        {
            if (!handedOff) UpdateInstaller.Remove(staged);
            updateStatus = null;
            updateCancellation = null;
            if (quitAfterCancellation) Quit();
        }
    }
}
