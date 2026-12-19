"""Run the pure-Lua MRP soldier checks (tools/milrp/test_soldier.lua) when a Lua interpreter is available."""

import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LUA = next((shutil.which(n) for n in ("lua", "lua5.4", "lua5.3", "lua5.1") if shutil.which(n)), None)


class MilrpSoldierTests(unittest.TestCase):
    @unittest.skipUnless(LUA, "no Lua interpreter on PATH")
    def test_soldier(self):
        result = subprocess.run([LUA, "tools/milrp/test_soldier.lua"], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
