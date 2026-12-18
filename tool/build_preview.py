"""Build a separate Android preview without modifying the source or release signing."""

import argparse
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
PREVIEW_ID = "com.example.word_notes.preview"


def replace_once(path, before, after):
    text = path.read_text(encoding="utf-8")
    if text.count(before) != 1:
        raise SystemExit(f"Unexpected Flutter Android template in {path.name}")
    path.write_text(text.replace(before, after), encoding="utf-8")


def build(work, flutter, version, number):
    def run(*args):
        subprocess.run([flutter, *args], cwd=work, check=True)

    # Only the Flutter sources and dependency metadata belong in the new project.
    shutil.copytree(ROOT / "lib", work / "lib")
    shutil.copy2(ROOT / "pubspec.yaml", work)
    lock = ROOT / "pubspec.lock"
    if lock.is_file():
        shutil.copy2(lock, work)
    run("create", "--no-pub", "--platforms=android", "--project-name", "word_notes", ".")
    run("pub", "get", *(["--offline", "--enforce-lockfile"] if lock.is_file() else []))
    app = work / "android" / "app"
    replace_once(
        app / "build.gradle",
        'applicationId = "com.example.word_notes"',
        f'applicationId = "{PREVIEW_ID}"',
    )
    manifest = app / "src" / "main" / "AndroidManifest.xml"
    replace_once(manifest, 'android:label="word_notes"', 'android:label="我的词本 · 预览"')
    replace_once(
        manifest,
        "    <application",
        '    <uses-permission android:name="android.permission.INTERNET"/>\n    <application',
    )
    run(
        "build",
        "apk",
        "--no-pub",
        "--release",
        "--dart-define=WORD_NOTES_PREVIEW=true",
        f"--build-name={version}",
        f"--build-number={number}",
    )
    target = ROOT / "build" / "preview" / "word-notes-preview.apk"
    target.parent.mkdir(parents=True, exist_ok=True)
    apk = work / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
    shutil.copyfile(apk, target)
    print(f"{PREVIEW_ID} {version}+{number}\n{target}")
    print("SHA-256", hashlib.sha256(target.read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="Preview version, e.g. 1.1.1-preview+6")
    args = parser.parse_args()
    match = re.fullmatch(r"(\d+\.\d+\.\d+-preview)\+([1-9]\d*)", args.version)
    if not match:
        parser.error("Use a preview version in the form 1.1.1-preview+6")
    flutter = shutil.which("flutter")
    if not flutter:
        parser.error("Flutter must be on PATH")
    with tempfile.TemporaryDirectory(prefix="word_notes_preview_") as directory:
        build(Path(directory), flutter, *match.groups())


if __name__ == "__main__":
    main()
