#!/usr/bin/env python3
"""
Yash Study Hub - one-time Android setup helper.

Run it ONCE right after `flutter create` has generated the android/ folder
(the GitHub build workflow runs it automatically):

    python3 tools/patch_android.py            (from the flutter-app folder)
    python3 tools/patch_android.py <folder>   (or give the project folder)

What it does (safe to run again and again):
  1. Sets the app id to  com.yashstudyhub.app  (must match Firebase).
  2. Makes sure the minimum Android version (minSdk) is at least 23, which
     the Firebase libraries need.
  3. Puts the correct AndroidManifest.xml in place (permissions, links,
     no screen-orientation lock so video fullscreen can rotate).
  4. Replaces the default Flutter launcher icon with the Yash Study Hub logo
     (ready-made PNGs in tools/icons/mipmap-*/).
  0. (Runs first) Works around a long-standing bug in some OLDER Flutter
     plugins: their own android/build.gradle (published by the plugin
     author, not us) reads compileSdkVersion the old way and crashes with
     "compileSdkVersion is not specified" against a current Flutter SDK.
     Seen so far in package_info_plus and wakelock_plus, but it can hit any
     old-enough plugin - this makes the value available everywhere such a
     plugin might look for it, so the next one also finds it.
  5. Push notifications: a small white status-bar icon (tools/notify_icons/)
     and the standard Firebase "google-services" setup (google-services.json
     is generated from lib/firebase_options.dart, so there is one source of
     truth). If anything about the Gradle files looks unexpected, step 5b is
     skipped completely - nothing is half-applied.
  5c. Crashlytics: adds the Firebase Crashlytics Gradle plugin (crash reports) on top of 5b.
  6. STABLE SIGNING: if the CI workflow has already written
     android/key.properties (from the ANDROID_KEYSTORE_BASE64 /
     ANDROID_KEYSTORE_PASSWORD secrets), release builds are signed with that
     same key every time, so a new APK installs as an UPDATE over the old
     one instead of needing an uninstall. Purely additive - if key.properties
     is missing, nothing changes and the release build signs with the debug
     key exactly as before.
  7. Bumps the Kotlin Gradle plugin version (see KOTLIN_VERSION above) -
     the Firebase SDK versions this app depends on need a newer Kotlin than
     the one Flutter's own template ships by default.
  8. Swaps the old proguard-android.txt (which newer R8 refuses outright)
     for proguard-android-optimize.txt in the release buildType.
  9. Raises android/app's OWN compileSdk (separate from step 0's shims) to
     COMPAT_SDK, so it satisfies plugins whose AAR metadata now demands a
     higher compileSdk than flutter.compileSdkVersion resolves to on its own.

It never touches lib/, pubspec.yaml or assets/.
"""
import os
import re
import shutil
import sys

APP_ID = "com.yashstudyhub.app"
MIN_SDK = 23
COMPAT_SDK = 36  # file_picker's flutter_plugin_android_lifecycle dependency now requires >=36


CRASHLYTICS_PLUGIN_VERSION = "3.0.7"  # Firebase Crashlytics Gradle plugin (needs AGP 8.1+ and google-services 4.4.1+)
GMS_PLUGIN_VERSION = "4.4.2"  # 4.3.x can crash under AGP 8+; 4.4.x is the AGP-8-safe line
KOTLIN_VERSION = "2.2.20"  # confirmed minimum from Flutter's own "Kotlin version too old" build warning


def read_android_firebase_options(root):
    """Reads the Android block of lib/firebase_options.dart. None if unusable."""
    path = os.path.join(root, "lib", "firebase_options.dart")
    if not os.path.isfile(path):
        return None
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"FirebaseOptions\s+android\s*=\s*FirebaseOptions\((.*?)\);", text, re.S)
    if not m:
        return None
    values = {}
    for key in ("apiKey", "appId", "messagingSenderId", "projectId", "storageBucket"):
        mm = re.search(key + r"\s*:\s*'([^']*)'", m.group(1))
        if not mm or not mm.group(1) or "REPLACE" in mm.group(1):
            return None
        values[key] = mm.group(1)
    return values


def build_google_services_json(v):
    import json

    data = {
        "project_info": {
            "project_number": v["messagingSenderId"],
            "project_id": v["projectId"],
            "storage_bucket": v["storageBucket"],
        },
        "client": [
            {
                "client_info": {
                    "mobilesdk_app_id": v["appId"],
                    "android_client_info": {"package_name": APP_ID},
                },
                "oauth_client": [],
                "api_key": [{"current_key": v["apiKey"]}],
                "services": {"appinvite_service": {"other_platform_oauth_client": []}},
            }
        ],
        "configuration_version": "1",
    }
    return json.dumps(data, indent=2) + "\n"


def setup_google_services(root, android_dir, app_gradle_path):
    """Step 5b. Returns a short status text. Never leaves things half-applied."""
    settings_path = None
    for name in ("settings.gradle", "settings.gradle.kts"):
        candidate = os.path.join(android_dir, name)
        if os.path.isfile(candidate):
            settings_path = candidate
            break
    if settings_path is None:
        return "skipped (android/settings.gradle not found)"

    with open(settings_path, encoding="utf-8") as f:
        settings_text = f.read()
    with open(app_gradle_path, encoding="utf-8") as f:
        app_text = f.read()

    json_path = os.path.join(os.path.dirname(app_gradle_path), "google-services.json")
    if "com.google.gms.google-services" in settings_text and "com.google.gms.google-services" in app_text:
        return "already set up"

    options = read_android_firebase_options(root)
    if options is None:
        return "skipped (could not read the Android block of lib/firebase_options.dart)"

    # settings.gradle(.kts): declare the plugin (apply false) next to the Android one
    m_settings = re.search(
        r'\n([ \t]*)id\s*(\()?\s*["\']com\.android\.application["\']\s*\)?\s+version\s+["\'][^"\']+["\']\s+apply\s+false',
        settings_text,
    )
    # app/build.gradle(.kts): apply the plugin right after the Android application plugin
    m_app = re.search(r'\n([ \t]*)id[ \t]*(\()?[ \t]*["\']com\.android\.application["\'][ \t]*\)?', app_text)
    if not m_settings or not m_app:
        return "skipped (the Gradle files look different from the expected Flutter template)"

    def line_for(match, with_version):
        indent, paren = match.group(1), match.group(2)
        if paren:
            body = 'id("com.google.gms.google-services")'
            if with_version:
                body += ' version "%s" apply false' % GMS_PLUGIN_VERSION
        else:
            body = 'id "com.google.gms.google-services"'
            if with_version:
                body += ' version "%s" apply false' % GMS_PLUGIN_VERSION
        return "\n" + indent + body

    if "com.google.gms.google-services" not in settings_text:
        settings_text = settings_text[: m_settings.end()] + line_for(m_settings, True) + settings_text[m_settings.end():]
    if "com.google.gms.google-services" not in app_text:
        app_text = app_text[: m_app.end()] + line_for(m_app, False) + app_text[m_app.end():]

    # everything matched - now write (json first, so a plugin is never applied without it)
    with open(json_path, "w", encoding="utf-8") as f:
        f.write(build_google_services_json(options))
    with open(settings_path, "w", encoding="utf-8") as f:
        f.write(settings_text)
    with open(app_gradle_path, "w", encoding="utf-8") as f:
        f.write(app_text)
    return "done (google-services.json created + plugin %s applied)" % GMS_PLUGIN_VERSION


def setup_crashlytics(android_dir, app_gradle_path):
    """Step 5c. Adds the Firebase Crashlytics Gradle plugin right after the
    google-services plugin (same all-or-nothing style as setup_google_services:
    if anything looks unexpected nothing is changed and the app still builds,
    crash reports just will not be uploaded)."""
    settings_path = None
    for name in ("settings.gradle", "settings.gradle.kts"):
        candidate = os.path.join(android_dir, name)
        if os.path.isfile(candidate):
            settings_path = candidate
            break
    if settings_path is None:
        return "skipped (android/settings.gradle not found)"

    with open(settings_path, encoding="utf-8") as f:
        settings_text = f.read()
    with open(app_gradle_path, encoding="utf-8") as f:
        app_text = f.read()

    if "com.google.firebase.crashlytics" in settings_text and "com.google.firebase.crashlytics" in app_text:
        return "already set up"
    if "com.google.gms.google-services" not in settings_text or "com.google.gms.google-services" not in app_text:
        return "skipped (google-services is not set up, and Crashlytics needs it)"

    m_settings = re.search(
        r'\n([ \t]*)id\s*(\()?\s*["\']com\.google\.gms\.google-services["\']\s*\)?\s+version\s+["\'][^"\']+["\']\s+apply\s+false',
        settings_text,
    )
    m_app = re.search(r'\n([ \t]*)id[ \t]*(\()?[ \t]*["\']com\.google\.gms\.google-services["\'][ \t]*\)?', app_text)
    if not m_settings or not m_app:
        return "skipped (the Gradle files look different from the expected layout)"

    def line_for(match, with_version):
        indent, paren = match.group(1), match.group(2)
        body = 'id("com.google.firebase.crashlytics")' if paren else 'id "com.google.firebase.crashlytics"'
        if with_version:
            body += ' version "%s" apply false' % CRASHLYTICS_PLUGIN_VERSION
        return "\n" + indent + body

    if "com.google.firebase.crashlytics" not in settings_text:
        settings_text = settings_text[: m_settings.end()] + line_for(m_settings, True) + settings_text[m_settings.end():]
    if "com.google.firebase.crashlytics" not in app_text:
        app_text = app_text[: m_app.end()] + line_for(m_app, False) + app_text[m_app.end():]

    with open(settings_path, "w", encoding="utf-8") as f:
        f.write(settings_text)
    with open(app_gradle_path, "w", encoding="utf-8") as f:
        f.write(app_text)
    return "done (Crashlytics plugin %s applied)" % CRASHLYTICS_PLUGIN_VERSION


def patch_legacy_plugin_compat(root):
    """Step 0 (see module docstring). Returns a short status string."""
    touched = []

    # A) android/local.properties - the flat "flutter.xVersion=NN" lines
    #    some old plugins still read directly, instead of the modern
    #    `flutter.compileSdkVersion` Gradle extension.
    local_props = os.path.join(root, "android", "local.properties")
    if os.path.isfile(local_props):
        with open(local_props, encoding="utf-8") as f:
            text = f.read()
        needed = {
            "flutter.compileSdkVersion": str(COMPAT_SDK),
            "flutter.targetSdkVersion": str(COMPAT_SDK),
            "flutter.minSdkVersion": str(MIN_SDK),
        }
        added = False
        for key, value in needed.items():
            if not re.search(r"(?m)^%s=" % re.escape(key), text):
                if text and not text.endswith("\n"):
                    text += "\n"
                text += "%s=%s\n" % (key, value)
                added = True
        if added:
            with open(local_props, "w", encoding="utf-8") as f:
                f.write(text)
            touched.append("local.properties")

    # B) android/build.gradle(.kts) - the ROOT one (android/app has its own,
    #    untouched by this). Old plugins also look here, via
    #    rootProject.ext.compileSdkVersion. Root project code runs before
    #    any plugin subproject is configured, so plain numbers set at the
    #    very top are visible to every plugin by the time it evaluates.
    root_gradle = None
    for name in ("build.gradle", "build.gradle.kts"):
        candidate = os.path.join(root, "android", name)
        if os.path.isfile(candidate):
            root_gradle = candidate
            break
    if root_gradle is not None:
        with open(root_gradle, encoding="utf-8") as f:
            text = f.read()
        if "YASH_STUDY_HUB_LEGACY_PLUGIN_COMPAT" not in text:
            if root_gradle.endswith(".kts"):
                block = (
                    "// YASH_STUDY_HUB_LEGACY_PLUGIN_COMPAT: some older plugins read these\n"
                    "// old-style values instead of the modern flutter.compileSdkVersion API.\n"
                    "extra[\"compileSdkVersion\"] = %d\n"
                    "extra[\"targetSdkVersion\"] = %d\n"
                    "extra[\"minSdkVersion\"] = %d\n\n"
                ) % (COMPAT_SDK, COMPAT_SDK, MIN_SDK)
            else:
                block = (
                    "// YASH_STUDY_HUB_LEGACY_PLUGIN_COMPAT: some older plugins read these\n"
                    "// old-style values instead of the modern flutter.compileSdkVersion API.\n"
                    "ext {\n"
                    "    compileSdkVersion = %d\n"
                    "    targetSdkVersion = %d\n"
                    "    minSdkVersion = %d\n"
                    "}\n\n"
                ) % (COMPAT_SDK, COMPAT_SDK, MIN_SDK)
            with open(root_gradle, "w", encoding="utf-8") as f:
                f.write(block + text)
            touched.append(os.path.basename(root_gradle))

    if not touched:
        return "already in place"
    return "added to " + " + ".join(touched)


def setup_release_signing(gradle, is_kts):
    """Step 6 (see module docstring). Defines a `release` signingConfig (from
    android/key.properties when present), then points the release buildType
    at it by patching that buildType's OWN default line IN PLACE, instead of
    adding a second, separate `buildTypes { release { ... } } }` block.

    This matters: Flutter's generated template already ships
        release { signingConfig signingConfigs.debug }
    further down in the same file. Gradle applies buildType configuration
    blocks in file order, so a second, separate block placed earlier (e.g.
    right after `android {`) runs FIRST - and its conditional assignment is
    then silently overwritten by that later, unconditional line. The build
    still succeeds, just silently signed with the CI runner's own fresh
    debug key every time (a different one on every run, since GitHub
    Actions never persists ~/.android between runs). Patching the original
    line in place avoids that ordering trap entirely: there is only ever
    one assignment, and it is the one Gradle keeps.

    Purely additive otherwise: a missing key.properties (secrets not added
    yet) leaves today's working debug-signed build untouched."""
    with open(gradle, encoding="utf-8") as f:
        text = f.read()
    if "YASH_STUDY_HUB_RELEASE_SIGNING" in text:
        return "already in place"

    if is_kts:
        needed_imports = ""
        if "import java.util.Properties" not in text:
            needed_imports += "import java.util.Properties\n"
        if "import java.io.FileInputStream" not in text:
            needed_imports += "import java.io.FileInputStream\n"
        if needed_imports:
            # Must go at the very top: Kotlin scripts require imports before
            # any other code, and this also avoids Gradle's own `java`
            # (JavaPluginExtension) accessor shadowing `java.util` / `java.io`
            # when referenced with the full "java.xxx" prefix further below.
            text = needed_imports + "\n" + text

        signing_configs_block = (
            "\n    signingConfigs {\n"
            "        create(\"release\") {\n"
            "            val keyPropsFile = rootProject.file(\"key.properties\")\n"
            "            if (keyPropsFile.exists()) {\n"
            "                val keystoreProperties = Properties()\n"
            "                keystoreProperties.load(FileInputStream(keyPropsFile))\n"
            "                keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
            "                keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
            "                storeFile = rootProject.file(keystoreProperties[\"storeFile\"] as String)\n"
            "                storePassword = keystoreProperties[\"storePassword\"] as String\n"
            "            }\n"
            "        }\n"
            "    }\n"
        )
        # Flutter's own default line inside buildTypes { release { ... } }.
        default_pattern = r'signingConfig\s*=\s*signingConfigs\.getByName\(\s*["\']debug["\']\s*\)'
        replacement = (
            "signingConfig = // YASH_STUDY_HUB_RELEASE_SIGNING: stable key once key.properties exists (from CI secrets); debug key otherwise, same as before\n"
            "                if (rootProject.file(\"key.properties\").exists()) signingConfigs.getByName(\"release\") else signingConfigs.getByName(\"debug\")"
        )
        buildtypes_fallback = (
            "\n    buildTypes {\n"
            "        getByName(\"release\") {\n"
            "            // YASH_STUDY_HUB_RELEASE_SIGNING (fallback path - the expected default\n"
            "            // signingConfig line was not found in this file). Verify manually that no\n"
            "            // OTHER buildTypes { release {...} } block appears later in this same file,\n"
            "            // as a later one would silently override this assignment back to debug.\n"
            "            if (rootProject.file(\"key.properties\").exists()) {\n"
            "                signingConfig = signingConfigs.getByName(\"release\")\n"
            "            }\n"
            "        }\n"
            "    }\n"
        )
    else:
        signing_configs_block = (
            "\n    signingConfigs {\n"
            "        release {\n"
            "            def keyPropsFile = rootProject.file(\"key.properties\")\n"
            "            if (keyPropsFile.exists()) {\n"
            "                def keystoreProperties = new Properties()\n"
            "                keystoreProperties.load(new FileInputStream(keyPropsFile))\n"
            "                keyAlias keystoreProperties[\"keyAlias\"]\n"
            "                keyPassword keystoreProperties[\"keyPassword\"]\n"
            "                storeFile rootProject.file(keystoreProperties[\"storeFile\"])\n"
            "                storePassword keystoreProperties[\"storePassword\"]\n"
            "            }\n"
            "        }\n"
            "    }\n"
        )
        # Flutter's own default line inside buildTypes { release { ... } }.
        default_pattern = r'signingConfig\s+signingConfigs\.debug'
        replacement = (
            "// YASH_STUDY_HUB_RELEASE_SIGNING: stable key once key.properties exists (from CI secrets); debug key otherwise, same as before\n"
            "            signingConfig (rootProject.file(\"key.properties\").exists() ? signingConfigs.release : signingConfigs.debug)"
        )
        buildtypes_fallback = (
            "\n    buildTypes {\n"
            "        release {\n"
            "            // YASH_STUDY_HUB_RELEASE_SIGNING (fallback path - the expected default\n"
            "            // signingConfig line was not found in this file). Verify manually that no\n"
            "            // OTHER buildTypes { release {...} } block appears later in this same file,\n"
            "            // as a later one would silently override this assignment back to debug.\n"
            "            if (rootProject.file(\"key.properties\").exists()) {\n"
            "                signingConfig signingConfigs.release\n"
            "            }\n"
            "        }\n"
            "    }\n"
        )

    # 1) Define signingConfigs.release right after `android {` - no clash,
    #    Flutter's default template never defines a "release" signingConfig.
    new_text, n = re.subn(r"(android\s*\{)", lambda m: m.group(1) + signing_configs_block, text, count=1)
    if not n:
        return "skipped (could not find the android {} block)"
    text = new_text

    # 2) Patch Flutter's own default line IN PLACE (see docstring for why).
    patched_text, n2 = re.subn(default_pattern, replacement, text, count=1)
    if n2:
        with open(gradle, "w", encoding="utf-8") as f:
            f.write(patched_text)
        return "added (patched the existing release signingConfig line in place)"

    # Fallback: template's default line wasn't where expected. Append a new
    # buildTypes block - safe only because step 2 found no existing
    # assignment to conflict with, but flagged for a manual look either way.
    text = text.replace(signing_configs_block, signing_configs_block + buildtypes_fallback, 1)
    with open(gradle, "w", encoding="utf-8") as f:
        f.write(text)
    return "added via FALLBACK (default line not found - please verify, see comment in file)"


def fix_proguard_config(gradle):
    """Step 8 (see module docstring). Flutter's own generated build.gradle(.kts)
    still points buildTypes.release at the old `proguard-android.txt` template.
    Newer R8 (bundled with recent AGP) refuses that file outright because it
    forces `-dontoptimize`, which blocks R8's optimizations - the build fails
    with 'is no longer supported'. Swap it for the optimizing file Google now
    recommends. Safe to run again and again."""
    with open(gradle, encoding="utf-8") as f:
        text = f.read()
    new_text, n = re.subn(
        r'(getDefaultProguardFile\(\s*["\'])proguard-android\.txt(["\'])',
        r"\g<1>proguard-android-optimize.txt\g<2>",
        text,
    )
    if n == 0:
        return "not found (nothing to change)"
    with open(gradle, "w", encoding="utf-8") as f:
        f.write(new_text)
    return "switched to proguard-android-optimize.txt (%d place%s)" % (n, "" if n == 1 else "s")


def bump_compile_sdk(gradle, is_kts):
    """Step 9 (see module docstring). android/app has ITS OWN compileSdk line
    (normally `compileSdk = flutter.compileSdkVersion`), completely separate
    from the legacy-plugin compat shims in patch_legacy_plugin_compat() above
    - that function explicitly leaves this file alone. This is the value AGP
    actually checks a plugin's AAR metadata against, and flutter.compileSdkVersion
    currently resolves lower than several plugins now require (seen: 34, with
    flutter_plugin_android_lifecycle - pulled in by file_picker and others -
    demanding >=36). Hardcode it to COMPAT_SDK so the app module itself compiles
    high enough, regardless of what the bundled Flutter SDK defaults to."""
    with open(gradle, encoding="utf-8") as f:
        text = f.read()
    if is_kts:
        pattern = r"compileSdk(?:Version)?\s*=\s*(?:flutter\.compileSdkVersion|\d+)"
        replacement = "compileSdk = %d" % COMPAT_SDK
    else:
        pattern = r"compileSdk(?:Version)?\s+(?:flutter\.compileSdkVersion|\d+)"
        replacement = "compileSdkVersion %d" % COMPAT_SDK
    new_text, n = re.subn(pattern, replacement, text, count=1)
    if n == 0:
        return "not found (nothing to change)"
    if new_text == text:
        return "already at %d" % COMPAT_SDK
    with open(gradle, "w", encoding="utf-8") as f:
        f.write(new_text)
    return "raised app module compileSdk to %d" % COMPAT_SDK


def bump_kotlin_version(root):
    """Step 7 (see module docstring). Raises the Kotlin Gradle plugin version
    wherever this project's generated files declare one, so it is new enough
    for the Firebase SDK versions in pubspec.yaml. Only ever raises the
    version - if the freshly generated project already ships something equal
    to or newer than KOTLIN_VERSION, this leaves it alone."""
    touched = []

    def raise_only(m):
        current = m.group(1)
        try:
            current_t = tuple(int(p) for p in current.split("."))
            target_t = tuple(int(p) for p in KOTLIN_VERSION.split("."))
        except ValueError:
            return m.group(0)
        if current_t >= target_t:
            return m.group(0)  # already new enough - leave untouched
        whole = m.group(0)
        rel_start = m.start(1) - m.start(0)
        rel_end = m.end(1) - m.start(0)
        return whole[:rel_start] + KOTLIN_VERSION + whole[rel_end:]

    # Modern style (Flutter 3.19+): android/settings.gradle(.kts)
    #   id "org.jetbrains.kotlin.android" version "1.9.10" apply false
    for name in ("settings.gradle", "settings.gradle.kts"):
        path = os.path.join(root, "android", name)
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8") as f:
            text = f.read()
        new_text, n = re.subn(
            r'id\s*\(?\s*["\']org\.jetbrains\.kotlin\.android["\']\s*\)?\s+version\s+["\']([^"\']+)["\']',
            raise_only,
            text,
        )
        if new_text != text:
            with open(path, "w", encoding="utf-8") as f:
                f.write(new_text)
            touched.append(name)
        elif n:
            touched.append(name + " (already >= %s)" % KOTLIN_VERSION)

    # Older style (pre-3.19 templates, kept as a fallback): root
    # android/build.gradle(.kts) with a plain ext.kotlin_version assignment.
    for name in ("build.gradle", "build.gradle.kts"):
        path = os.path.join(root, "android", name)
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8") as f:
            text = f.read()
        if name.endswith(".kts"):
            pattern = r'extra\[\s*["\']kotlin_version["\']\s*\]\s*=\s*["\']([^"\']+)["\']'
        else:
            pattern = r'ext(?:\.kotlin_version|\[\s*["\']kotlin_version["\']\s*\])\s*=\s*["\']([^"\']+)["\']'
        new_text, n = re.subn(pattern, raise_only, text)
        if new_text != text:
            with open(path, "w", encoding="utf-8") as f:
                f.write(new_text)
            touched.append(name)
        elif n:
            touched.append(name + " (already >= %s)" % KOTLIN_VERSION)

    if not touched:
        return "skipped (no Kotlin version declaration found - native default is used as is)"
    return "target %s -> %s" % (KOTLIN_VERSION, " + ".join(touched))



def setup_native_print_channel(android_app):
    """Step 10: Adds lightweight MethodChannels in MainActivity.kt for:
    - com.yashstudyhub.app/print (native WebView Print / Save as PDF)
    - com.yashstudyhub.app/tts (native Android TextToSpeech)
    - com.yashstudyhub.app/mixer (native Android AudioTrack focus sound mixer)
    Zero extra pubspec/Gradle dependencies."""
    kotlin_root = os.path.join(android_app, "src", "main", "kotlin")
    if not os.path.isdir(kotlin_root):
        return "skipped (kotlin source folder not found)"
    target = None
    for dirpath, _, filenames in os.walk(kotlin_root):
        if "MainActivity.kt" in filenames:
            target = os.path.join(dirpath, "MainActivity.kt")
            break
    if target is None:
        return "skipped (MainActivity.kt not found)"
    with open(target, encoding="utf-8") as f:
        old = f.read()
    if "com.yashstudyhub.app/mixer" in old and "com.yashstudyhub.app/tts" in old and "com.yashstudyhub.app/print" in old:
        return "already in place"
    m = re.search(r"^package\s+([\w.]+)", old, re.M)
    pkg_line = "package " + m.group(1) if m else "package com.yashstudyhub.yash_study_hub"
    new_kt = pkg_line + """\n
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Bundle
import android.print.PrintAttributes
import android.print.PrintManager
import android.speech.tts.TextToSpeech
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.Random
import kotlin.math.PI
import kotlin.math.sin

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val PRINT_CHANNEL = "com.yashstudyhub.app/print"
    private val TTS_CHANNEL = "com.yashstudyhub.app/tts"
    private val MIXER_CHANNEL = "com.yashstudyhub.app/mixer"
    private var printWebView: WebView? = null
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false

    @Volatile private var mixerRunning: Boolean = false
    @Volatile private var rainVol: Float = 0.45f
    @Volatile private var brownVol: Float = 0.25f
    @Volatile private var humVol: Float = 0.20f
    private var mixerThread: Thread? = null
    private var audioTrack: AudioTrack? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            ttsReady = true
            tts?.language = Locale("en", "IN")
        }
    }

    private fun startMixer(): Boolean {
        stopMixer()
        return try {
            val sampleRate = 22050
            val minBuf = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val bufBytes = if (minBuf > 0) minBuf * 2 else 4096
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(bufBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()

            audioTrack = track
            mixerRunning = true
            track.play()

            val t = Thread {
                val rng = Random()
                val chunk = ShortArray(1024)
                var brownState = 0.0
                var rainLow = 0.0
                var rainHigh = 0.0
                var phase = 0.0
                val phaseInc = 2.0 * PI * 174.0 / sampleRate
                while (mixerRunning) {
                    val rv = rainVol
                    val bv = brownVol
                    val hv = humVol
                    for (i in chunk.indices) {
                        val w = rng.nextDouble() * 2.0 - 1.0
                        // Soft rain (band-limited noise)
                        rainLow += 0.22 * (w - rainLow)
                        rainHigh += 0.04 * (rainLow - rainHigh)
                        val rainSample = (rainLow - rainHigh) * 0.55 * rv

                        // Deep brown noise (library ambience)
                        brownState = (brownState + 0.02 * w) / 1.02
                        val brownSample = brownState * 1.45 * bv

                        // Calm 174 Hz Lo-Fi sine hum
                        val humSample = sin(phase) * 0.14 * hv
                        phase += phaseInc
                        if (phase > 2.0 * PI) phase -= 2.0 * PI

                        var mix = rainSample + brownSample + humSample
                        if (mix > 0.95) mix = 0.95
                        if (mix < -0.95) mix = -0.95
                        chunk[i] = (mix * 32767.0).toInt().toShort()
                    }
                    try {
                        track.write(chunk, 0, chunk.size)
                    } catch (_: Exception) {
                        break
                    }
                }
            }
            t.isDaemon = true
            mixerThread = t
            t.start()
            true
        } catch (_: Exception) {
            stopMixer()
            false
        }
    }

    private fun stopMixer() {
        mixerRunning = false
        try {
            mixerThread?.interrupt()
        } catch (_: Exception) {}
        mixerThread = null
        try {
            audioTrack?.stop()
        } catch (_: Exception) {}
        try {
            audioTrack?.release()
        } catch (_: Exception) {}
        audioTrack = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRINT_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "printHtml") {
                    val html = call.argument<String>("html") ?: ""
                    val jobName = call.argument<String>("title") ?: call.argument<String>("jobName") ?: "Yash Study Hub"
                    runOnUiThread {
                        val wv = WebView(this)
                        wv.webViewClient = object : WebViewClient() {
                            override fun onPageFinished(view: WebView, url: String) {
                                val pm = getSystemService(Context.PRINT_SERVICE) as PrintManager
                                val adapter = view.createPrintDocumentAdapter(jobName)
                                pm.print(jobName, adapter, PrintAttributes.Builder().build())
                                printWebView = null
                            }
                        }
                        wv.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
                        printWebView = wv
                    }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TTS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val rate = (call.argument<Double>("rate") ?: 0.95).toFloat()
                        if (ttsReady && text.isNotEmpty()) {
                            tts?.setSpeechRate(rate)
                            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "ysh_tts")
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        tts?.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MIXER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        rainVol = (call.argument<Double>("rain") ?: 0.45).toFloat().coerceIn(0f, 1f)
                        brownVol = (call.argument<Double>("brown") ?: 0.25).toFloat().coerceIn(0f, 1f)
                        humVol = (call.argument<Double>("hum") ?: 0.20).toFloat().coerceIn(0f, 1f)
                        result.success(startMixer())
                    }
                    "setVolumes" -> {
                        rainVol = (call.argument<Double>("rain") ?: rainVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        brownVol = (call.argument<Double>("brown") ?: brownVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        humVol = (call.argument<Double>("hum") ?: humVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        result.success(true)
                    }
                    "stop" -> {
                        stopMixer()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        stopMixer()
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
"""
    with open(target, "w", encoding="utf-8") as f:
        f.write(new_kt)
    return "added print + tts + mixer MethodChannels to MainActivity.kt"

def main():
    root = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.getcwd()
    android_app = os.path.join(root, "android", "app")

    # Step 0, see module docstring and patch_legacy_plugin_compat() above.
    legacy_compat_status = patch_legacy_plugin_compat(root)
    kotlin_status = bump_kotlin_version(root)

    gradle = None
    for name in ("build.gradle", "build.gradle.kts"):
        candidate = os.path.join(android_app, name)
        if os.path.isfile(candidate):
            gradle = candidate
            break
    if gradle is None:
        print("ERROR: android/app/build.gradle not found in: " + root)
        print("Run `flutter create --platforms=android .` first, then run this script again.")
        return 1

    is_kts = gradle.endswith(".kts")
    with open(gradle, encoding="utf-8") as f:
        text = f.read()

    # 1) application id ---------------------------------------------------
    text, n_app = re.subn(
        r'applicationId\s*=?\s*["\'][^"\']*["\']',
        'applicationId = "%s"' % APP_ID,
        text,
        count=1,
    )

    # 2) minimum Android version -----------------------------------------
    max_expr = "maxOf(flutter.minSdkVersion, %d)" % MIN_SDK if is_kts else "Math.max(flutter.minSdkVersion, %d)" % MIN_SDK
    text, n_min = re.subn(
        r'(minSdk(?:Version)?\s*=?\s*)flutter\.minSdkVersion',
        lambda m: m.group(1) + max_expr,
        text,
        count=1,
    )
    if n_min == 0:
        # a fixed number such as "minSdkVersion 21"
        def bump(m):
            return m.group(1) + str(max(int(m.group(2)), MIN_SDK))

        text, n_min = re.subn(r'(minSdk(?:Version)?\s*=?\s*)(\d+)', bump, text, count=1)
    already_ok = ("Math.max(flutter.minSdkVersion" in text) or ("maxOf(flutter.minSdkVersion" in text)

    # 2b) compile SDK - some plugins (e.g. file_picker's own dependency
    # flutter_plugin_android_lifecycle) now require compileSdk >= COMPAT_SDK,
    # which can be higher than what Flutter's own flutter.compileSdkVersion
    # currently defaults to. This is the ONLY place that actually controls
    # the app's real compileSdk (unlike patch_legacy_plugin_compat's
    # local.properties/ext values above, which only old plugins read).
    compile_max_expr = (
        "maxOf(flutter.compileSdkVersion, %d)" % COMPAT_SDK
        if is_kts
        else "Math.max(flutter.compileSdkVersion, %d)" % COMPAT_SDK
    )
    text, n_compile = re.subn(
        r'(compileSdk(?:Version)?\s*=?\s*)flutter\.compileSdkVersion',
        lambda m: m.group(1) + compile_max_expr,
        text,
        count=1,
    )
    if n_compile == 0:
        def bump_compile(m):
            return m.group(1) + str(max(int(m.group(2)), COMPAT_SDK))

        text, n_compile = re.subn(r'(compileSdk(?:Version)?\s*=?\s*)(\d+)', bump_compile, text, count=1)
    compile_already_ok = ("Math.max(flutter.compileSdkVersion" in text) or ("maxOf(flutter.compileSdkVersion" in text)

    with open(gradle, "w", encoding="utf-8") as f:
        f.write(text)

    # 3) manifest ------------------------------------------------------------
    manifest_dst = os.path.join(android_app, "src", "main", "AndroidManifest.xml")
    manifest_src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "AndroidManifest.xml")
    manifest_ok = False
    if os.path.isfile(manifest_src):
        os.makedirs(os.path.dirname(manifest_dst), exist_ok=True)
        shutil.copyfile(manifest_src, manifest_dst)
        manifest_ok = True
    elif os.path.isfile(manifest_dst):
        with open(manifest_dst, encoding="utf-8") as f:
            mtext = f.read()
        mtext = re.sub(r'\s+package="[^"]*"', "", mtext, count=1)
        with open(manifest_dst, "w", encoding="utf-8") as f:
            f.write(mtext)

    # 4) launcher icon (the phone's app-drawer icon) ------------------------
    icons_src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
    icons_done = 0
    icons_new_named = 0
    if os.path.isdir(icons_src):
        for density in sorted(os.listdir(icons_src)):
            if not density.startswith("mipmap-"):
                continue
            density_dir = os.path.join(icons_src, density)
            if not os.path.isdir(density_dir):
                continue
            # A newly uploaded file named ic_launcher_<something>.png (for
            # example ic_launcher_hdpi_72px.png) wins over the old
            # ic_launcher.png sitting in the same folder. If there is no such
            # file, the old behaviour is unchanged: ic_launcher.png is used.
            candidates = sorted(
                n for n in os.listdir(density_dir)
                if n.startswith("ic_launcher_") and n.lower().endswith(".png")
                and os.path.isfile(os.path.join(density_dir, n))
            )
            if candidates:
                src_png = os.path.join(density_dir, candidates[-1])
                icons_new_named += 1
            else:
                src_png = os.path.join(density_dir, "ic_launcher.png")
            if os.path.isfile(src_png):
                dst_dir = os.path.join(android_app, "src", "main", "res", density)
                os.makedirs(dst_dir, exist_ok=True)
                shutil.copyfile(src_png, os.path.join(dst_dir, "ic_launcher.png"))
                icons_done += 1

    # 5a) small white status-bar icon for push notifications --------------
    notify_src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "notify_icons")
    notify_done = 0
    if os.path.isdir(notify_src):
        for density in sorted(os.listdir(notify_src)):
            src_png = os.path.join(notify_src, density, "ic_stat_notify.png")
            if density.startswith("drawable-") and os.path.isfile(src_png):
                dst_dir = os.path.join(android_app, "src", "main", "res", density)
                os.makedirs(dst_dir, exist_ok=True)
                shutil.copyfile(src_png, os.path.join(dst_dir, "ic_stat_notify.png"))
                notify_done += 1
    if notify_done and os.path.isfile(manifest_dst):
        with open(manifest_dst, encoding="utf-8") as f:
            mtext = f.read()
        if "default_notification_icon" not in mtext and "</application>" in mtext:
            meta = (
                '        <meta-data\n'
                '            android:name="com.google.firebase.messaging.default_notification_icon"\n'
                '            android:resource="@drawable/ic_stat_notify" />\n'
                '    </application>'
            )
            mtext = mtext.replace("</application>", meta, 1)
            with open(manifest_dst, "w", encoding="utf-8") as f:
                f.write(mtext)

    # 5b) Firebase google-services (push notifications when the app is closed)
    try:
        gms_status = setup_google_services(root, os.path.join(root, "android"), gradle)
    except Exception as exc:  # never break the whole build because of an optional step
        gms_status = "skipped (%s)" % exc

    # 5c) Crashlytics (crash reports) - only on top of a working google-services setup
    try:
        crash_status = setup_crashlytics(os.path.join(root, "android"), gradle)
    except Exception as exc:
        crash_status = "skipped (%s)" % exc

    signing_status = setup_release_signing(gradle, is_kts)
    proguard_status = fix_proguard_config(gradle)
    compile_sdk_status = bump_compile_sdk(gradle, is_kts)
    print_channel_status = setup_native_print_channel(android_app)

    print("Patched: " + gradle)
    print("  old-plugin compileSdk fix -> %s" % legacy_compat_status)
    print("  Kotlin Gradle plugin      -> %s" % kotlin_status)
    print("  stable release signing    -> %s" % signing_status)
    print("  proguard config           -> %s" % proguard_status)
    print("  app module compileSdk     -> %s" % compile_sdk_status)
    print("  native PDF print channel  -> %s" % print_channel_status)
    print("  applicationId  -> %s   [%s]" % (APP_ID, "done" if n_app else "NOT FOUND - set it by hand"))
    print("  minSdk         -> at least %d   [%s]" % (MIN_SDK, "done" if (n_min or already_ok) else "NOT FOUND - set it by hand"))
    print("  compileSdk     -> at least %d   [%s]" % (COMPAT_SDK, "done" if (n_compile or compile_already_ok) else "NOT FOUND - set it by hand"))
    print("  AndroidManifest.xml -> %s" % ("replaced with the correct one" if manifest_ok else "left as it was (tools/AndroidManifest.xml missing)"))
    print("  launcher icon  -> %s" % ("logo set (%d sizes, %d from new ic_launcher_* files)" % (icons_done, icons_new_named) if icons_done else "left as the default Flutter icon (tools/icons missing)"))
    print("  notification icon -> %s" % ("set (%d sizes)" % notify_done if notify_done else "not set (tools/notify_icons missing)"))
    print("  google-services   -> %s" % gms_status)
    print("  crashlytics       -> %s" % crash_status)
    if not n_app or not (n_min or already_ok):
        print("")
        print("MANUAL STEP: open android/app/build.gradle and set:")
        print('    applicationId "%s"   and   minSdkVersion %d' % (APP_ID, MIN_SDK))
    return 0


if __name__ == "__main__":
    sys.exit(main())
