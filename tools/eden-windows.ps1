#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Root = "$env:LOCALAPPDATA\EdenDuoDev",
    [ValidateRange(1,32)][int]$Jobs = 4,
    [switch]$PrepareOnly,
    [switch]$ConfigureOnly
)
$ErrorActionPreference = 'Stop'
$revision = '76f84436934333dd95bcf3e1b1373205847fd9aa'
if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Use 64-bit Windows PowerShell on x64 Windows.'
}
function Invoke-Checked([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with code $LASTEXITCODE" }
}
$Root = [IO.Path]::GetFullPath($Root)
$src = Join-Path $Root "src-$($revision.Substring(0,8))"
$out = Join-Path $Root "build-$($revision.Substring(0,8))"
if (!(Test-Path "$src\.git")) {
    if (Test-Path $src) { throw "Choose another -Root. Existing directory: $src" }
    Invoke-Checked git @('init','-q',$src)
}
if (!(Test-Path "$src\src\yuzu_cmd\duo_cmd.cmake")) {
    Invoke-Checked git @('-C',$src,'fetch','--depth=1','https://github.com/igawa6/eden-duo.git',$revision)
    Invoke-Checked git @('-C',$src,'-c','core.autocrlf=false','checkout','--detach',$revision)
}
if ((git -C $src rev-parse HEAD) -ne $revision) { throw 'Unexpected source revision. Use a fresh -Root.' }
$harness = Get-Content -Raw "$src\src\yuzu_cmd\dsmod_harness.cpp"
foreach ($option in 'aux-window','aux-virtual','install') {
    if (!$harness.Contains('"' + $option + '"')) { throw "Missing CLI option $option" }
}
# The Windows CLI includes getopt.h directly. Core's private linkage does not export it.
$cmake = "$src\src\yuzu_cmd\duo_cmd.cmake"
$line = 'target_link_libraries(yuzu-cmd PRIVATE getopt)'
if (!(Get-Content -Raw $cmake).Contains($line)) {
    Add-Content -Encoding Ascii $cmake "`nif(MSVC)`n    $line`nendif()"
}
# Windows lacks SIGUSR1/2. Keep the .shot and .btn file controls.
$patch = Join-Path $PSScriptRoot 'eden-windows.patch'
if (!$harness.Contains("#ifndef _WIN32" + [char]10 + "    std::signal(SIGUSR1")) {
    Invoke-Checked git @('-C',$src,'apply','--whitespace=nowarn',$patch)
}
Write-Host "Prepared $revision at $src"
if ($PrepareOnly) { return }

$llvm = (Get-Command clang-cl.exe -ErrorAction SilentlyContinue).Source
$cmakeExe = (Get-Command cmake.exe -ErrorAction Stop).Source
$ninja = (Get-Command ninja.exe -ErrorAction Stop).Source
& "$src\tools\windows\load-msvc-env.ps1"
if (!$llvm) { $llvm = (Get-Command clang-cl.exe -ErrorAction Stop).Source }
$env:Path = "$(Split-Path $llvm);$(Split-Path $ninja);$env:VULKAN_SDK\Bin;$env:Path"
foreach ($tool in 'cl.exe','clang-scan-deps.exe','glslangValidator.exe','python.exe') {
    Get-Command $tool -ErrorAction Stop | Select-Object Name,Source
}
Invoke-Checked python @('-c','import sys; sys.exit(sys.version_info < (3,10))')
Invoke-Checked $llvm @('--version')
Invoke-Checked $cmakeExe @('--version')
Invoke-Checked $cmakeExe @('-S',$src,'-B',$out,'-G','Ninja',
    '-DCMAKE_BUILD_TYPE=Release','-DCMAKE_C_COMPILER=clang-cl','-DCMAKE_CXX_COMPILER=clang-cl',
    '-DYUZU_CMD=ON','-DENABLE_QT=OFF','-DYUZU_TESTS=OFF','-DBUILD_TESTING=OFF',
    '-DEDEN_DSMOD_BUILD_DEV_TOOLS=OFF')
if ($ConfigureOnly) { return }
Invoke-Checked $cmakeExe @('--build',$out,'--target','yuzu-cmd','--parallel',"$Jobs")
$exe = (Get-ChildItem $out -Recurse -Filter eden-cli.exe | Select-Object -First 1).FullName
if (!$exe) { throw 'eden-cli.exe was not generated' }
foreach ($flag in '--version','--help') {
    $proc = Start-Process $exe -ArgumentList $flag -PassThru -NoNewWindow
    if (!$proc.WaitForExit(30000)) { $proc.Kill(); throw "$flag timed out" }
    if ($proc.ExitCode -ne 0) { throw "$flag failed: $($proc.ExitCode)" }
}
Write-Host "Verified CLI startup: $exe"
