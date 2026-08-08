[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string]$ManifestPath,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string]$ImageRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding utf8 | ConvertFrom-Json
if ($manifest.schemaVersion -ne 1) {
    throw "Unsupported manifest schema version '$($manifest.schemaVersion)'."
}
if (-not $manifest.images -or $manifest.images.Count -eq 0) {
    throw "Manifest contains no images."
}

$resolvedRoot = (Resolve-Path -LiteralPath $ImageRoot).Path.TrimEnd([IO.Path]::DirectorySeparatorChar)
$results = @()
$allPassed = $true

foreach ($entry in $manifest.images) {
    $relativePath = [string]$entry.relativePath
    if ([IO.Path]::IsPathRooted($relativePath) -or $relativePath -match "(^|[\\/])\.\.([\\/]|$)") {
        throw "Unsafe relativePath in manifest: '$relativePath'."
    }
    if ([string]$entry.sha256 -notmatch "^[0-9A-Fa-f]{64}$") {
        throw "Invalid SHA-256 in manifest for '$($entry.role)'."
    }

    $candidatePath = Join-Path $resolvedRoot $relativePath
    $exists = Test-Path -LiteralPath $candidatePath -PathType Leaf
    $actualSize = $null
    $actualHash = $null
    $sizePass = $false
    $hashPass = $false

    if ($exists) {
        $resolvedCandidate = (Resolve-Path -LiteralPath $candidatePath).Path
        $rootPrefix = $resolvedRoot + [IO.Path]::DirectorySeparatorChar
        if (-not $resolvedCandidate.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Resolved image escaped ImageRoot: '$resolvedCandidate'."
        }
        $actualSize = (Get-Item -LiteralPath $resolvedCandidate).Length
        $sizePass = ($actualSize -eq [long]$entry.size)
        $actualHash = (Get-FileHash -LiteralPath $resolvedCandidate -Algorithm SHA256).Hash.ToUpperInvariant()
        $hashPass = ($actualHash -eq ([string]$entry.sha256).ToUpperInvariant())
    }

    $passed = $exists -and $sizePass -and $hashPass
    if (-not $passed) {
        $allPassed = $false
    }

    $results += [pscustomobject]@{
        Role         = [string]$entry.role
        File         = $relativePath
        Exists       = $exists
        ExpectedSize = [long]$entry.size
        ActualSize   = $actualSize
        SizePass     = $sizePass
        ExpectedHash = ([string]$entry.sha256).ToUpperInvariant()
        ActualHash   = $actualHash
        HashPass     = $hashPass
        Passed       = $passed
    }
}

$results | Format-Table Role, File, Exists, ExpectedSize, ActualSize, SizePass, HashPass, Passed -AutoSize

if (-not $allPassed) {
    $results | ConvertTo-Json -Depth 4
    throw "IMAGE_SET_VERIFICATION_FAILED"
}

"IMAGE_SET_VERIFICATION_PASS"
