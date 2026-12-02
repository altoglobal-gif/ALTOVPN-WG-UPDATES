# ALTOVPN-WG Windows Installer Bootstrap Script
# Usage (PowerShell):
#   irm https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.ps1 | iex
# Optional environment variables:
#   $env:ALTOVPN_CHANNEL = "stable" | "beta"   (default: "stable")
#   $env:ALTOVPN_QUIET   = "1"                 (optional quiet install)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Channel = if ($env:ALTOVPN_CHANNEL) { $env:ALTOVPN_CHANNEL.Trim().ToLowerInvariant() } else { "stable" }
$ApiUrl = switch ($Channel) {
    "beta"   { "https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/beta.json?ref=beta" }
    "stable" { "https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/stable.json?ref=main" }
    default  { throw "Unsupported ALTOVPN_CHANNEL '$Channel'. Expected 'stable' or 'beta'." }
}
$RawFallbackUrl = switch ($Channel) {
    "beta"   { "https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/beta/beta.json" }
    "stable" { "https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/stable.json" }
}

if (-not [Environment]::Is64BitOperatingSystem) {
    throw "ALTOVPN-WG requires 64-bit Windows 10 or Windows 11 (win-x64)."
}

Write-Host "==> Checking ALTOVPN-WG ($Channel channel)..." -ForegroundColor Cyan
try {
    $Manifest = Invoke-RestMethod -Uri $ApiUrl -Headers @{ "Accept" = "application/vnd.github.raw"; "User-Agent" = "ALTOVPN-Installer" }
} catch {
    $Manifest = Invoke-RestMethod -Uri $RawFallbackUrl -Headers @{ "Cache-Control" = "no-cache"; "User-Agent" = "ALTOVPN-Installer" }
}

# Prefer full setup (-setup.exe) so clean machines receive Desktop Client + AltoVpnWgHelper + WireGuard.
$SetupArtifact = if ($Manifest.wireGuardInstallArtifact -and $Manifest.wireGuardInstallArtifact.downloadUrl) {
    $Manifest.wireGuardInstallArtifact
} elseif ($Manifest.fallbackArtifact -and $Manifest.fallbackArtifact.downloadUrl) {
    $Manifest.fallbackArtifact
} else {
    $Manifest.artifact
}

if (-not $SetupArtifact -or -not $SetupArtifact.downloadUrl) {
    throw "No Windows installer artifact found in $ManifestUrl."
}

$Version      = [string]$Manifest.latestVersion
$FileName     = [System.IO.Path]::GetFileName([string]$SetupArtifact.fileName)
$DownloadUrl  = [string]$SetupArtifact.downloadUrl
$ExpectedHash = ([string]$SetupArtifact.sha256).Trim().ToUpperInvariant()
$ExpectedSize = [int64]$SetupArtifact.sizeBytes

$WorkDir = Join-Path $env:TEMP ("altovpn-wg-install-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
$TargetPath = Join-Path $WorkDir $FileName

try {
    Write-Host "==> Downloading ALTOVPN-WG $Version ($FileName)..." -ForegroundColor Cyan
    $PrevProgress = $ProgressPreference
    $ProgressPreference = "SilentlyContinue"
    try {
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $TargetPath -UseBasicParsing
    } finally {
        $ProgressPreference = $PrevProgress
    }

    $ActualSize = (Get-Item -LiteralPath $TargetPath).Length
    if ($ExpectedSize -gt 0 -and $ActualSize -ne $ExpectedSize) {
        throw "Downloaded size mismatch: expected $ExpectedSize bytes, got $ActualSize bytes."
    }

    Write-Host "==> Verifying SHA-256 checksum..." -ForegroundColor Cyan
    $ActualHash = (Get-FileHash -LiteralPath $TargetPath -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($ActualHash -ne $ExpectedHash) {
        throw "SHA-256 verification failed! Expected $ExpectedHash, got $ActualHash."
    }

    $Sig = Get-AuthenticodeSignature -LiteralPath $TargetPath
    if ($Sig.Status -ne [System.Management.Automation.SignatureStatus]::Valid) {
        throw "Authenticode signature check failed with status: $($Sig.Status) ($($Sig.StatusMessage))."
    }

    Write-Host "==> Checksum & Authenticode signature verified ($ActualHash)." -ForegroundColor Green
    $InstallerArgs = @()
    if ($env:ALTOVPN_QUIET -eq "1") {
        $InstallerArgs += "--quiet"
    }

    Write-Host "==> Launching ALTOVPN-WG Setup..." -ForegroundColor Cyan
    $Proc = if ($InstallerArgs.Count -gt 0) {
        Start-Process -FilePath $TargetPath -ArgumentList $InstallerArgs -Wait -PassThru
    } else {
        Start-Process -FilePath $TargetPath -Wait -PassThru
    }

    if ($Proc.ExitCode -ne 0) {
        throw "ALTOVPN-WG Setup exited with code $($Proc.ExitCode)."
    }

    Write-Host "==> ALTOVPN-WG $Version installed successfully!" -ForegroundColor Green
}
finally {
    Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
}
