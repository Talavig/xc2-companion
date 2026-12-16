#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Root = "$env:LOCALAPPDATA\EdenDuoDev",
    [ValidateRange(1,32)][int]$Jobs = 4,
    [switch]$PrepareOnly,
    [switch]$ConfigureOnly,
    [switch]$HarnessOnly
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
# Upstream sets NOMINMAX for cl but not clang-cl. Keep minwindef.h from
# rewriting std::min/max in the shared second-screen routing header.
if (!(Get-Content -Raw $cmake).Contains('PRIVATE NOMINMAX')) {
    Add-Content -Encoding Ascii $cmake @'
if(MSVC)
    foreach(target IN ITEMS video_core core yuzu-cmd)
        target_compile_definitions(${target} PRIVATE NOMINMAX)
    endforeach()
endif()
'@
}
# Windows lacks SIGUSR1/2. Keep the .shot and .btn file controls.
$patch = Join-Path $PSScriptRoot 'eden-windows.patch'
if (!$harness.Contains("[[maybe_unused]] static void ScreenshotSignalHandler")) {
    Invoke-Checked git @('-C',$src,'apply','--whitespace=nowarn',$patch)
}
# WinDef erases the identifier "far". CacheDirectory is POSIX-only in practice.
$corePatch = Join-Path $PSScriptRoot 'eden-core-windows.patch'
if (!(Get-Content -Raw "$src\src\core\mods\mod_input_swipe.h").Contains('bool far_enough')) {
    Invoke-Checked git @('-C',$src,'apply','--whitespace=nowarn',$corePatch)
}
Write-Host "Prepared $revision at $src"
if ($PrepareOnly) { return }

# Use VS 2022 even if a second VS installation is newer.
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (!(Test-Path $vswhere)) { throw 'Run install-eden-tools.ps1 first.' }
$vs = & $vswhere -latest -version '[17,18)' -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs) { throw 'Install VS 2022 Desktop development with C++ and a Windows SDK.' }
$bat = "$vs\VC\Auxiliary\Build\vcvars64.bat"
$vars = & cmd.exe /d /c "`"$bat`" >nul && set"
if ($LASTEXITCODE -ne 0) { throw 'Could not load the VS 2022 x64 toolchain.' }
foreach ($item in $vars) {
    if ($item -match '^([^=]+)=(.*)$') {
        [Environment]::SetEnvironmentVariable($Matches[1],$Matches[2],'Process')
    }
}
$bin = "$Root\tools\Scripts"
if (!(Test-Path "$bin\python.exe")) {
    Invoke-Checked python @('-m','venv',"$Root\tools")
}
if (!(Test-Path "$bin\cmake.exe") -or !(Test-Path "$bin\ninja.exe")) {
    Invoke-Checked "$bin\python.exe" @('-m','pip','install','cmake==4.5.1','ninja==1.13.2')
}
$env:Path = "$bin;$env:ProgramFiles\LLVM\bin;$env:VULKAN_SDK\Bin;$env:Path"
$llvm = (Get-Command clang-cl.exe -ErrorAction Stop).Source
$cmakeExe = "$bin\cmake.exe"
$version = & $llvm --version | Select-Object -First 1
if ($version -notmatch 'clang version (\d+)' -or [int]$Matches[1] -lt 19) {
    throw 'Install LLVM 20.1.8 for Windows, then restart PowerShell.'
}
# Catch incompatible compiler/STL pairs before downloading project dependencies.
Set-Content -Encoding Ascii "$Root\check.cpp" '#include <version>'
Invoke-Checked $llvm @('/nologo','/std:c++latest','/Zs',"$Root\check.cpp")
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
if ($HarnessOnly) {
    Invoke-Checked ninja @('-C',$out,'-j',"$Jobs",'src/yuzu_cmd/CMakeFiles/yuzu-cmd.dir/dsmod_harness.cpp.obj')
    return
}
$buildArgs = @('--build',$out,'--target','yuzu-cmd','--parallel',"$Jobs")
if ($env:GITHUB_ACTIONS -eq 'true') { $buildArgs += @('--','-k','0') }
Invoke-Checked $cmakeExe $buildArgs
$exe = (Get-ChildItem $out -Recurse -Filter eden-cli.exe | Select-Object -First 1).FullName
if (!$exe) { throw 'eden-cli.exe was not generated' }
# Keep the emulator profile separate from any standard Eden installation.
$profileDir = Join-Path (Split-Path $exe) 'user'
$null = New-Item -Force -ItemType Directory -Path $profileDir
foreach ($flag in '--version','--help') {
    $proc = Start-Process $exe -ArgumentList $flag -PassThru -NoNewWindow
    if (!$proc.WaitForExit(30000)) { $proc.Kill(); throw "$flag timed out" }
    if ($proc.ExitCode -ne 0) { throw "$flag failed: $($proc.ExitCode)" }
}
Write-Host "Verified CLI startup: $exe"

# Copy only the offline images and manifest. Never import keys or games automatically.
$assets = Join-Path $PSScriptRoot '..\packages\XenobladeChronicles2\dualscreen'
$dest = Join-Path $profileDir 'load\0100E95004038000\XC2-Offline-Demo\dualscreen'
$null = New-Item -ItemType Directory -Force -Path $dest
Copy-Item -LiteralPath "$assets\manifest.json" -Destination $dest
Copy-Item -Path "$assets\*.png" -Destination $dest
Write-Host "Staged XC2 offline demo in $dest"
