[CmdletBinding()]
param(
    [string]$AddonName = "EnchantQueue",
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [ValidateSet("Junction", "Copy")]
    [string]$Mode = "Junction"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path (Join-Path $repoRoot "addons") $AddonName
$targetPath = Join-Path $AddOnsPath $AddonName

if (-not (Test-Path -LiteralPath $sourcePath -PathType Container)) {
    Write-Error "No se encontró el addon de origen en: '$sourcePath'"
    exit 1
}

if (-not (Test-Path -LiteralPath $AddOnsPath -PathType Container)) {
    Write-Error "No se encontró la carpeta Interface\AddOns de destino en: '$AddOnsPath'"
    exit 1
}

$sourcePath = (Resolve-Path -LiteralPath $sourcePath).Path
$AddOnsPath = (Resolve-Path -LiteralPath $AddOnsPath).Path
$targetPath = Join-Path $AddOnsPath $AddonName

function Remove-ExistingTarget {
    param([string]$PathToRemove)

    if (-not (Test-Path -LiteralPath $PathToRemove)) {
        return
    }

    $item = Get-Item -LiteralPath $PathToRemove -Force
    if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        # Elimina únicamente el punto de reanálisis (junction/symlink) sin tocar la carpeta origen.
        [System.IO.Directory]::Delete($PathToRemove)
    }
    elseif ($item.PSIsContainer) {
        Remove-Item -LiteralPath $PathToRemove -Recurse -Force
    }
    else {
        Remove-Item -LiteralPath $PathToRemove -Force
    }
}

function Invoke-CleanCopy {
    param(
        [string]$Source,
        [string]$Destination
    )

    New-Item -ItemType Directory -Path $Destination -Force | Out-Null

    $excludedNames = @(".pkgmeta", ".gitignore", "Thumbs.db", ".DS_Store")

    Get-ChildItem -LiteralPath $Source -Force | Where-Object {
        $isHidden = [bool]($_.Attributes -band [System.IO.FileAttributes]::Hidden)
        $isExcludedName = $excludedNames -contains $_.Name
        $isPsScript = $_.Extension -ieq ".ps1"
        -not $isHidden -and -not $isExcludedName -and -not $isPsScript
    } | ForEach-Object {
        $destItem = Join-Path $Destination $_.Name
        if ($_.PSIsContainer) {
            Invoke-CleanCopy -Source $_.FullName -Destination $destItem
        }
        else {
            Copy-Item -LiteralPath $_.FullName -Destination $destItem -Force
        }
    }
}

Write-Host "Desplegando '$AddonName'..." -ForegroundColor Cyan
Write-Host "  Origen : $sourcePath"
Write-Host "  Destino: $targetPath"
Write-Host "  Modo   : $Mode"

$effectiveMode = $Mode

if ($Mode -eq "Junction") {
    try {
        Remove-ExistingTarget -PathToRemove $targetPath
        New-Item -ItemType Junction -Path $targetPath -Target $sourcePath -ErrorAction Stop | Out-Null
        Write-Host "Junction creado correctamente." -ForegroundColor Green
    }
    catch {
        Write-Warning "No se pudo crear el Junction en '$targetPath' (posible falta de permisos en Program Files). Detalle: $($_.Exception.Message)"
        Write-Warning "Realizando fallback a copia limpia (Copy)..."
        $effectiveMode = "Copy"
        Remove-ExistingTarget -PathToRemove $targetPath
        Invoke-CleanCopy -Source $sourcePath -Destination $targetPath
        Write-Host "Copia limpia completada correctamente." -ForegroundColor Green
    }
}
else {
    Remove-ExistingTarget -PathToRemove $targetPath
    Invoke-CleanCopy -Source $sourcePath -Destination $targetPath
    Write-Host "Copia limpia completada correctamente." -ForegroundColor Green
}

Write-Host "Despliegue finalizado ($effectiveMode). Ejecuta /reload en el cliente de WoW: Forever." -ForegroundColor Cyan
