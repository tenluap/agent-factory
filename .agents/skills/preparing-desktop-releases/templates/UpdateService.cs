using Velopack;
using Velopack.Sources;

namespace Oroma.App.Services;

/// <summary>What a finished check found: the version on offer and its release notes, or nothing.</summary>
public sealed record UpdateCheck(string Version, string? NotesMarkdown, bool IsDowngrade);

/// <summary>
/// The desktop self-updater (ADR 0061), a thin wrapper over Velopack's <see cref="UpdateManager"/>. Every call runs off
/// the UI thread and logs its own failure rather than throwing: an update that cannot be reached must never stop the app.
///
/// <para>A release belongs to a channel named <c>{os}-{arch}-{track}</c> (for example <c>osx-arm64-beta</c>): the running
/// OS short name, this process's CPU architecture and the user's track. Velopack requires one channel per OS and
/// architecture: two architectures in one channel overwrite each other's package and feed. The feed holds one
/// <c>releases.{channel}.json</c> per channel. Switching track re-points the manager at the new channel's feed, so a user on
/// Beta who moves to Stable is offered Stable's latest even if its number is lower.</para>
///
/// <para>Store builds (Mac App Store, Microsoft Store, Flathub, Snap) are not Velopack-installed, so <see cref="IsSupported"/>
/// is false and every method is a no-op: those stores deliver their own updates and forbid an app from replacing itself.</para>
/// </summary>
public sealed class UpdateService
{
    readonly string _feedUrl;
    readonly string _logName;

    // The manager is rebuilt when the track changes; the last check's result is held so Download/Apply use the same one.
    UpdateManager? _manager;
    string _managerTrack = "";
    UpdateInfo? _pending;

    /// <summary>The tracks a user may follow, newest-and-riskiest last. The feed channel adds the OS and architecture in front.</summary>
    public static readonly string[] Tracks = ["stable", "beta", "alpha"];

    public UpdateService(string feedUrl)
    {
        _feedUrl = feedUrl.TrimEnd('/');
        _logName = "update";
    }

    /// <summary>True when this install can update itself: a Velopack install with a usable feed address. False in a store build or a dev run.</summary>
    public bool IsSupported { get; } = HasFeed() && Installed();

    /// <summary>The installed version Velopack recorded at build time, or null in a store build or a dev run.</summary>
    public string? CurrentVersion => Safe(() => TryManager("stable")?.CurrentVersion?.ToString());

    /// <summary>The feed channel for a track in this process, for example <c>win-x64-stable</c>.</summary>
    public static string ChannelFor(string track) => $"{RuntimeId()}-{Normalize(track)}";

    /// <summary>
    /// The Velopack runtime of this process: <c>{os}-{arch}</c>, for example <c>osx-arm64</c>. The architecture is the
    /// process's, not the machine's, so an x64 build under Rosetta or Windows-on-Arm emulation keeps its own x64 channel.
    /// </summary>
    public static string RuntimeId(System.Runtime.InteropServices.Architecture? arch = null)
    {
        var a = (arch ?? System.Runtime.InteropServices.RuntimeInformation.ProcessArchitecture) switch
        {
            System.Runtime.InteropServices.Architecture.Arm64 => "arm64",
            System.Runtime.InteropServices.Architecture.X86 => "x86",
            _ => "x64",
        };
        return $"{VelopackRuntimeInfo.SystemOs.GetOsShortName()}-{a}";
    }

    /// <summary>
    /// Looks for a newer version on the given track. Returns the offered version and its notes, or null when the app is up to
    /// date, cannot update itself, or the feed could not be reached (the reason is logged). Safe to call from the UI thread:
    /// the network work is awaited, not blocked on.
    /// </summary>
    public async Task<UpdateCheck?> CheckAsync(string track, CancellationToken ct = default)
    {
        if (!IsSupported) return null;
        try
        {
            var manager = Manager(track);
            if (manager is null) return null;
            var info = await manager.CheckForUpdatesAsync().WaitAsync(ct).ConfigureAwait(false);
            _pending = info;
            if (info is null) return null;
            var asset = info.TargetFullRelease;
            return new UpdateCheck(asset.Version.ToString(), string.IsNullOrWhiteSpace(asset.NotesMarkdown) ? null : asset.NotesMarkdown, info.IsDowngrade);
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine($"[{_logName}] check for updates on track '{track}' failed: {e.Message}");
            return null;
        }
    }

    /// <summary>
    /// Downloads the update the last successful <see cref="CheckAsync"/> found, reporting 0–100 to <paramref name="progress"/>.
    /// Returns true once the package is on disk and ready to apply. Logs and returns false on any failure.
    /// </summary>
    public async Task<bool> DownloadAsync(IProgress<int>? progress, CancellationToken ct = default)
    {
        if (!IsSupported || _manager is null || _pending is null) return false;
        try
        {
            await _manager.DownloadUpdatesAsync(_pending, progress is null ? null : progress.Report, ct).ConfigureAwait(false);
            return true;
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine($"[{_logName}] download of the update failed: {e.Message}");
            return false;
        }
    }

    /// <summary>
    /// Exits the app, applies the downloaded update and relaunches. Returns only if applying failed (logged); normally the
    /// process is gone by the time this returns. Call on the UI thread after any open documents are saved.
    /// </summary>
    public void ApplyAndRestart()
    {
        if (!IsSupported || _manager is null || _pending is null) return;
        try
        {
            _manager.ApplyUpdatesAndRestart(_pending);
        }
        catch (Exception e)
        {
            Console.Error.WriteLine($"[{_logName}] applying the update failed; the app was not restarted: {e.Message}");
        }
    }

    UpdateManager? Manager(string track)
    {
        var normalized = Normalize(track);
        if (_manager is not null && _managerTrack == normalized) return _manager;
        _manager = TryManager(normalized);
        _managerTrack = _manager is null ? "" : normalized;
        _pending = null;   // a new track's feed makes the old track's pending download irrelevant
        return _manager;
    }

    UpdateManager? TryManager(string track)
    {
        try
        {
            var options = new UpdateOptions
            {
                ExplicitChannel = ChannelFor(track),
                // Moving to a track whose latest number is lower than the running build (Beta → Stable) is still an update.
                AllowVersionDowngrade = true,
            };
            var manager = new UpdateManager(new SimpleWebSource(_feedUrl), options);
            return manager.IsInstalled ? manager : null;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine($"[{_logName}] could not start the updater: {e.Message}");
            return null;
        }
    }

    static bool HasFeed() => !AppInfoFeed().StartsWith('[') && Uri.TryCreate(AppInfoFeed(), UriKind.Absolute, out var uri) && uri.Scheme == "https";

    static string AppInfoFeed() => Oroma.Render.Legal.AppInfo.UpdatesFeedUrl;

    static bool Installed()
    {
        try
        {
            // A cheap probe with the default (OS) channel: true only in a real Velopack install.
            return new UpdateManager(new SimpleWebSource(AppInfoFeed().TrimEnd('/'))).IsInstalled;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine($"[update] could not read the install state: {e.Message}");
            return false;
        }
    }

    static string Normalize(string track)
    {
        var t = track.Trim().ToLowerInvariant();
        return Tracks.Contains(t) ? t : "stable";
    }

    static T? Safe<T>(Func<T?> read)
    {
        try { return read(); }
        catch (Exception e) { Console.Error.WriteLine($"[update] {e.Message}"); return default; }
    }
}
