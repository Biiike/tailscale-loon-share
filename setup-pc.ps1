param(
    [string]$SharePath = "C:\Users\admin\Desktop",
    [string]$ShareName = "Desktop",
    [string]$ShareUser = "admin"
)

$ErrorActionPreference = "Stop"

# Re-launch as Administrator if not elevated
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $argList = @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", "`"$PSCommandPath`"",
        "-SharePath", "`"$SharePath`"",
        "-ShareName", "`"$ShareName`"",
        "-ShareUser", "`"$ShareUser`""
    )
    Write-Host "Requesting Administrator privileges (UAC)..."
    Start-Process -FilePath "powershell.exe" -ArgumentList $argList -Verb RunAs -Wait
    exit $LASTEXITCODE
}

Write-Host "[1/4] Checking Tailscale installation..."
$tailscaleExe = "C:\Program Files\Tailscale\tailscale.exe"
if (-not (Test-Path $tailscaleExe)) {
    Write-Host "Installing Tailscale via winget..."
    winget install --id Tailscale.Tailscale -e --source winget --accept-package-agreements --accept-source-agreements
} else {
    Write-Host "Tailscale is already installed."
}

Write-Host "[2/4] Ensuring SMB Server service (LanmanServer) is running..."
Set-Service -Name "LanmanServer" -StartupType Automatic
if ((Get-Service -Name "LanmanServer").Status -ne "Running") {
    Start-Service -Name "LanmanServer"
}

Write-Host "[3/4] Configuring SMB share '$ShareName' -> '$SharePath' for user '$ShareUser'..."
if (-not (Test-Path $SharePath)) {
    throw "Target share path does not exist: $SharePath"
}

$existingShare = Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue
if ($existingShare) {
    if ($existingShare.Path -ne $SharePath) {
        Remove-SmbShare -Name $ShareName -Force
        New-SmbShare -Name $ShareName -Path $SharePath -FullAccess $ShareUser | Out-Null
    } else {
        Grant-SmbShareAccess -Name $ShareName -AccountName $ShareUser -AccessRight Full -Force | Out-Null
    }
} else {
    New-SmbShare -Name $ShareName -Path $SharePath -FullAccess $ShareUser | Out-Null
}

Write-Host "[4/4] Configuring Windows Firewall rule for Tailscale SMB (100.64.0.0/10 -> TCP 445)..."
$ruleName = "Allow-SMB-Tailscale-In"
$existingRule = Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
if ($existingRule) {
    Remove-NetFirewallRule -DisplayName $ruleName
}
New-NetFirewallRule `
    -DisplayName $ruleName `
    -Direction Inbound `
    -Action Allow `
    -Protocol TCP `
    -LocalPort 445 `
    -RemoteAddress "100.64.0.0/10" `
    -Profile Any | Out-Null

Write-Host ""
Write-Host "Setup complete!"
if (Test-Path $tailscaleExe) {
    Write-Host "Starting Tailscale service and login check..."
    Start-Service -Name "Tailscale" -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    & $tailscaleExe up
    Write-Host "Tailscale IPv4:"
    & $tailscaleExe ip -4
}
