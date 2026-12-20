import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET


class ArchiveCleanupTests(unittest.TestCase):
    def test_generated_post_action(self):
        source = Path(__file__).resolve().parents[2]
        scheme = source / "Memozia.xcodeproj/xcshareddata/xcschemes/Memozia.xcscheme"
        action = ET.parse(scheme).find("./ArchiveAction/PostActions/ExecutionAction/ActionContent")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            (root / "Scripts").mkdir()
            shutil.copy(source / "Scripts/clean_build.py", root / "Scripts")
            version = root / ".build/releases/1.0.0"
            app = version / "inspection/Memozia.app"
            info = app / "Contents/Info.plist"
            info.parent.mkdir(parents=True)
            info.write_bytes(plistlib.dumps(dict(CFBundleIdentifier="app.memozia",
                                                 CFBundleShortVersionString="1.0.0", CFBundleVersion="7")))
            updates = version / "package/updates"
            updates.mkdir(parents=True)
            package = updates / "Memozia-v1.0.0-7-arm64.zip"
            package.write_bytes(b"fixture")
            sums = updates / "SHA256SUMS"
            sums.write_text(f"{hashlib.sha256(b'fixture').hexdigest()}  {package.name}\n")
            outside = root / "outside"
            shutil.copytree(app, outside / "Memozia.app")
            (version / "privacy-local").symlink_to(outside)
            archive = root / "Test Archive.xcarchive"
            binary = archive / "Products/Applications/Memozia.app/Contents/MacOS/Memozia"

            def run(keep="0"):
                env = dict(os.environ, SRCROOT=str(root), ARCHIVE_PATH=str(archive), MEMOZIA_KEEP_BUILD=keep)
                return subprocess.run(["/bin/sh", "-c", action.attrib["scriptText"]], env=env,
                                      capture_output=True, check=True, text=True)

            derived = root / "build/BuiltInQwenDerivedData"
            outputs = ("Build", "CompilationCache.noindex", "Index.noindex", "ModuleCache.noindex",
                       "SDKExplicitPrecompiledModules", "SDKStatCaches.noindex")
            kept = ("SourcePackages", "Logs", "TestResults", "unknown")
            for name in outputs + kept:
                (derived / name).mkdir(parents=True)
            (root / "build/releases").mkdir()
            self.assertIn("missing Memozia archive", run().stderr)
            self.assertTrue((derived / "Build").exists())
            binary.parent.mkdir(parents=True)
            binary.touch()
            run("1")
            self.assertTrue((derived / "Build").exists())
            original = archive
            archive = derived / "Build/Custom.xcarchive"
            shutil.copytree(original, archive)
            self.assertIn("archive inside", run().stderr)
            self.assertTrue((derived / "Index.noindex").exists())
            archive = original
            (derived / "Index.noindex").rmdir()
            (derived / "Index.noindex").symlink_to(outside)
            self.assertIn("containing an archive", run().stderr)
            self.assertTrue((derived / "Build/Custom.xcarchive").exists())
            self.assertTrue((derived / "Index.noindex").is_symlink())
            (derived / "Index.noindex").unlink()
            (derived / "Index.noindex").mkdir()
            (derived / "Build/Custom.xcarchive").rename(root / "Saved.xcarchive")
            run()
            self.assertTrue(app.exists())
            for name in outputs:
                self.assertFalse((derived / name).exists())
            for name in kept:
                self.assertTrue((derived / name).exists())
            self.assertTrue((root / "build/releases").exists())
            for path in (version, app.parent, app, info, outside, outside / "Memozia.app"):
                os.utime(path, (1, 1))
            run("1")
            self.assertTrue(app.exists())
            package.write_bytes(b"damaged")
            self.assertIn("checksum mismatch", run().stderr)
            self.assertTrue(app.exists())
            package.write_bytes(b"fixture")
            self.assertEqual(run().stderr, "")
            self.assertFalse(app.exists())
            for path in (binary, package, sums, outside / "Memozia.app"):
                self.assertTrue(path.exists())
