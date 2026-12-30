#requires -Version 7.2
[CmdletBinding()]
param([switch]$Update, [switch]$Verify)

$ErrorActionPreference = 'Stop'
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
    } else {
        $repo = $manifest.homepage -replace '^https://github.com/', ''
        if ($repo -notmatch '^[\w.-]+/[\w.-]+$') { throw "Invalid repository $repo" }
        $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers $headers
        if ($release.tag_name -notmatch '^v?(\d+(?:\.\d+){1,3})$') { throw "Unexpected tag for $repo" }
        $version = $Matches[1]
    }
    $changed = [version]$version -gt [version]$manifest.version
    Write-Host "$repo $($manifest.version) -> $version"
    if ([version]$version -lt [version]$manifest.version) { throw "Refusing downgrade for $repo" }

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
