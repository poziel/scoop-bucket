# Pøziel’s Scoop bucket

Portable Windows x64 apps for [Scoop](https://scoop.sh). Each app gets a Start Menu shortcut.

```powershell
scoop bucket add poziel https://github.com/poziel/scoop-bucket
scoop install poziel/prism-download-manager poziel/hatchzip poziel/sonora poziel/argus
scoop install poziel/launchme poziel/miclocktray poziel/pingtracer
scoop install poziel/streamer.bot poziel/speaker.bot
scoop install poziel/stedding poziel/krypton
scoop install poziel/folio-browser
```

| App | Commands | Notes |
| --- | --- | --- |
| [Prism Download Manager](https://github.com/FortoGraphy/prism-download-manager) | `prism` | Requires Edge WebView2. Scoop preserves the portable data folder. |
| [HatchZip](https://github.com/xevrion/hatchzip) | `hatchzip-gui`, `hatchzip`, `hz` | The shortcut launches the GUI. Both CLI commands use the bundled extractor. |
| [Sonora](https://github.com/sonorahq/sonora) | `sonora` | Standalone music streaming client. |
| [Argus](https://github.com/Ray-lea/Argus) | `argus` | Standalone Windows task manager. |
| [LaunchMe](https://github.com/uxandai/launchme) | `launchme` | Game launcher. Uses `%LOCALAPPDATA%\Launchme` by default. |
| [MicLockTray](https://github.com/dillacorn/MicLockTray) | `miclocktray` | Locks microphone volume from the system tray. |
| [PingTracer](https://github.com/bp2008/pingtracer) | `pingtracer` | Graphs latency and packet loss along a route. |
| [Streamer.bot](https://streamer.bot) | `streamer.bot` | Preserves data, backups, logs and WebView2 storage. |
| [Speaker.bot](https://speaker.bot) | `speaker.bot` | Preserves data, backups and logs. |
| [Folio Browser](https://github.com/folio-browser/desktop) | `folio` | Windows beta. Use the shortcut or command to open the persistent Scoop profile. |
| [Stedding](https://stedding.dev/) | `stedding` | Uses the Windows x64 Chromium payload from the installer. |
| [Krypton](https://krypton.run/) | `krypton` | Uses the Windows x64 update archive. Requires an AVX2-capable CPU. |

Launch each browser from its Scoop shortcut or command so it uses its own profile in `persist\<app>\User Data`. Running the executable directly can select a different profile. Scoop extracts the browser files without running the vendor installers or registering a default browser.

## Update installed apps

Close the apps first. Use Scoop for upgrades to keep the installed files in sync with the manifests.

```powershell
scoop update
scoop update *
```

## Maintain the bucket

The **Update bucket** GitHub Actions workflow checks releases every four hours and can also run manually. It needs permission to push to the default branch. It uses the built-in GitHub token. After all checks pass, it creates a separate commit for each updated manifest and pushes them together. An example commit is `hatchzip: update from 0.2.0 to 0.2.1`. Running Scoop on your PC installs the updates.

Run these commands from the repository root in PowerShell 7.2 or newer.

```powershell
./bin/checkver.ps1           # Compare versions and release metadata
./bin/checkver.ps1 -Verify   # Also download and check all latest assets
./bin/checkver.ps1 -Update   # Verify and write newer versions
```

Folio Browser follows published Windows prereleases tagged `vX.Yb` or `vX.Y.Zb`. Scoop extracts the browser without running setup and disables in-app updates. Launching `folio.exe` directly bypasses the Scoop profile.

For other GitHub releases, the script expects stable numeric tags with two to four components and an optional v prefix. Streamer.bot and Speaker.bot use the [vendor’s stable releases](https://streamer.bot/downloads). The script compares each x64 download with the source’s SHA-256 digest and checks launch targets in ZIPs and nested browser archives with PowerShell and 7-Zip before writing a manifest. If an asset disappears, its checksum changes at the same version or a check fails, the workflow stops before committing. Review the failed run and adjust the relevant manifest before rerunning.
