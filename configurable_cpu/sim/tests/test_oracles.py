"""Inject missing, stale and corrupt records into the DV oracles."""

from dataclasses import replace
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "models"))
from apb_checker import Sample, check
from isa_model import CPU
from scoreboard import reconcile


def transfer_sample(index, **overrides):
    values = dict(sample=index, reset_n=1, select=1, enable=int(index != 0),
                  ready=int(index == 2), error=0, write=1, address=0x1000,
                  write_data=0xdeadbeef, read_data=0, strobes=15, protection=0)
    return Sample(**(values | overrides))


class APBOracle(unittest.TestCase):
    def test_backpressure_then_single_completion(self):
        trace = [transfer_sample(0), transfer_sample(1, error=1), transfer_sample(2)]
        r = check(trace)
        self.assertEqual(r["errors"], [])
        self.assertEqual(r["hits"]["A_APB_WAIT"], 1)
        self.assertEqual(r["hits"]["A_APB_COMPLETE"], 1)
        self.assertFalse(r["transfers"][0]["error"])

    def test_rejects_changed_address_data_and_strobes(self):
        for field, bad in (("address", 0x1004), ("write_data", 1), ("strobes", 0)):
            with self.subTest(field=field):
                r = check([transfer_sample(0), transfer_sample(1, **{field: bad})])
                self.assertIn("A_APB_HOLD", [x["check"] for x in r["errors"]])

    def test_reset_cancels_error_response(self):
        r = check([transfer_sample(0), transfer_sample(1, reset_n=0, ready=1, error=1)])
        self.assertEqual(r["errors"], [])
        self.assertEqual(r["hits"]["A_APB_RESET_CANCEL"], 1)
        self.assertEqual(r["transfers"], [])
        self.assertIn("A_APB_COMPLETE", r["unexercised"])

    def test_missing_setup_and_repeat_completion(self):
        trace = [transfer_sample(0), transfer_sample(1), transfer_sample(2), transfer_sample(3, ready=1)]
        r = check(trace)
        self.assertEqual(len(r["transfers"]), 1)
        self.assertEqual(r["errors"], [{"check": "A_APB_SETUP", "sample": 3}])
        self.assertIn("A_APB_SETUP", {x["check"] for x in check([transfer_sample(0, enable=1)])["errors"]})

    def test_empty_or_unfinished_trace(self):
        self.assertTrue(check([])["errors"])
        self.assertTrue(check([transfer_sample(0)])["errors"])


class ScoreboardOracle(unittest.TestCase):
    def test_matching_trace_and_injected_effect_faults(self):
        cpu = CPU()
        want = [(0, 0, cpu.step(0x00100093)), (0, 1, cpu.step(0x00000463))]
        self.assertEqual(reconcile(want, want)["matches"], 2)
        corrupt = replace(want[0][2], register_write=(1, 2))
        mutants = [
            [want[1]],                                   # dropped retirement
            list(reversed(want)),                        # reordered events
            [(1, 0, want[0][2]), want[1]],                # stale epoch
            [(0, 0, corrupt), want[1]],                  # wrong arithmetic
            [*want, (0, 2, want[1][2])],                 # extra retirement
        ]
        for wrong in mutants:
            self.assertTrue(reconcile(want, wrong)["mismatches"])
        self.assertTrue(reconcile([], [])["unexercised"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
