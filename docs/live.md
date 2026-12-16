# Local validation checklist

1. Use a Vulkan-capable Linux computer for [Eden Duo desktop development](https://github.com/igawa6/eden-duo-companions/blob/main/docs/PORTING_A_GAME.md). The Peanuts desktop builder prepares content for Android. Eden Duo's development CLI hosts the virtual second screen.
2. Keep your own legally obtained game dump, 2.1.0 update, keys, firmware and backed-up saves outside the checkout. Verify the title ID and record the exact executable build ID locally. Version text alone cannot identify a build.
3. Load the demo with the game and use the CLI's `--aux-window` for interaction or `--aux-virtual` for captures. Verify PNGs, page actions, alignment and logs. The Python builder checks archive structure and references. The emulator determines manifest semantics.
4. Start live work with a single verified read-only HP binding. Replace the static sample page with dynamic widgets, gated on build match and loaded state. Hide values on unknown builds, missing saves and transitions. Compare HP and maximum HP against the game across two cold boots, party changes and reloads.
5. Prefer per-build JSON where sufficient. If a native reader is needed, use CMake, Ninja, a Linux C++ compiler and the Android NDK for linux-x86_64 and android-arm64-v8a. Pin the supported build ID and module hashes. Keep native tests fixture-only.
6. Before claiming support, verify installation, touch navigation, suspend/resume and frame pacing on an AYN Thor with Peanuts Native. Record emulator version and results without uploading game files.
