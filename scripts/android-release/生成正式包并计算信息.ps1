param(
    [switch]$SkipBuild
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

function ConvertFrom-CodePoint
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$Hex
    )

    return -join ($Hex -split " " | ForEach-Object { [char][Convert]::ToInt32($_, 16) })
}

function Invoke-ReleaseCommand
{
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    Write-Host "$(ConvertFrom-CodePoint '6267 884C'): $FilePath $($Arguments -join ' ')"
    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0)
    {
        $message = ConvertFrom-CodePoint "547D 4EE4 6267 884C 5931 8D25"
        $exitCode = ConvertFrom-CodePoint "9000 51FA 7801"
        throw "$message`: $FilePath $($Arguments -join ' '), $exitCode $LASTEXITCODE"
    }
}

if (-not $SkipBuild)
{
    Push-Location -LiteralPath $mobileRoot
    try
    {
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("pub", "get")
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("analyze")
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("test")
        Invoke-ReleaseCommand -FilePath "flutter" -Arguments @("build", "apk", "--release")
    }
    finally
    {
        Pop-Location
    }
}
else
{
    Write-Host "$(ConvertFrom-CodePoint '5DF2 8DF3 8FC7 6784 5EFA 6B65 9AA4')$(ConvertFrom-CodePoint '3002')"
}

if (-not (Test-Path -LiteralPath $apkPath -PathType Leaf))
{
    $missingApk = ConvertFrom-CodePoint "672A 627E 5230"
    $suggestion = ConvertFrom-CodePoint "8BF7 5148 751F 6210 6B63 5F0F 5305 FF0C 6216 53BB 6389 0020 002D 0053 006B 0069 0070 0042 0075 0069 006C 0064 0020 8BA9 811A 672C 81EA 52A8 6784 5EFA"
    throw "$missingApk release APK: $apkPath$(ConvertFrom-CodePoint '3002')$suggestion$(ConvertFrom-CodePoint '3002')"
}

$apkItem = Get-Item -LiteralPath $apkPath
$sha256 = (Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash.ToLowerInvariant()

Write-Host "APK $(ConvertFrom-CodePoint '8DEF 5F84'): $($apkItem.FullName)"
Write-Host "APK $(ConvertFrom-CodePoint '5927 5C0F'): $($apkItem.Length) $(ConvertFrom-CodePoint '5B57 8282')"
Write-Host "SHA256: $sha256"
Write-Host "$(ConvertFrom-CodePoint '4E0B 4E00 6B65 FF1A 8BF7 5C06') APK $(ConvertFrom-CodePoint '4E0A 4F20 5230 670D 52A1 5668') downloads/android $(ConvertFrom-CodePoint '76EE 5F55')$(ConvertFrom-CodePoint '3002')"
