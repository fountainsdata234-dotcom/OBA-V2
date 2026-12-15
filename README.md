# OBA V2

A new Godot 4 project for the OBA V2 futuristic third-person shooter.

## Phase 1 baseline

- Engine: **Godot 4.7.2-stable**, standard GDScript build.
- Renderer: **Compatibility** (OpenGL ES 3), selected as the broad Android baseline.
- Target: Android debug APK, landscape.
- Android ABIs: ARM64 and ARM32 enabled for broader device coverage.
- Package ID placeholder: `com.obastudio.obav2` (confirm a final publisher-owned ID before Play Store release).
- No gameplay systems, paid services, secrets, release signing keys, or third-party assets are included yet.

## Headless Android build

The GitHub Actions workflow downloads the exact Godot editor and matching export templates, installs the Android SDK toolchain, imports the project headlessly, and exports a debug APK.

1. Open **Actions** in this repository.
2. Select **OBA V2 Android Debug Build**.
3. Choose **Run workflow**.
4. Open the completed run and download the `oba-v2-debug-apk` artifact.

A push to `main` also triggers the workflow when project or workflow files change. Documentation-only changes are ignored.

## Local validation (optional)

Install Godot 4.7.2-stable and its matching export templates, OpenJDK 17, and the Android SDK packages listed in the official Godot 4.7 Android export documentation. Then run:

```sh
godot --headless --editor --path . --import --quit
godot --headless --path . --export-debug "Android" build/oba-v2-debug.apk
```

## Zero-budget guardrails

- Keep this repository private.
- Do not add credentials, signing keystores, API keys, or private user data.
- No Git LFS is configured.
- Check the GitHub account's Actions usage and spending controls. Workflow runs consume the account's included allowance.
- Disable the workflow in **Actions → OBA V2 Android Debug Build → … → Disable workflow** if builds should pause.

## Phase gate

This repository currently contains only the initialization scene and Android build pipeline. Do not begin full gameplay implementation until the first Android APK is successfully built and tested.
