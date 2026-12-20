#requires -Version 7.2
# 在独立目录执行导入和导出，保留仓库内的原始资源与预编译扩展。
[CmdletBinding()]
param(
    [string] $Godot = 'godot',
    [string] $Template,
    [string] $RcEdit,
    [string] $Zig,
    [string] $MakeNSIS
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Resolve-Executable([string] $Name) {
    return (Get-Command -Name $Name -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
}

function Invoke-Checked([string] $File, [string[]] $Options) {
    if ([IO.Path]::GetExtension($File) -ne '.exe') {
        & $File @Options | Write-Output
        if ($LASTEXITCODE -ne 0) { throw "命令失败 $File ($LASTEXITCODE)" }
        return
    }
    # GUI 版导出程序也要等到自检结束才能读取日志。
    $start = [Diagnostics.ProcessStartInfo]::new($File)
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
    foreach ($option in $Options) { $start.ArgumentList.Add($option) }
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) { throw "命令失败 $File ($($process.ExitCode))" }
    } finally { $process.Dispose() }
}

if (-not $IsWindows) { throw '请在 Windows x64 下运行此脚本。' }
$Godot = Resolve-Executable $Godot
if ($Zig) { $Zig = Resolve-Executable $Zig }
if ($MakeNSIS) { $MakeNSIS = Resolve-Executable $MakeNSIS }
if ($Template) { $Template = (Resolve-Path -LiteralPath $Template).Path }
if ($RcEdit) {
    $RcEdit = Resolve-Executable $RcEdit
    if (-not $Template) { throw '使用 RcEdit 时请显式指定原始 Windows 导出模板路径。' }
}
$source = Join-Path $PSScriptRoot '项目'
$version = [regex]::Match((Get-Content -Raw -LiteralPath "$source/project.godot"),'config/version="(\d+\.\d+\.\d+)"').Groups[1].Value
if (-not $version) { throw '无法读取工程版本。' }
$installer = Join-Path $PSScriptRoot '安装工程/Yuhuan.nsi'
if ((Get-Content -LiteralPath $installer -Raw) -notmatch ('!define VERSION "' + [regex]::Escape($version) + '"')) {
    throw '请先统一 project.godot 和 Yuhuan.nsi 中的版本号。'
}
$job = Join-Path $PSScriptRoot ('dist/' + $version + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
$project = Join-Path $job 'source'
$stage = Join-Path $job 'app'
$bundle = Join-Path $stage "桌面玉环-$version-便携版"
New-Item -ItemType Directory -Path $project, $bundle | Out-Null
foreach ($item in 'assets','native','scenes','scripts','export_presets.cfg','project.godot') {
    Copy-Item -LiteralPath (Join-Path $source $item) -Destination $project -Recurse
}
if ($Zig) {
    $lib = Join-Path $job 'YuhuanPulse.dll'
    Invoke-Checked $Zig @('cc','-target','x86_64-windows-gnu','-Os','-s','-shared',"$project/native/pulse.c",'-o',$lib,'-luser32','-lshell32','-lole32','-luuid','-lgdi32')
    Copy-Item -LiteralPath $lib -Destination "$project/native/YuhuanPulse.dll" -Force
}
if ($Template) {
    $localTemplate = Join-Path $job 'template.exe'
    Copy-Item -LiteralPath $Template -Destination $localTemplate
    if ($RcEdit) {
        $opts = @($localTemplate, '--set-icon', "$PSScriptRoot\安装工程\Yuhuan.ico",
            '--set-file-version', "$version.0", '--set-product-version', "$version.0",
            '--set-version-string','CompanyName','桌面玉环','--set-version-string','ProductName','桌面玉环',
            '--set-version-string','FileDescription','桌面玉环','--set-version-string','OriginalFilename','桌面玉环.exe')
        Invoke-Checked $RcEdit $opts
    }
    $preset = Join-Path $project 'export_presets.cfg'
    $text = (Get-Content -LiteralPath $preset -Raw).Replace('custom_template/release=""','custom_template/release="' + $localTemplate.Replace('\','/') + '"')
    Set-Content -LiteralPath $preset -Value $text -NoNewline -Encoding utf8
}
function Start-YuhuanBuildStep([string] $Label, [string] $Engine, [string[]] $Options) {
    $log = Join-Path $job "$Label.log"
    Invoke-Checked $Engine (@('--headless','--log-file',$log) + $Options)
    $logText = Get-Content -LiteralPath $log -Raw
    if (-not $logText -or $logText -match 'ERROR:' -or ($Label -eq 'check' -and $logText -notmatch 'YUHUAN_PREVIEW_OK')) {
        throw "未通过 $Label 检查，详见 $log"
    }
}
Start-YuhuanBuildStep 'import' $Godot @('--path',$project,'--import','--editor','--quit')
$app = Join-Path $bundle '桌面玉环.exe'
Start-YuhuanBuildStep 'export' $Godot @('--path',$project,'--export-release','Windows',$app)
Copy-Item -LiteralPath "$project/native/YuhuanPulse.dll" -Destination $bundle -Force
Copy-Item -LiteralPath "$PSScriptRoot/使用指南.txt","$PSScriptRoot/GODOT-LICENSES.txt" -Destination $bundle
# 使用系统自带的 .NET Framework 4 编译器，更新组件不依赖 PowerShell 或开发工具。
$csc = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
$metadata = Join-Path $job 'Version.cs'
Set-Content -LiteralPath $metadata -Encoding utf8 -Value @"
[assembly:System.Reflection.AssemblyTitle("桌面玉环更新")]
[assembly:System.Reflection.AssemblyVersion("$version.0")]
[assembly:System.Reflection.AssemblyFileVersion("$version.0")]
"@
Invoke-Checked $csc @('/nologo','/target:winexe','/platform:x64','/optimize+','/codepage:65001','/warnaserror',
    '/r:System.IO.Compression.dll','/r:System.IO.Compression.FileSystem.dll','/r:System.Web.Extensions.dll',
    "/win32icon:$PSScriptRoot\安装工程\Yuhuan.ico","/out:$bundle\YuhuanUpdate.exe",$metadata,
    "$PSScriptRoot\更新工程\Releases.cs","$PSScriptRoot\更新工程\Patch.cs","$PSScriptRoot\更新工程\Worker.cs")
Start-YuhuanBuildStep 'check' $app @('--quit-after','100','--','--check-preview')
$files = @('桌面玉环.exe','YuhuanPulse.dll','YuhuanUpdate.exe','使用指南.txt','GODOT-LICENSES.txt')
if (Compare-Object $files @(Get-ChildItem -LiteralPath $bundle -Force -Name)) { throw "便携包文件不符合预期，详见 $bundle" }
$archive = Join-Path $job "Yuhuan-$version-x64-Portable.zip"
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage,$archive)
$built = @($archive)
if ($MakeNSIS) {
    $setup = Join-Path $job "Yuhuan-$version-x64-Setup.exe"
    Invoke-Checked $MakeNSIS @('/INPUTCHARSET','UTF8','/V2',"/DAPPDIR=$bundle","/DPACKAGE=$setup",$installer)
    $built += $setup
}
$built | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + [IO.Path]::GetFileName($_) } | Set-Content -LiteralPath "$job/SHA256SUMS.txt" -Encoding utf8
Write-Output "构建完成 $job"

