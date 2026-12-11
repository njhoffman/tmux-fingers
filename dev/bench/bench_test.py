import contextlib
import importlib.machinery
import importlib.util
import io
import os
import unittest

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bench")
loader = importlib.machinery.SourceFileLoader("bench", path)
bench = importlib.util.module_from_spec(importlib.util.spec_from_loader("bench", loader))
loader.exec_module(bench)


def case(median, stddev=1.0):
    return {"median": median, "mean": median, "stddev": stddev, "min": median, "runs": 60}


def record(commit, cases, machine="cpu"):
    return {"commit": commit, "machine": machine, "version": "1.0.0", "date": "2026-12-11T00:00:00", "cases": cases}


class BenchTest(unittest.TestCase):
    def test_slower_beyond_threshold_and_noise(self):
        self.assertTrue(bench.is_regression(case(120), case(100), 10))

    def test_within_threshold(self):
        self.assertFalse(bench.is_regression(case(109), case(100), 10))

    def test_within_noise(self):
        self.assertFalse(bench.is_regression(case(120, stddev=60), case(100), 10))

    def test_steady_slowdown_within_the_spread_of_single_runs(self):
        self.assertTrue(bench.is_regression(case(72.83, 12.83), case(55.98, 7.62), 10))

    def test_faster(self):
        self.assertFalse(bench.is_regression(case(50), case(100), 10))

    def test_baseline_is_the_last_other_commit_on_this_machine(self):
        history = [record("a", {}), record("b", {}), record("c", {}, machine="other"), record("d", {})]
        self.assertEqual(bench.baseline(record("d", {}), history)["commit"], "b")
        self.assertIsNone(bench.baseline(record("a", {}, machine="new"), history))

    def test_report_names_what_got_slower(self):
        old = record("a", {"start": case(100), "load": case(100)})
        new = record("b", {"start": case(150), "load": case(100), "extra": case(1)})
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(bench.report(new, old, 10), ["start"])
            self.assertEqual(bench.report(new, None, 10), [])
        self.assertIn("+50.0%  SLOWER", out.getvalue())


if __name__ == "__main__":
    unittest.main()
