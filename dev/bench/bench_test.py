import contextlib
import importlib.machinery
import importlib.util
import io
import os
import unittest
from unittest import mock

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bench")
loader = importlib.machinery.SourceFileLoader("bench", path)
bench = importlib.util.module_from_spec(importlib.util.spec_from_loader("bench", loader))
loader.exec_module(bench)
measure = bench.measure

# a machine that slows down halfway through
OLD = [40, 41, 39, 40, 42, 60, 61, 59, 60, 62]


def plus(values, *extra):
    return [value + extra[index % len(extra)] for index, value in enumerate(values)]


class BenchTest(unittest.TestCase):
    def test_the_same(self):
        self.assertEqual(bench.verdict(OLD, OLD, 5), "")

    def test_steady_slowdown_while_the_machine_gets_busy(self):
        self.assertEqual(bench.verdict(plus(OLD, 4, 5, 6), OLD, 5), "SLOWER")

    def test_faster(self):
        self.assertEqual(bench.verdict(plus(OLD, -4, -5, -6), OLD, 5), "faster")

    def test_within_threshold(self):
        self.assertEqual(bench.verdict(plus(OLD, 2), OLD, 5), "")

    def test_within_chance(self):
        self.assertEqual(bench.verdict(plus(OLD, 30, -20, 4), OLD, 5), "")

    def test_one_run_far_out_changes_nothing(self):
        self.assertEqual(bench.verdict([4000] + OLD[1:], OLD, 5), "")

    def test_baseline_is_the_last_other_commit_on_this_machine(self):
        history = [{"commit": commit, "machine": where} for commit, where in (("a", "cpu"), ("b", "cpu"), ("c", "other"), ("d", "cpu"))]
        with mock.patch.object(bench, "machine", return_value="cpu"):
            self.assertEqual(bench.baseline("d", history), "b")
        with mock.patch.object(bench, "machine", return_value="new"):
            self.assertIsNone(bench.baseline("a", history))

    def test_report_names_what_got_slower(self):
        new = {"start": plus(OLD, 20), "load": OLD}
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(bench.report("2.0 b", "1.0 a", new, {"start": OLD, "load": OLD}, 5), ["start"])
            self.assertEqual(bench.report("2.0 b", None, new, None, 5), [])
        self.assertIn("SLOWER", out.getvalue())
        self.assertIn("nothing to compare with yet", out.getvalue())

    def test_summary(self):
        self.assertEqual(bench.summary([1, 2, 6]), {"median": 2, "mean": 3, "stddev": 2.65, "min": 1, "runs": 3})

    def test_runs_take_turns_and_turns_to_go_first(self):
        self.assertEqual(list(measure.in_turn(["a", "b"], 3)), [(0, "a"), (0, "b"), (1, "b"), (1, "a"), (2, "a"), (2, "b")])


if __name__ == "__main__":
    unittest.main()
