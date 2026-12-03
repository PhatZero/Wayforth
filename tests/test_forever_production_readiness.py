import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class ProductionGateTests(unittest.TestCase):
    def test_owner_exception_is_narrow_and_fail_closed(self):
        source=ROOT/"scripts/check_forever_release_readiness.py"
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            for path in ("scripts","data/forever","clients/forever/manifest","docs/releases"):
                (root/path).mkdir(parents=True)
            for path in ("scripts/check_forever_release_readiness.py","data/forever/profession_coverage.json","data/forever/release_owner_exception.json","clients/forever/manifest/WayForth.toc","docs/releases/forever-1.2.0.md"):
                (root/path).write_bytes((ROOT/path).read_bytes())
            def run():
                return subprocess.run([sys.executable,str(root/"scripts/check_forever_release_readiness.py")],capture_output=True,text=True)
            candidate=run()
            self.assertEqual(candidate.returncode,0,candidate.stderr)
            self.assertIn("NOT an in-game QA certification",candidate.stdout)
            manifest=root/"clients/forever/manifest/WayForth.toc"
            manifest.write_text(manifest.read_text().replace("## Version: 1.2.0","## Version: 1.2.1"))
            self.assertNotEqual(run().returncode,0)
            manifest.write_text(manifest.read_text().replace("## Version: 1.2.1","## Version: 1.2.0"))
            coverage=root/"data/forever/profession_coverage.json"
            data=json.loads(coverage.read_text())
            data["professions"]["engineering"]["missingOrangeOrYellowBands"]=[[52,55]]
            coverage.write_text(json.dumps(data))
            self.assertNotEqual(run().returncode,0)
