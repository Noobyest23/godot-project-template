# Android Keystore & Build Automation Setup Guide

This guide details how to generate production signing keystores, configure Godot release export presets, and automate Android `.aab` / `.apk` packaging via CLI and GitHub Actions CI/CD.

---

## 1. Generating a Release Keystore

To distribute your Godot game on the Google Play Store or sideload signed release APKs, you must sign the package with a private RSA release key.

Run the following command using the JDK `keytool` utility:

```bash
keytool -v -genkeypair \
  -keystore release.keystore \
  -alias release_alias \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storetype JKS
```

### Parameters:
- `-keystore release.keystore`: Destination file path for your keystore.
- `-alias release_alias`: Unique name/alias identifying the key within the keystore.
- `-keyalg RSA` & `-keysize 2048`: Recommended algorithm and key length.
- `-validity 10000`: Certificate validity in days (~27 years, meeting Google Play requirements).
- `-storetype JKS`: Java Keystore format compatible with Godot's Android export toolchain.

> [!IMPORTANT]
> Keep `release.keystore`, your store password, and alias password in a secure, backed-up location. **Never commit the keystore file or plain-text passwords into version control.**

---

## 2. Configuring Godot Export Presets

1. Open your Godot project.
2. Navigate to **Project > Export...** and select the **Android** preset.
3. Scroll to the **Signing** section:
   - **Keystore / Release**: Browse to the path of your `release.keystore` (e.g. `res://android/release.keystore` or an external path).
   - **Keystore / Release User**: Enter your key alias (e.g. `release_alias`).
   - **Keystore / Release Password**: Enter the password chosen during generation.
4. Verify the **Package** settings:
   - **Unique Name**: Set to your reverse-domain identifier (e.g., `com.mycompany.mygame`).
   - **Name**: User-facing application title.
   - **Signed**: Checked (`true`).
5. Verify the **Architectures** settings:
   - **arm64-v8a**: `true` (mandatory for Google Play 64-bit requirement).
   - **armeabi-v7a**: Optional (recommended `false` for modern devices unless targeting legacy 32-bit hardware).
6. Set **Export Format**:
   - For Google Play Store releases: select **AAB (Android App Bundle)** (`export_format=1` in `export_presets.cfg`).
   - For testing / direct installation on devices: select **APK** (`export_format=0`).

---

## 3. Command-Line Release Export Automation

You can export release builds headlessly from a terminal or automation runner:

### Exporting an Android App Bundle (.aab) for Google Play:
```bash
godot --headless --export-release "Android" build/Android/mygame-release.aab
```

### Exporting a Release APK for Direct Testing:
```bash
godot --headless --export-release "Android" build/Android/mygame-release.apk
```

---

## 4. GitHub Actions CI/CD Build Automation

To build signed release binaries in GitHub Actions without committing your keystore to Git:

### Step 1: Base64-encode your keystore file
Run this locally on Linux/macOS:
```bash
base64 -w 0 release.keystore > keystore_base64.txt
```
(On Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("release.keystore")) | Out-File keystore_base64.txt`)

### Step 2: Store Secrets in GitHub Repository
In your GitHub repository, go to **Settings > Secrets and variables > Actions** and add:
- `ANDROID_KEYSTORE_BASE64`: The full base64 string from `keystore_base64.txt`.
- `ANDROID_KEYSTORE_PASSWORD`: The keystore password.
- `ANDROID_KEYSTORE_ALIAS`: The key alias (e.g. `release_alias`).

### Step 3: GitHub Actions Workflow Snippet (`.github/workflows/android_release.yml`)

```yaml
name: Android Release Build

on:
  push:
    tags:
	  - 'v*.*.*'
  workflow_dispatch:

jobs:
  build-android:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout Code
        uses: actions/checkout@v4

      - name: Set up Java JDK
        uses: actions/setup-java@v4
        with:
		  distribution: 'temurin'
		  java-version: '17'

      - name: Set up Android SDK
        uses: android-actions/setup-android@v3

      - name: Decode Android Keystore
        run: |
          echo "${{ secrets.ANDROID_KEYSTORE_BASE64 }}" | base64 --decode > android_release.keystore

      - name: Setup Godot Engine
        uses: chickensoft-games/setup-godot@v2
        with:
          version: 4.7.2
          use-dotnet: false

      - name: Build Android Release AAB
        env:
          GODOT_ANDROID_KEYSTORE: android_release.keystore
          GODOT_ANDROID_KEYSTORE_PASS: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
          GODOT_ANDROID_KEYSTORE_ALIAS: ${{ secrets.ANDROID_KEYSTORE_ALIAS }}
        run: |
          mkdir -p build/Android
          godot --headless --export-release "Android" build/Android/project-template.aab

      - name: Upload Release Artifact
        uses: actions/upload-artifact@v4
        with:
          name: android-release-aab
          path: build/Android/project-template.aab
```

---

## 5. Google Play Console App Signing

When publishing to Google Play:
1. Google Play uses **Play Feature Delivery & Play App Signing**.
2. Your uploaded `release.keystore` acts as the **Upload Key**.
3. Google verifies your upload signature, strips the upload certificate, and re-signs your app with the permanent Google Play App Signing key before serving it to users.
4. If you ever lose your upload key, you can contact Google Play Support to register a new upload key without losing access to existing app updates or user ratings.

---

## 6. Checklist Before Publishing

- [ ] `godot_play_game_services/game_id` is set to your Google Play Console App ID in `export_presets.cfg`.
- [ ] `package/unique_name` matches your application ID in Google Play Console (e.g. `com.noobyest.project_template`).
- [ ] Version code (`version/code`) is incremented with each release upload.
- [ ] Internet and network state permissions (`permissions/internet=true`, `permissions/access_network_state=true`) are enabled.
- [ ] Proguard/R8 and Gradle build are enabled (`gradle_build/use_gradle_build=true`).
- [ ] Test on a physical device using `adb install` or Google Play Internal Testing track.
