param(
    [string]$Version,
    [string[]]$Note = @(),
    [switch]$SkipTests,
    [switch]$SkipBuild,
    [switch]$DryRun,
    [switch]$AllowDirtyWorktree
)

$ErrorActionPreference = "Stop"

if ([Console]::OutputEncoding.WebName -ne "utf-8")
{
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
}
$OutputEncoding = [Console]::OutputEncoding

$repoRoot = Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..")
$mobileRoot = Join-Path -Path $repoRoot -ChildPath "apps\mobile"
$apkPath = Join-Path -Path $mobileRoot -ChildPath "build\app\outputs\flutter-apk\app-release.apk"
$pubspecPath = Join-Path -Path $mobileRoot -ChildPath "pubspec.yaml"
$localConfigPath = Join-Path -Path $PSScriptRoot -ChildPath "deploy_android_release.local.ps1"

if (Test-Path -LiteralPath $localConfigPath -PathType Leaf)
{
    & $localConfigPath
    Write-Host "Loaded local release config: $localConfigPath"
}

function Get-RequiredEnvironmentValue
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [AllowEmptyString()]
        [string]$Value
    )

    if ([string]::IsNullOrWhiteSpace($Value))
    {
        throw "Missing environment variable: $Name"
    }

    return $Value.Trim()
}

function Get-OptionalEnvironmentValue
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [AllowEmptyString()]
        [string]$Value,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Default
    )

    if ([string]::IsNullOrWhiteSpace($Value))
    {
        return $Default
    }

    return $Value.Trim()
}

function Invoke-ReleaseCommand
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,

        [string]$WorkingDirectory
    )

    $display = "$FilePath $($Arguments -join ' ')"
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory))
    {
        $display = "cd $WorkingDirectory; $display"
    }

    if ($DryRun)
    {
        Write-Host "[dry-run] $display"
        return
    }

    if ([string]::IsNullOrWhiteSpace($WorkingDirectory))
    {
        & $FilePath @Arguments
    }
    else
    {
        Push-Location -LiteralPath $WorkingDirectory
        try
        {
            & $FilePath @Arguments
        }
        finally
        {
            Pop-Location
        }
    }

    if ($LASTEXITCODE -ne 0)
    {
        throw "Command failed with exit code $LASTEXITCODE`: $display"
    }
}

function ConvertTo-BashSingleQuoted
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    return "'" + $Value.Replace("'", "'\''") + "'"
}

function Join-BashCommand
{
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    return ($Arguments | ForEach-Object { ConvertTo-BashSingleQuoted $_ }) -join " "
}

function Read-MobileVersion
{
    $pubspec = Get-Content -LiteralPath $pubspecPath -Raw
    $match = [regex]::Match($pubspec, "(?m)^version:\s*(\S+)\s*$")
    if (-not $match.Success)
    {
        throw "Could not read version from $pubspecPath"
    }

    return $match.Groups[1].Value
}

function Test-AndroidReleaseEndpoint
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$Endpoint,

        [Parameter(Mandatory = $true)]
        [int]$ExpectedVersionCode
    )

    if ($DryRun)
    {
        Write-Host "[dry-run] verify endpoint $Endpoint"
        return
    }

    $response = Invoke-WebRequest -UseBasicParsing -Uri $Endpoint -TimeoutSec 30
    if ($response.StatusCode -ne 200)
    {
        throw "Release endpoint returned HTTP $($response.StatusCode): $Endpoint"
    }

    $payload = $response.Content | ConvertFrom-Json
    if (-not $payload.ok)
    {
        throw "Release endpoint returned ok=false: $Endpoint"
    }

    if ([int]$payload.release.versionCode -ne $ExpectedVersionCode)
    {
        throw "Release endpoint versionCode $($payload.release.versionCode) does not match $ExpectedVersionCode."
    }

    $apkResponse = Invoke-WebRequest -UseBasicParsing -Method Head -Uri $payload.release.apkUrl -TimeoutSec 30
    if ($apkResponse.StatusCode -ne 200)
    {
        throw "APK url returned HTTP $($apkResponse.StatusCode): $($payload.release.apkUrl)"
    }

    Write-Host "Release endpoint verified: $Endpoint"
}

if (-not $AllowDirtyWorktree)
{
    $status = & git -C $repoRoot status --porcelain
    if ($status)
    {
        throw "Working tree has uncommitted changes. Commit them or pass -AllowDirtyWorktree."
    }
}

if ([string]::IsNullOrWhiteSpace($Version))
{
    $Version = Read-MobileVersion
}

$versionParts = $Version.Split("+")
if ($versionParts.Count -ne 2 -or [string]::IsNullOrWhiteSpace($versionParts[0]))
{
    throw "Version must use Flutter format versionName+versionCode, for example 0.1.1+6."
}

$versionName = $versionParts[0]
$versionCode = 0
if (-not [int]::TryParse($versionParts[1], [ref]$versionCode) -or $versionCode -le 0)
{
    throw "Version code must be a positive integer: $Version"
}

$releaseHost = Get-RequiredEnvironmentValue -Name "PIKAFISH_RELEASE_HOST" -Value $env:PIKAFISH_RELEASE_HOST
$releaseUser = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_USER" -Value $env:PIKAFISH_RELEASE_USER -Default "root"
$releasePortText = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_PORT" -Value $env:PIKAFISH_RELEASE_PORT -Default "22"
$sshKey = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_SSH_KEY" -Value $env:PIKAFISH_RELEASE_SSH_KEY -Default ""
$publicBaseUrl = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_PUBLIC_BASE_URL" -Value $env:PIKAFISH_RELEASE_PUBLIC_BASE_URL -Default "http://$releaseHost"
$remoteApkDir = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_REMOTE_APK_DIR" -Value $env:PIKAFISH_RELEASE_REMOTE_APK_DIR -Default "/root/pikafish_app/download/android"
$remoteServerDir = Get-OptionalEnvironmentValue -Name "PIKAFISH_RELEASE_REMOTE_SERVER_DIR" -Value $env:PIKAFISH_RELEASE_REMOTE_SERVER_DIR -Default "/root/pikafish_app/server"

$releaseNotes = @()
if ($Note.Count -gt 0)
{
    $releaseNotes = $Note
}
elseif (-not [string]::IsNullOrWhiteSpace($env:PIKAFISH_RELEASE_NOTES))
{
    $releaseNotes = $env:PIKAFISH_RELEASE_NOTES -split "\|" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

if ($releaseNotes.Count -eq 0)
{
    throw "Pass at least one -Note value or set PIKAFISH_RELEASE_NOTES separated by |."
}

$releasePort = 0
if (-not [int]::TryParse($releasePortText, [ref]$releasePort) -or $releasePort -le 0)
{
    throw "PIKAFISH_RELEASE_PORT must be a positive integer."
}

$publicBaseUrl = $publicBaseUrl.TrimEnd("/")
$apkFileName = "pikafish-$versionName-$versionCode.apk"
$remoteApkPath = "$remoteApkDir/$apkFileName"
$apkUrl = "$publicBaseUrl/downloads/android/$apkFileName"
$releaseEndpoint = "$publicBaseUrl/api/app-release/latest?platform=android"
$sshTarget = "$releaseUser@$releaseHost"

Write-Host "Release version: $versionName+$versionCode"
Write-Host "APK url: $apkUrl"
Write-Host "Release endpoint: $releaseEndpoint"

if (-not $SkipBuild)
{
    Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("pub", "get") -WorkingDirectory $mobileRoot
    if (-not $SkipTests)
    {
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("analyze") -WorkingDirectory $mobileRoot
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("test") -WorkingDirectory $mobileRoot
    }
    Invoke-ReleaseCommand -FilePath "flutter" -Arguments @(
        "build",
        "apk",
        "--release",
        "--build-name",
        $versionName,
        "--build-number",
        $versionCode.ToString()
    ) -WorkingDirectory $mobileRoot
}
else
{
    Write-Host "Skipping Flutter build."
}

if (-not $DryRun -and -not (Test-Path -LiteralPath $apkPath -PathType Leaf))
{
    throw "Release APK not found: $apkPath"
}

$sshBaseArguments = @()
$scpBaseArguments = @()
if (-not [string]::IsNullOrWhiteSpace($sshKey))
{
    $sshBaseArguments += @("-i", $sshKey)
    $scpBaseArguments += @("-i", $sshKey)
}
$sshBaseArguments += @("-p", $releasePort.ToString())
$scpBaseArguments += @("-P", $releasePort.ToString())

$mkdirCommand = "mkdir -p $(ConvertTo-BashSingleQuoted $remoteApkDir)"
Invoke-ReleaseCommand -FilePath "ssh" -Arguments ($sshBaseArguments + @($sshTarget, $mkdirCommand))

Invoke-ReleaseCommand -FilePath "scp" -Arguments ($scpBaseArguments + @($apkPath, "${sshTarget}:$remoteApkPath"))

$manifestArguments = @(
    "node",
    "dist/appRelease/createAndroidReleaseManifestCli.js",
    "--apk",
    $remoteApkPath,
    "--apk-url",
    $apkUrl,
    "--version-name",
    $versionName,
    "--version-code",
    $versionCode.ToString()
)

foreach ($releaseNote in $releaseNotes)
{
    $manifestArguments += @("--note", $releaseNote)
}

$manifestArguments += @("--output", "data/app-release/android-latest.json")
$manifestCommand = "cd $(ConvertTo-BashSingleQuoted $remoteServerDir) && $(Join-BashCommand $manifestArguments)"
Invoke-ReleaseCommand -FilePath "ssh" -Arguments ($sshBaseArguments + @($sshTarget, $manifestCommand))

Test-AndroidReleaseEndpoint -Endpoint $releaseEndpoint -ExpectedVersionCode $versionCode

Write-Host "Android release published: $versionName+$versionCode"
