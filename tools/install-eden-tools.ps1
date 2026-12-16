#requires -Version 5.1
# Optional Windows prerequisites. Run once, then open a new PowerShell session.
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Use x64 Windows PowerShell.'
}
$null = Get-Command winget.exe -ErrorAction Stop
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$packages = @()
if (!(Get-Command git.exe -ErrorAction SilentlyContinue)) { $packages += 'Git.Git' }
if (!(Get-Command python.exe -ErrorAction SilentlyContinue) -or
    (Get-Command python.exe).Source -like '*\Microsoft\WindowsApps\*') {
    $packages += 'Python.Python.3.12'
}
if (!(Test-Path $vswhere) -or !(& $vswhere -version '[17,18)' -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath)) {
    $packages += 'Microsoft.VisualStudio.2022.BuildTools'
}
if (!(Test-Path "$env:ProgramFiles\LLVM\bin\clang-cl.exe")) { $packages += 'LLVM.LLVM' }
if (!(Test-Path "$env:VULKAN_SDK\Bin\glslangValidator.exe")) { $packages += 'KhronosGroup.VulkanSDK' }
foreach ($id in $packages) {
    $options = @('install','--source','winget','--exact','--id',$id)
    switch ($id) {
        'Microsoft.VisualStudio.2022.BuildTools' {
            $options += @('--override','--passive --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended')
        }
        'LLVM.LLVM' { $options += @('--version','20.1.8') }
        'KhronosGroup.VulkanSDK' { $options += @('--version','1.4.341.1') }
    }
    if ($PSCmdlet.ShouldProcess($id,'Install with WinGet')) {
        & winget.exe @options
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed for $id. Check installation and restart if requested." }
    }
}
Write-Host 'Open a fresh PowerShell session before building.'
