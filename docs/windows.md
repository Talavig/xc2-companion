# Eden Duo desktop on Windows x64

Peanuts Native remains the Android target. Use Windows for the Vulkan renderer when WSL reports llvmpipe. Keep using WSL for Python, the browser simulator and ZIP tests. This build uses Eden Duo's SDL CLI and a separate portable profile. It needs neither Qt nor an Android SDK.

## Setup

Start in WSL with the existing checkout. Export only tracked source to a new folder on the Windows drive. This keeps your WSL virtual environment and private files separate.

```bash
cd ~/dev/xc2-companion
git pull --ff-only
mkdir -p /mnt/f/xenoblade-companion/windows-src
git archive HEAD | tar -x -C /mnt/f/xenoblade-companion/windows-src
```

In a normal x64 Windows PowerShell session, review the proposed installations with the first command after changing folders. Run the second to install missing tools. WinGet may prompt for elevation or agreements.

```powershell
Set-Location F:\xenoblade-companion\windows-src
.\tools\install-eden-tools.ps1 -WhatIf
.\tools\install-eden-tools.ps1
```

Alternatively install Git, Python 3.12, VS 2022 Build Tools with Desktop development with C++ and a Windows SDK, LLVM 20.1.8 (including clang-cl and clang-scan-deps), and Vulkan SDK 1.4.341.1 yourself. Use the Visual Studio Installer's Modify option if Build Tools is installed without C++.

Open a fresh x64 PowerShell window. Use a short, dedicated local build path outside Git. Keep the same path for subsequent builds.

```powershell
Set-Location F:\xenoblade-companion\windows-src
.\tools\eden-windows.ps1 -Root F:\ed -Jobs 4
```

The script fetches a [pinned source revision](https://github.com/igawa6/eden-duo/tree/76f84436934333dd95bcf3e1b1373205847fd9aa), links the bundled Windows getopt library, and omits Unix-only signal registration. It loads the VS x64 toolchain, checks Clang against the installed headers, installs CMake and Ninja in a private Python environment and lets CMake fetch upstream dependencies. It builds target `yuzu-cmd`, runs `--version` and `--help`, then copies the repository's offline manifest and PNGs into the portable profile. Rebuilding refreshes this demo folder. No game files are needed for these steps.

For diagnostics, append `-PrepareOnly` to stop after source preparation, `-ConfigureOnly` to stop after CMake generation, or `-HarnessOnly` to compile the second-screen CLI harness and its prerequisites. Use `-Jobs 2` if memory runs low. A new root avoids stale CMake caches after changing compilers. Back up any local profile before replacing a build.

## Local runtime test

After the CLI startup checks pass, use the executable path printed by the script. The expected path for this revision is `F:\ed\build-76f84436\bin\eden-cli.exe`. The portable profile is the sibling `user` directory. Keep your own keys under `user\keys` and your own firmware NCAs under `user\nand\system\Contents\registered`. Never commit these or the portable profile.

Install your own 2.1.0 update once, then run your own game dump. Adjust the two filenames if needed. The install writes to the portable NAND and can replace an existing update.

```powershell
$cli = 'F:\ed\build-76f84436\bin\eden-cli.exe'
$games = 'F:\xenoblade-companion\games'
$install = Start-Process -FilePath $cli -ArgumentList ('--install "{0}\Xenoblade Chronicles 2 210.nsp"' -f $games) -Wait -PassThru
if ($install.ExitCode -ne 0) { throw 'Check the portable user log before launching.' }
& $cli --aux-window --game "$games\Xenoblade Chronicles 2.xci"
```

Check the game window, the second window and the three demo tabs. Confirm the game version in-game or in the log. Use `--aux-virtual` in place of `--aux-window` for windowless secondary rendering. These switches are present in the [harness](https://github.com/igawa6/eden-duo/blob/76f84436934333dd95bcf3e1b1373205847fd9aa/src/yuzu_cmd/dsmod_harness.cpp) even though its help text omits them.

The demo shows sample data. The [native module loader](https://github.com/igawa6/eden-duo/blob/76f84436934333dd95bcf3e1b1373205847fd9aa/src/core/mods/mod_module.cpp) explicitly rejects Windows native modules. Use declarative manifests here. Test any future Linux or Android shared-library reader on its own target. CLI startup alone does not establish GPU, game, or Peanuts compatibility.
