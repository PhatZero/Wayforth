import subprocess
import sys
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class ProductionGateTests(unittest.TestCase):
    def test_existing_blockers_are_reported_without_bypass(self):
        result=subprocess.run([sys.executable,str(ROOT/"scripts/check_forever_release_readiness.py")],capture_output=True,text=True)
        self.assertNotEqual(result.returncode,0)
        self.assertIn("engineering",result.stderr)
        self.assertIn("first-aid",result.stderr)
        self.assertIn("in-game QA approval is absent",result.stderr)
