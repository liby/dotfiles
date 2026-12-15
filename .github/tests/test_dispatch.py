import sys
import unittest
from pathlib import Path
from threading import Barrier

sys.path.insert(0, str(Path(__file__).parents[2] / "dot_agents/skills/write-skill/scripts"))
from dispatch import dispatch


class DispatchTest(unittest.TestCase):
    def test_resume_checks_dependencies_before_launch(self):
        for passed in (True, False, None):
            with self.subTest(passed=passed):
                results = {"pilot": passed}
                started = []

                def ready(job, grades):
                    return job == "independent" or grades.get("pilot")

                held = dispatch(["pilot", "dependent", "independent"], started.append, ready,
                                results=results, workers=2)
                self.assertCountEqual(started, ["dependent", "independent"] if passed else ["independent"])
                self.assertEqual(held, [] if passed else ["dependent"])

    def test_recheck_blocked_and_pending_work_after_each_grade(self):
        results = {}
        started = []

        def run(job):
            started.append(job)
            return job != "second"

        def ready(job, grades):
            if job == "dependent":
                return grades.get("first")
            return all(grades.values())

        held = dispatch(["dependent", "first", "second", "third"], run, ready, results=results)
        self.assertEqual(started, ["first", "dependent", "second"])
        self.assertEqual(held, ["third"])

    def test_grading_error_drains_inflight_work_without_losing_results(self):
        both_started = Barrier(2, timeout=5)
        results = {}

        def run(job):
            if job == "later":
                self.fail("started without a grade")
            both_started.wait()
            if job == "invalid":
                raise ValueError("invalid record")
            return True

        with self.assertRaisesRegex(ValueError, "invalid record"):
            dispatch(["invalid", "other", "later"], run, lambda job, grades: job != "later" or "invalid" in grades,
                     results=results, workers=2)
        self.assertEqual(results, {"other": True})
