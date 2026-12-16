[CmdletBinding()]
param(
    [string]$AddonName = "BagCheck",
    [string]$OutputDir = "dist"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path (Join-Path $repoRoot "addons") $AddonName
$tocPath = Join-Path $sourcePath "$AddonName.toc"

if (-not (Test-Path -LiteralPath $sourcePath -PathType Container)) {
    Write-Error "No se encontró el addon de origen en: '$sourcePath'"
    exit 1
}

if (-not (Test-Path -LiteralPath $tocPath -PathType Leaf)) {
    Write-Error "No se encontró el archivo .toc en: '$tocPath'"
    exit 1
}

$versionLine = Get-Content -LiteralPath $tocPath | Where-Object { $_ -match "^##\s*Version:\s*(.+)$" } | Select-Object -First 1
if (-not $versionLine) {
    Write-Error "No se encontró '## Version:' en '$tocPath'"
    exit 1
}
$version = ($versionLine -replace "^##\s*Version:\s*", "").Trim()

$resolvedOutputDir = if ([System.IO.Path]::IsPathRooted($OutputDir)) { $OutputDir } else { Join-Path $repoRoot $OutputDir }
New-Item -ItemType Directory -Path $resolvedOutputDir -Force | Out-Null

$zipPath = Join-Path $resolvedOutputDir "$AddonName-v$version.zip"
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("wow-pkg-" + [System.Guid]::NewGuid().ToString("N"))
$stageDir = Join-Path $tempRoot $AddonName

function Copy-CleanAddon {
    param(
        [string]$Source,
        [string]$Destination
    )

    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    $excludedNames = @(".pkgmeta", ".gitignore", "Thumbs.db", ".DS_Store", "CURSEFORGE.md")

    Get-ChildItem -LiteralPath $Source -Force | Where-Object {
        $isHidden = [bool]($_.Attributes -band [System.IO.FileAttributes]::Hidden)
        $isExcludedName = $excludedNames -contains $_.Name
        $isPsScript = $_.Extension -ieq ".ps1"
        -not $isHidden -and -not $isExcludedName -and -not $isPsScript
    } | ForEach-Object {
        $destItem = Join-Path $Destination $_.Name
        if ($_.PSIsContainer) {
            Copy-CleanAddon -Source $_.FullName -Destination $destItem
        }
        else {
            Copy-Item -LiteralPath $_.FullName -Destination $destItem -Force
        }
    }
}

try {
    Copy-CleanAddon -Source $sourcePath -Destination $stageDir
    if (Test-Path -LiteralPath $zipPath) {
        Remove-Item -LiteralPath $zipPath -Force
    }
    Compress-Archive -Path $stageDir -DestinationPath $zipPath -Force
    $zipInfo = Get-Item -LiteralPath $zipPath
    Write-Host "Paquete creado: $($zipInfo.FullName) ($($zipInfo.Length) bytes)" -ForegroundColor Green
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
