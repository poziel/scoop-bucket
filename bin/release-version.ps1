function Get-ReleaseVersion([string]$Package, [string]$Value) {
    if ($Package -eq 'folio-browser') {
        if ($Value -cnotmatch '^\d+\.\d+(?:\.\d+)?b$') { throw "Unexpected Folio beta version $Value" }
        $Value = $Value.TrimEnd('b')
    }
    return [version]$Value
}
