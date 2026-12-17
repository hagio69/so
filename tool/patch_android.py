"""flutter create 로 생성된 android/app/build.gradle(.kts)에 필요한 설정을 추가한다.

- core library desugaring (flutter_local_notifications 필수)
- release: R8 축소 + proguard-rules.pro 적용
- android/key.properties 가 있으면 고정 키로 서명 (없으면 debug 키)

GitHub Actions에서 `flutter create` 직후 실행된다. 여러 번 실행해도 안전하다.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KTS = ROOT / "android" / "app" / "build.gradle.kts"
MARK = "// [schedule_so patched]"


def fail(msg):
    print(f"[patch_android] 실패: {msg}")
    sys.exit(1)


def patch_kts(src: str) -> str:
    if MARK in src:
        print("[patch_android] 이미 적용됨")
        return src

    # 1) import (파일 맨 위)
    src = "import java.util.Properties\nimport java.io.FileInputStream\n\n" + src

    # 2) key.properties 로드 (plugins 블록 뒤)
    m = re.search(r"plugins\s*\{[^}]*\}\s*\n", src)
    if not m:
        fail("plugins 블록을 찾지 못함")
    keyload = (
        f"\n{MARK}\n"
        "val keystorePropertiesFile = rootProject.file(\"key.properties\")\n"
        "val keystoreProperties = Properties()\n"
        "if (keystorePropertiesFile.exists()) {\n"
        "    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n"
        "}\n"
    )
    src = src[: m.end()] + keyload + src[m.end():]

    # 3) desugaring
    m = re.search(r"compileOptions\s*\{", src)
    if not m:
        fail("compileOptions 블록을 찾지 못함")
    src = src[: m.end()] + "\n        isCoreLibraryDesugaringEnabled = true" + src[m.end():]

    # 4) signingConfigs (buildTypes 앞)
    m = re.search(r"\n([ \t]*)buildTypes\s*\{", src)
    if not m:
        fail("buildTypes 블록을 찾지 못함")
    ind = m.group(1)
    signing = (
        f"\n{ind}signingConfigs {{\n"
        f"{ind}    create(\"release\") {{\n"
        f"{ind}        if (keystorePropertiesFile.exists()) {{\n"
        f"{ind}            keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
        f"{ind}            keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
        f"{ind}            storeFile = file(keystoreProperties[\"storeFile\"] as String)\n"
        f"{ind}            storePassword = keystoreProperties[\"storePassword\"] as String\n"
        f"{ind}        }}\n"
        f"{ind}    }}\n"
        f"{ind}}}\n"
    )
    src = src[: m.start()] + signing + src[m.start():]

    # 5) release 서명 + 축소
    pat = re.compile(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)')
    if not pat.search(src):
        fail('release 의 signingConfig = signingConfigs.getByName("debug") 를 찾지 못함')
    release_block = (
        'signingConfig = if (keystorePropertiesFile.exists()) '
        'signingConfigs.getByName("release") else signingConfigs.getByName("debug")\n'
        '            isMinifyEnabled = true\n'
        '            isShrinkResources = true\n'
        '            proguardFiles(\n'
        '                getDefaultProguardFile("proguard-android-optimize.txt"),\n'
        '                "proguard-rules.pro"\n'
        '            )'
    )
    src = pat.sub(release_block, src, count=1)

    # 6) desugar 라이브러리
    src = src.rstrip() + (
        "\n\ndependencies {\n"
        "    coreLibraryDesugaring(\"com.android.tools:desugar_jdk_libs:2.1.4\")\n"
        "}\n"
    )
    return src


def main():
    if not KTS.exists():
        fail(f"{KTS} 가 없음 (flutter create 를 먼저 실행하세요)")
    src = KTS.read_text(encoding="utf-8")
    out = patch_kts(src)
    KTS.write_text(out, encoding="utf-8")
    print("[patch_android] build.gradle.kts 패치 완료")
    print(out)


if __name__ == "__main__":
    main()
