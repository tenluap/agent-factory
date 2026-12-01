using CommunityToolkit.Mvvm.ComponentModel;
using Oroma.App.Services;
using Oroma.Core.Settings;

namespace Oroma.App.ViewModels;

/// <summary>
/// The "A new version is ready" prompt (ADR 0061). It offers the found version with its release notes and three choices:
/// <b>Install now</b> downloads the update (a progress bar shows), then applies it and restarts; <b>Later</b> closes and
/// leaves it to be offered again on the next check; <b>Skip this version</b> records the version so the prompt stays quiet
/// until a newer one appears. Every step runs through <see cref="UpdateService"/>, which logs its own failures; a failed
/// download leaves the choices in place with a short reason rather than crashing.
/// </summary>
public sealed partial class UpdateDialogViewModel : ObservableObject
{
    readonly UpdateService _updates;
    readonly AppSettings _settings;
    readonly string _version;

    /// <summary>Raised when the dialog should close (Later, Skip, or the backdrop). Installing does not raise it: the app restarts.</summary>
    public event EventHandler? CloseRequested;

    public UpdateDialogViewModel(UpdateService updates, AppSettings settings, UpdateCheck check, string? currentVersion)
    {
        _updates = updates;
        _settings = settings;
        _version = check.Version;
        Notes = check.NotesMarkdown;
        Headline = $"Oroma {check.Version} is available";
        FromTo = currentVersion is { Length: > 0 } ? $"You have {currentVersion}." : null;
    }

    public string Headline { get; }

    /// <summary>"You have 1.2.0.", or null when the current version is unknown.</summary>
    public string? FromTo { get; }

    /// <summary>The release notes in markdown, shown as-is, or null when the release carried none.</summary>
    public string? Notes { get; }

    public bool HasNotes => !string.IsNullOrWhiteSpace(Notes);

    /// <summary>True while the update downloads: the choices are hidden and the progress bar shows.</summary>
    [ObservableProperty] private bool _busy;

    /// <summary>Download progress, 0–100.</summary>
    [ObservableProperty] private int _progress;

    /// <summary>Why the last Install attempt did nothing, or null.</summary>
    [ObservableProperty] private string? _error;

    public bool NotBusy => !Busy;

    partial void OnBusyChanged(bool value) => OnPropertyChanged(nameof(NotBusy));

    /// <summary>Downloads the update, then applies it and restarts. On failure the choices return with a reason.</summary>
    public async Task InstallNowAsync()
    {
        if (Busy) return;
        Error = null;
        Busy = true;
        Progress = 0;
        var progress = new Progress<int>(p => Progress = p);
        var ok = await _updates.DownloadAsync(progress);
        if (!ok)
        {
            Busy = false;
            Error = "The update could not be downloaded. Check your connection and try again.";
            return;
        }

        // Applies and restarts: the process is gone after this. If it returns, applying failed (UpdateService logged why).
        _updates.ApplyAndRestart();
        Busy = false;
        Error = "The update was downloaded but could not be applied. It will be offered again next time.";
    }

    /// <summary>Closes the prompt; the update is offered again on the next check.</summary>
    public void Later() => CloseRequested?.Invoke(this, EventArgs.Empty);

    /// <summary>Records this version as skipped and closes; the prompt stays quiet until a newer version appears.</summary>
    public void SkipThisVersion()
    {
        _settings.SkippedUpdateVersion = _version;
        _settings.Save();
        CloseRequested?.Invoke(this, EventArgs.Empty);
    }
}
