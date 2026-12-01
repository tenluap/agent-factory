# In-app updater (Velopack)

Reference implementation: `templates/UpdateService.cs`, `templates/UpdateDialogViewModel.cs`.

## Packages

- `Velopack` NuGet in the app and the `vpk` CLI as a **local dotnet tool pinned to the same version** (`dotnet-tools.json`): the feed format the app reads must match the packer.

## Startup

```csharp
// First line of Main, before Avalonia starts. Install/update/uninstall hooks run here and may exit the process.
try { VelopackApp.Build().SetAutoApplyOnStartup(false).Run(); }
catch (Exception e) { Console.Error.WriteLine($"[update] Velopack startup failed, continuing: {e}"); }
```

`SetAutoApplyOnStartup(false)`: otherwise a downloaded update applies on next launch without the user choosing Install.

## Service shape

- **Channel** = `{os}-{arch}-{track}`. `os` from `VelopackRuntimeInfo.SystemOs.GetOsShortName()`; `arch` from `RuntimeInformation.ProcessArchitecture` (the process, so an x64 build under Rosetta keeps the x64 channel).
- `new UpdateManager(new SimpleWebSource(feedUrl), new UpdateOptions { ExplicitChannel = channel, AllowVersionDowngrade = true })`. Downgrade lets Beta → Stable offer Stable's lower number.
- **`IsSupported` = feed URL is https AND `manager.IsInstalled`.** False in dev runs and in every store build (MSIX, Mac App Store, Flathub, Snap). Then every method is a no-op — stores forbid self-update.
- `CheckAsync(track)` → `CheckForUpdatesAsync()`; `DownloadAsync(progress)` → `DownloadUpdatesAsync(info, progress.Report, ct)`; `ApplyAndRestart()` → `ApplyUpdatesAndRestart(info)`.
- Every method catches, logs one line with context, and returns null/false. An unreachable feed must never stop the app.
- Keep the feed URL in config (not code) and list the hostname wherever the project tracks domains.

## Prompt and settings

- Settings: `UpdateChannel` ("stable"), `AutoCheckUpdates` (true), `SkippedUpdateVersion` ("").
- Background check a few seconds after launch only when `AutoCheckUpdates` and `IsSupported`; silent unless an update is found and it is not the skipped version.
- "Check now" always reports (up to date / store-managed build) and ignores the skip.
- Prompt: **Install now** (download with progress, then apply + restart; on failure show a reason and keep the choices), **Later** (close), **Skip this version** (store the version, close). Disable close/Escape/backdrop while downloading.
- Switching track clears `SkippedUpdateVersion`.

## Track crossover (decide explicitly)

A beta user only reads the beta feed, so a stable release newer than the latest beta is invisible to them.

**Recommended: fix it in the app.** Check the user's track and every more-stable track (alpha → beta, stable; beta → stable), offer the highest version, and switch the manager's `ExplicitChannel` to the winning channel before downloading. This keeps R2 at exactly one release per channel. (Alternative: on a stable tag, CI also publishes to the beta and alpha channels when newer — more uploads, more to keep in sync.) The Oroma template does not implement this yet; add it when adapting.

## Tests worth having

- Channel per arch differs (`RuntimeId(X64) != RuntimeId(Arm64)`); messy track strings normalize.
- Not-installed service: `IsSupported == false`, check returns null, download false, apply does nothing.
- Prompt: Later closes without skip; Skip records version; Install on unsupported build shows an error and is not left busy.
