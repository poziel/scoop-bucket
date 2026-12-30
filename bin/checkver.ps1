#requires -Version 7.2
[CmdletBinding()]
param([switch]$Update, [switch]$Verify)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/release-version.ps1"
$headers = @{ Accept = 'application/vnd.github+json' }
if ($env:GITHUB_TOKEN) { $headers.Authorization = "Bearer $env:GITHUB_TOKEN" }

foreach ($file in Get-ChildItem "$PSScriptRoot/../bucket/*.json") {
    $manifest = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -AsHashtable
    $vendorBot = $file.BaseName -in 'streamer.bot', 'speaker.bot'
    if ($vendorBot) {
        $repo = $file.BaseName
        $base = "https://streamer.bot/api/releases/$repo"
        # Keep GitHub credentials off the vendor request.
        $release = Invoke-RestMethod "$base/latest"
        $version = $release.version
        if ($release.project -cne $repo -or $release.release_channel -cne 'stable' -or
            $release.version_pre -or $version -notmatch '^\d+\.\d+\.\d+$' -or
            $release.name -ine "$repo-x64-$version" -or $release.hash -notmatch '^[a-f0-9]{64}$') {
            throw "Unexpected stable release metadata for $repo"
        }
    } elseif ($file.BaseName -eq 'folio-browser') {
        # Folio publishes beta tags alongside unrelated Firefox engine versions.
        $repo = 'folio-browser/desktop'
        $releases = Invoke-RestMethod "https://api.github.com/repos/$repo/releases?per_page=30" -Headers $headers
        $release = $releases | Where-Object {
            !$_.draft -and $_.prerelease -and $_.tag_name -cmatch '^v\d+\.\d+(?:\.\d+)?b$' -and
            $_.assets.name -ccontains 'Folio-Setup.exe'
        } | Sort-Object { Get-ReleaseVersion 'folio-browser' $_.tag_name.Substring(1) } -Descending | Select-Object -First 1
        if (!$release) { throw 'No published Folio Windows beta found' }
        $version = $release.tag_name.Substring(1)
    } else {
        $repo = $manifest.homepage -replace '^https://github.com/', ''
        if ($repo -notmatch '^[\w.-]+/[\w.-]+$') { throw "Invalid repository $repo" }
        $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers $headers
        if ($release.tag_name -notmatch '^v?(\d+(?:\.\d+){1,3})$') { throw "Unexpected tag for $repo" }
        $version = $Matches[1]
    }
    $candidate = Get-ReleaseVersion $file.BaseName $version
    $installed = Get-ReleaseVersion $file.BaseName $manifest.version
    $changed = $candidate -gt $installed
    Write-Host "$repo $($manifest.version) -> $version"
    if ($candidate -lt $installed) { throw "Refusing downgrade for $repo" }

    $url = $manifest.autoupdate.architecture.'64bit'.url.Replace('$version', $version)
    $download = $url.Split('#')[0]
    if ($vendorBot) {
        if ($download -cne "$base/$version/download" -or $release.url -cne $download) {
            throw "Unexpected download URL for $repo"
        }
        $hash = $release.hash
    } else {
        $assets = @($release.assets | Where-Object browser_download_url -CEQ $download)
        if ($assets.Count -ne 1 -or $assets[0].digest -notmatch '^sha256:([a-f0-9]{64})$') {
            throw "Missing asset or SHA256 for $download"
        }
        $hash = $Matches[1]
    }
    $entry = $manifest.architecture.'64bit'
    if (!$changed -and ($entry.hash -ne $hash -or $entry.url -cne $url)) {
        throw "Release changed at the same version for $repo. Review manually."
    }
    if (!$Verify -and !($changed -and $Update)) { continue }

    $temp = New-TemporaryFile
    try {
        Invoke-WebRequest $download -OutFile $temp.FullName
        if ((Get-FileHash $temp.FullName).Hash -ne $hash) { throw "Checksum mismatch for $repo" }
        if ($file.BaseName -eq 'folio-browser') {
            $listing = 7z l -slt -t7z $temp.FullName
            if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Folio archive' }
            foreach ($target in 'core\folio.exe', 'core\distribution\policies.json') {
                if ($listing -notcontains "Path = $target") { throw "Missing $target in Folio archive" }
            }
        }
        # These distributions contain a second archive with the actual browser.
        $browser = switch ($file.BaseName) {
            'stedding' { @{ archive = 'chrome.7z'; root = 'Chrome-bin' } }
            'krypton'  { @{ archive = 'krypton.7z'; root = 'Helium-bin' } }
        }
        if ($browser) {
            $work = New-Item -ItemType Directory -Path "$($temp.FullName).browser"
            $inner = Join-Path $work.FullName $browser.archive
            try {
                & 7z e -y "-o$work" $temp.FullName $browser.archive | Out-Null
                if ($LASTEXITCODE -or !(Test-Path -LiteralPath $inner)) { throw "Missing $inner in $download" }
                $paths = & 7z l -ba -slt $inner
                $exe = $manifest.shortcuts[0][0]
                if ($LASTEXITCODE -or $paths -notcontains "Path = $($browser.root)\$exe") {
                    throw "Missing $exe in $download"
                }
            } finally {
                if (Test-Path -LiteralPath $inner) { Remove-Item -LiteralPath $inner }
                Remove-Item -LiteralPath $work.FullName
            }
        }
        if ($url.EndsWith('.zip')) {
            $zip = [IO.Compression.ZipFile]::OpenRead($temp.FullName)
            try {
                $prefix = if ($manifest.extract_dir) { $manifest.extract_dir.TrimEnd('/') + '/' } else { '' }
                $targets = @($manifest.shortcuts | ForEach-Object { $_[0] })
                foreach ($bin in $manifest.bin) {
                    $targets += ($bin -is [string] ? $bin : $bin[0])
                }
                if ($file.BaseName -eq 'prism-download-manager') { $targets += 'portable.txt' }
                foreach ($target in $targets) {
                    if (!$zip.GetEntry($prefix + $target)) { throw "Missing $target in $download" }
                }
            } finally { $zip.Dispose() }
        }
    } finally { Remove-Item -LiteralPath $temp.FullName }

    if ($changed -and $Update) {
        $manifest.version = $version
        $entry.url = $url
        $entry.hash = $hash
        $manifest | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $file.FullName -Encoding utf8NoBOM
    }
}
