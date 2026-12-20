"""Clean local Xcode build outputs and verified release staging copies."""
import argparse
import hashlib
from pathlib import Path
import plistlib
import re
import shutil
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
COPIES = ("package/stage", "inspection", "download-inspection", "inspected-download",
          "privacy-local", "privacy-downloaded")


def verified_builds(version):
    updates = version / "package/updates"
    sums = updates / "SHA256SUMS"
    if sums.resolve() != sums or not sums.is_file():
        return set()
    builds = set()
    for line in sums.read_text().splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  Memozia-v" + re.escape(version.name)
                             + r"-(\d+)-arm64\.zip", line)
        if not match:
            continue
        path = updates / line.split()[1]
        if path.is_symlink() or not path.is_file():
            continue
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(block)
        if digest.hexdigest() == match[1]:
            builds.add(match[2])
        else:
            print(f"warning: checksum mismatch for {path.name}", file=sys.stderr)
    return builds


DERIVED = ROOT / "build/BuiltInQwenDerivedData"
OUTPUTS = ("Build", "CompilationCache.noindex", "Index.noindex", "ModuleCache.noindex",
           "SDKExplicitPrecompiledModules", "SDKStatCaches.noindex")


def build_outputs():
    for name in OUTPUTS:
        path = DERIVED / name
        if path.is_dir() and path.resolve() == path:
            # Also protect earlier custom archives embedded in a build directory.
            if any(path.rglob("*.xcarchive")):
                print(f"warning: keeping {name} containing an archive", file=sys.stderr)
                continue
            yield path


def candidates(root):
    releases = root / ".build/releases"
    if not releases.is_dir() or releases.resolve() != releases:
        return
    cutoff = time.time() - 86400
    for version in releases.iterdir():
        if not re.fullmatch(r"\d+\.\d+\.\d+", version.name) or version.is_symlink() or not version.is_dir():
            continue
        if version.stat().st_mtime > cutoff:
            continue
        builds = verified_builds(version)
        for folder in COPIES:
            app = version / folder / "Memozia.app"
            info = app / "Contents/Info.plist"
            if not builds or info.resolve() != info or not info.is_file():
                continue
            if max(app.parent.stat().st_mtime, app.stat().st_mtime, info.stat().st_mtime) > cutoff:
                continue
            metadata = plistlib.loads(info.read_bytes())
            if (metadata.get("CFBundleIdentifier") == "app.memozia"
                    and metadata.get("CFBundleShortVersionString") == version.name
                    and metadata.get("CFBundleVersion") in builds):
                yield app


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--dry-run", action="store_true")
    mode.add_argument("--after-archive", type=Path)
    args = parser.parse_args()
    if args.after_archive:
        archive = args.after_archive.resolve()
        if (ROOT / ".build" in archive.parents or DERIVED in archive.parents or
                not (archive / "Products/Applications/Memozia.app/Contents/MacOS/Memozia").is_file()):
            parser.error("missing Memozia archive or archive inside a cleanup directory")
    for path in [*build_outputs(), *candidates(ROOT)]:
        print("Would remove" if args.dry_run else "Removing", path.relative_to(ROOT))
        if not args.dry_run:
            shutil.rmtree(path)


if __name__ == "__main__":
    main()
