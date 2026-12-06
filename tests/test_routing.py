#!/usr/bin/env python3
"""Routing tests: never invoke real uninstallers or change host services."""
import os
import pathlib
import subprocess
import tempfile
import unittest

SOURCE = pathlib.Path(__file__).resolve().parents[1] / "install.sh"

class RoutingTests(unittest.TestCase):
    def run_case(self, *, ali=False, tencent=False, args=(), fail_ali=False, path_only=False):
        source = SOURCE.read_text()
        header = source.split("# Embedded backends", 1)[0]
        header = "\n".join(line for line in header.splitlines()
                           if "ERROR: Linux only." not in line and "ERROR: run as root." not in line)
        tail = source[source.index('echo "Cloud Agent Cleaner v4.0.0'): ]
        with tempfile.TemporaryDirectory() as folder:
            fixture = pathlib.Path(folder) / "agent"
            fixture.mkdir()
            # Override only host inventory and backends; keep real detection/routing.
            mocks = """
ALI_ROOTS=("$TEST_ABSENT"); TENCENT_ROOTS=("$TEST_ABSENT")
ps(){ printf '%s\\n' "$TEST_PROCS"; }
systemctl(){ printf '%s\\n' "$TEST_UNITS"; }
run_alibaba(){ echo MOCK_ALIBABA; return "$TEST_ALI_STATUS"; }
run_tencent(){ echo MOCK_TENCENT; return 0; }
"""
            if path_only:
                mocks += 'TENCENT_ROOTS=("' + str(fixture) + '")\n'
            env = dict(os.environ, TEST_PROCS=("AliYunDun\n" if ali else "") + ("YDService\n" if tencent and not path_only else ""),
                       TEST_UNITS="", TEST_ABSENT=str(pathlib.Path(folder) / "absent"), TEST_ALI_STATUS="1" if fail_ali else "0")
            return subprocess.run(["bash", "-c", header + "\n" + mocks + tail, "cleaner", *args],
                                  env=env, text=True, capture_output=True)

    def test_syntax(self):
        subprocess.run(["bash", "-n", str(SOURCE)], check=True)

    def test_no_agents(self):
        result = self.run_case()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Nothing changed", result.stdout)
        self.assertNotIn("MOCK_", result.stdout)

    def test_alibaba(self):
        result = self.run_case(ali=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("MOCK_ALIBABA", result.stdout)
        self.assertNotIn("MOCK_TENCENT", result.stdout)

    def test_tencent(self):
        result = self.run_case(tencent=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("MOCK_TENCENT", result.stdout)
        self.assertNotIn("MOCK_ALIBABA", result.stdout)

    def test_installed_path(self):
        result = self.run_case(tencent=True, path_only=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("MOCK_TENCENT", result.stdout)

    def test_both(self):
        result = self.run_case(ali=True, tencent=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("MOCK_ALIBABA", result.stdout)
        self.assertIn("MOCK_TENCENT", result.stdout)

    def test_failure_still_runs_other_backend(self):
        result = self.run_case(ali=True, tencent=True, fail_ali=True)
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("MOCK_TENCENT", result.stdout)
        self.assertIn("Unified cleanup: FAILED", result.stdout)

    def test_inspection(self):
        result = self.run_case(ali=True, tencent=True, args=("--inspect",))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Alibaba=1 Tencent=1", result.stdout)
        self.assertNotIn("MOCK_", result.stdout)

    def test_bad_argument(self):
        self.assertEqual(self.run_case(args=("--unknown",)).returncode, 2)
        self.assertEqual(self.run_case(args=("--apply", "--unknown")).returncode, 2)

if __name__ == "__main__":
    unittest.main()
