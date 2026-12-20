#requires -Version 7.2
# 在自己的构建目录下运行。仅使用本仓库新构建的可信包。
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Job,
    [string]$Previous,
    [switch]$Quick
)
$ErrorActionPreference = 'Stop'
$Job = (Resolve-Path -LiteralPath $Job).Path
$src = Split-Path -Parent $PSScriptRoot
$version = [regex]::Match((Get-Content -LiteralPath "$Job\Version.cs" -Raw),'AssemblyVersion\("(\d+\.\d+\.\d+)\.0"\)').Groups[1].Value
if (-not $version) { throw "找不到构建版本号" }
$sums = Get-Content -LiteralPath "$Job\SHA256SUMS.txt"
foreach ($ext in 'Portable.zip','Setup.exe') {
    if ($ext -eq 'Setup.exe' -and $Quick) { continue }
    $file = "Yuhuan-$version-x64-$ext"
    $hash = (Get-FileHash -LiteralPath "$Job\$file" -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($sums -notcontains "$hash  $file") { throw "校验未通过 $file" }
}
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$out = Join-Path $Job 'tests'
New-Item -ItemType Directory -Path $out -Force | Out-Null
& $csc /nologo /target:exe /platform:x64 /optimize+ /warnaserror /codepage:65001 /main:Suite "/out:$out\Smoke.exe" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Web.Extensions.dll "$src\Releases.cs" "$src\Patch.cs" "$src\Worker.cs" "$PSScriptRoot\Smoke.cs"
if ($LASTEXITCODE -ne 0) { throw "编译测试失败" }
$argList = @($Job, $version)
if ($Quick) { $argList += '--quick' }
elseif ($Previous) { $argList += (Resolve-Path -LiteralPath $Previous).Path }
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
try {
    $env:TEMP = $out
    $env:TMP = $out
    & "$out\Smoke.exe" @argList
    if ($LASTEXITCODE -ne 0) { throw "升级测试未通过" }
} finally {
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
}
