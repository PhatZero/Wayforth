import importlib.util
import os
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("forever_version", ROOT / "scripts/forever_version.py")
version = importlib.util.module_from_spec(spec)
spec.loader.exec_module(version)

class VersionTests(unittest.TestCase):
    def test_stable_tag(self):
        with patch.dict(os.environ, {"GITHUB_REF": "refs/tags/forever-1.2.0"}):
            self.assertEqual(version.select(), "1.2.0")

    def test_beta_tag(self):
        with patch.dict(os.environ, {"GITHUB_REF": "refs/tags/forever-1.2b7"}):
            self.assertEqual(version.select(), "1.2b7")

    def test_stable_manifest(self):
        with TemporaryDirectory() as d:
            toc = Path(d) / "WayForth.toc"
            toc.write_text("## Version: 1.2.0\n")
            with patch.object(version, "TOC", toc), patch.dict(os.environ, {"GITHUB_REF": "refs/heads/main"}):
                self.assertEqual(version.select(), "1.2.0")

    def test_stamp_both(self):
        with TemporaryDirectory() as d:
            toc = Path(d) / "WayForth.toc"
            ns = Path(d) / "Namespace.lua"
            toc.write_text("## Version: 1.2b7\n")
            ns.write_text('ns.version = "1.2b7"\n')
            with patch.object(version, "TOC", toc), patch.object(version, "NAMESPACE", ns):
                for tag in ("1.2.0", "1.2b8"):
                    version.stamp(tag)
                    self.assertIn(tag, toc.read_text())
                    self.assertIn(tag, ns.read_text())
                with self.assertRaises(ValueError):
                    version.stamp("1.2")
