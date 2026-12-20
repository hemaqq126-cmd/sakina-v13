#!/usr/bin/env python3
"""Give the Flutter Android module a real release signing config.

`flutter create` signs release builds with the debug key, and a CI runner makes
a fresh debug key on every run, so every build gets a different signature and
Android refuses to install it over the previous one. This rewrites
android/app/build.gradle.kts so release builds use the keystore described in
android/key.properties instead.

Run it once per checkout, after `flutter create` has produced the module.
It is idempotent and fails loudly if the template does not look as expected.
"""
import sys

IMPORTS = "import java.io.FileInputStream\nimport java.util.Properties\n\n"

LOAD = """val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

"""

SIGNING = """    signingConfigs {
        create("release") {
            storeFile = file(keystoreProperties.getProperty("storeFile"))
            storePassword = keystoreProperties.getProperty("storePassword")
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
        }
    }

"""


def main():
    if len(sys.argv) != 2:
        print("usage: patch_signing.py <android/app/build.gradle.kts>", file=sys.stderr)
        sys.exit(2)
    path = sys.argv[1]
    src = open(path, encoding="utf-8").read()

    if 'signingConfigs.getByName("release")' in src:
        print("patch_signing: already patched")
        return

    if 'signingConfigs.getByName("debug")' not in src:
        print("patch_signing: no debug signing line to replace", file=sys.stderr)
        print(src, file=sys.stderr)
        sys.exit(1)

    if not src.lstrip().startswith("import "):
        src = IMPORTS + src

    marker = "android {"
    i = src.find(marker)
    if i < 0:
        print("patch_signing: no android block", file=sys.stderr)
        sys.exit(1)
    src = src[:i] + LOAD + src[i:]

    j = src.find(marker) + len(marker)
    src = src[:j] + "\n" + SIGNING + src[j:]

    src = src.replace(
        'signingConfigs.getByName("debug")',
        'signingConfigs.getByName("release")',
    )

    for needle in ('create("release")', 'getByName("release")', "keystoreProperties"):
        if needle not in src:
            print("patch_signing: patch did not take: " + needle, file=sys.stderr)
            sys.exit(1)

    open(path, "w", encoding="utf-8").write(src)
    print("patch_signing: release signing config applied")


if __name__ == "__main__":
    main()
