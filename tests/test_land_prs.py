"""Run with: python3 ~/.dotfiles/tests/test_land_prs.py

The end-to-end cases drive the real script against a throwaway bare repo and tests/fake-gh.
"""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.realpath(__file__))
SCRIPT = os.path.join(HERE, "..", "bin", "land-prs")
STACKED_MERGE = "api repos/Org/repo/pulls/1/merge-async"
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("land_prs", SCRIPT)
land_prs = importlib.util.module_from_spec(importlib.util.spec_from_loader("land_prs", loader))
loader.exec_module(land_prs)


def check(name, conclusion="success", status="completed", id=1):
    return {"id": id, "name": name, "status": status, "conclusion": conclusion}


class JudgeChecks(unittest.TestCase):
    def judge(self, *runs, superseded=()):
        return land_prs.judge_checks(["unit", "db"], list(runs), superseded)

    def test_passes_only_when_every_required_check_succeeded(self):
        self.assertEqual(self.judge(check("unit"), check("db")), ("passed", []))

    def test_a_check_that_has_not_appeared_is_pending(self):
        self.assertEqual(self.judge(check("unit")), ("pending", ["db"]))
        self.assertEqual(self.judge(), ("pending", ["unit", "db"]))

    def test_a_running_check_is_pending(self):
        self.assertEqual(self.judge(check("unit"), check("db", None, "in_progress")), ("pending", ["db"]))

    def test_every_conclusion_other_than_success_fails(self):
        for conclusion in ("failure", "cancelled", "timed_out", "skipped", "neutral", "action_required"):
            with self.subTest(conclusion):
                self.assertEqual(self.judge(check("unit"), check("db", conclusion)), ("failed", ["db"]))

    def test_an_optional_check_does_not_count(self):
        self.assertEqual(self.judge(check("unit"), check("db"), check("other", "failure")), ("passed", []))

    def test_the_newest_run_of_a_check_wins_whatever_the_order(self):
        old, new = check("db", "success", id=1), check("db", "failure", id=2)
        self.assertEqual(self.judge(check("unit"), new, old), ("failed", ["db"]))
        self.assertEqual(self.judge(check("unit"), old, new), ("failed", ["db"]))

    def test_a_superseded_failure_is_pending_until_its_rerun_appears(self):
        failed = check("db", "failure", id=5)
        self.assertEqual(self.judge(check("unit"), failed, superseded={5}), ("pending", ["db"]))


def pr(branch, base="main", **changes):
    return {"state": "OPEN", "author": {"login": "me"}, "isCrossRepository": False, "stack": None,
            "headRefName": branch, "baseRefName": base, **changes}


class OrderProblems(unittest.TestCase):
    def problems(self, numbers, prs, others=()):
        listed = [{"number": n, "baseRefName": p["baseRefName"]} for n, p in prs.items()]
        return " | ".join(land_prs.order_problems(numbers, prs, listed + list(others), "me"))

    def test_accepts_a_stack_in_order(self):
        self.assertEqual(self.problems([1, 2], {1: pr("a"), 2: pr("b", "a")}), "")

    def test_refuses_a_child_before_its_parent(self):
        self.assertIn("#2 is based on a", self.problems([2, 1], {1: pr("a"), 2: pr("b", "a")}))

    def test_refuses_a_child_whose_parent_is_missing(self):
        self.assertIn("#2 is based on a", self.problems([2], {2: pr("b", "a")}))

    def test_refuses_to_leave_a_child_behind(self):
        self.assertIn("#9 is based on a", self.problems([1], {1: pr("a")}, [{"number": 9, "baseRefName": "a"}]))

    def test_refuses_each_pr_it_must_not_merge(self):
        for changes, words in (({"state": "MERGED"}, "is merged"), ({"author": {"login": "you"}}, "belongs to you"),
                               ({"isCrossRepository": True}, "from a fork")):
            with self.subTest(words):
                self.assertIn(words, self.problems([1], {1: pr("a", **changes)}))

    def test_refuses_a_repeat(self):
        self.assertIn("listed twice", self.problems([1, 1], {1: pr("a")}))


class SlugOf(unittest.TestCase):
    def test_reads_ssh_https_and_suffixes(self):
        for url in ("git@github.com:Org/repo", "git@github.com:Org/repo.git", "https://github.com/Org/repo.git\n"):
            self.assertEqual(land_prs.slug_of(url), "Org/repo")


class EndToEnd(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="land-prs-test-")
        self.addCleanup(shutil.rmtree, self.root)
        self.bare = f"{self.root}/Org/repo.git"
        self.work, self.home, self.store = (f"{self.root}/{n}" for n in ("work", "home", "store.json"))
        fakes = f"{self.root}/fakes"
        os.makedirs(fakes)
        os.symlink(os.path.join(HERE, "fake-gh"), f"{fakes}/gh")
        for quiet in ("osascript", "caffeinate"):
            os.symlink("/usr/bin/true", f"{fakes}/{quiet}")
        config = f"{self.root}/gitconfig"
        self.env = {**{k: v for k, v in os.environ.items() if k != "CLAUDECODE"},
                    "PATH": f"{fakes}:{os.environ['PATH']}", "LAND_PRS_HOME": self.home, "LAND_PRS_POLL": "0",
                    "FAKE_GH_STORE": self.store, "FAKE_GH_BARE": self.bare, "GIT_CONFIG_GLOBAL": config,
                    "GIT_CONFIG_NOSYSTEM": "1"}
        for key, value in (("user.name", "T"), ("user.email", "t@example.com"), ("init.defaultBranch", "main")):
            subprocess.run(["git", "config", "--file", config, key, value], check=True)
        self.git("init", "-q", "--bare", self.bare, cwd=self.root)
        self.git("init", "-q", self.work, cwd=self.root)
        self.git("remote", "add", "origin", self.bare)
        self.commit("shared", "one\ntwo\nthree\n", "Start")
        self.git("push", "-q", "origin", "main")
        self.data = {"prs": {}, "outcomes": {}, "main_moves": [], "attempt": 1, "calls": []}

    def git(self, *args, cwd=None):
        return subprocess.run(["git", *args], cwd=cwd or self.work, env=self.env, check=True,
                              capture_output=True, text=True).stdout.strip()

    def commit(self, name, text, subject):
        with open(f"{self.work}/{name}", "w") as handle:
            handle.write(text)
        self.git("add", name)
        self.git("commit", "-qm", subject)

    def add_pr(self, number, branch, base, files, draft=False):
        self.git("checkout", "-q", "-b", branch, base)
        for name, text in files:
            self.commit(name, text, f"{branch} writes {name}")
        self.git("push", "-q", "origin", branch)
        self.data["prs"][str(number)] = {"title": branch, "branch": branch, "base": base, "draft": draft,
                                         "state": "OPEN"}

    def stack_of_three(self):
        self.add_pr(1, "a", "main", [("a1", "1"), ("shared", "ONE\ntwo\nthree\n")])
        self.add_pr(2, "b", "a", [("b1", "1"), ("shared", "ONE!\ntwo\nthree\n")], draft=True)
        self.add_pr(3, "c", "b", [("c1", "1")], draft=True)

    def land(self, *args, typed=None):
        if not os.path.exists(self.store):
            self.write_store()
        return subprocess.run([sys.executable, SCRIPT, *args], cwd=self.work, env=self.env, text=True,
                              capture_output=True, timeout=60, input=typed or f"land {len(args)}\n")

    def write_store(self):
        with open(self.store, "w") as handle:
            json.dump(self.data, handle)

    def after(self):
        with open(self.store) as handle:
            return json.load(handle)

    def calls(self, prefix):
        return [c for c in self.after()["calls"] if c.startswith(prefix)]

    def merges(self):
        return self.calls("pr merge") + [c for c in self.calls("api") if "/merge-async -X PUT" in c]

    def main_log(self):
        return self.git("log", "--reverse", "--format=%s", "main", cwd=self.bare).splitlines()

    def on_main(self, name):
        return self.git("show", f"main:{name}", cwd=self.bare)

    def assert_stopped(self, done, words):
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn(words, done.stderr)

    def assert_landed(self, done, numbers):
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        titles = [f"{self.data['prs'][str(n)]['title']} (#{n})" for n in numbers]
        self.assertEqual([s for s in self.main_log() if "(#" in s], titles)

    def test_a_stack_lands_as_one_commit_each(self):
        self.stack_of_three()
        self.assert_landed(self.land("1", "2", "3"), [1, 2, 3])
        self.assertEqual(self.on_main("shared"), "ONE!\ntwo\nthree")
        self.assertEqual(self.git("diff", "--name-only", "main~1", "main", cwd=self.bare), "c1")
        self.assertEqual(self.calls("pr ready"), ["pr ready 2 -R Org/repo", "pr ready 3 -R Org/repo"])

    def github_stack_of_three(self):
        self.stack_of_three()
        for entry in self.data["prs"].values():
            entry["stack"] = 77

    def test_a_github_stack_lands_on_the_rebases_github_makes(self):
        self.github_stack_of_three()
        done = self.land("1", "2", "3")
        self.assert_landed(done, [1, 2, 3])
        self.assertEqual(self.on_main("shared"), "ONE!\ntwo\nthree")
        self.assertEqual(done.stdout.count("rebased by GitHub"), 3)
        self.assertNotIn("pushing", done.stdout)
        self.assertEqual(self.calls("pr edit"), [])
        self.assertEqual(self.calls("pr merge"), [])

    def test_a_stacked_merge_that_github_fails_stops_with_its_reason(self):
        self.github_stack_of_three()
        self.data["merge_fails"] = "Head branch was modified"
        self.assert_stopped(self.land("1", "2", "3"), "#1: GitHub did not merge it (failed): Head branch was modified")
        self.assertEqual(self.main_log(), ["Start"])

    def test_a_stacked_pr_that_stops_targeting_main_is_not_merged(self):
        self.add_pr(1, "a", "main", [("a1", "1")], draft=True)
        self.data["prs"]["1"].update(stack=77, base_once_ready="lower")
        self.assert_stopped(self.land("1"), "would merge the PRs below it too")
        self.assertEqual(self.merges(), [])

    def test_a_stacked_merge_already_under_way_is_not_requested_again(self):
        self.github_stack_of_three()
        self.data.update(die_after=STACKED_MERGE, merge_hangs=True)
        self.land("1", "2", "3")
        self.assert_stopped(self.land("--resume"), "#1: GitHub is already merging it")
        self.data = self.after()
        self.data.pop("merge_hangs")
        self.write_store()
        self.assert_landed(self.land("--resume"), [1, 2, 3])

    def test_a_github_stack_that_github_does_not_rebase_is_rebased_here(self):
        self.github_stack_of_three()
        self.data["github_rebases"] = False
        self.env["LAND_PRS_STACK_TIMEOUT"] = "0"
        done = self.land("1", "2", "3")
        self.assert_landed(done, [1, 2, 3])
        self.assertEqual(done.stdout.count("pushing"), 2)

    def test_main_moving_under_a_github_stack_still_lands_it(self):
        self.github_stack_of_three()
        self.data["main_moves"] = ["x", "y", "z"]
        self.assert_landed(self.land("1", "2", "3"), [1, 2, 3])

    def test_extra_work_on_a_stacked_branch_is_not_taken_for_githubs_rebase(self):
        for text in ("theirs", None):
            with self.subTest(text):
                self.doCleanups()
                self.setUp()
                self.github_stack_of_three()
                self.data["github_rebases"] = False
                self.data["die_after"] = STACKED_MERGE
                self.env["LAND_PRS_STACK_TIMEOUT"] = "0"
                self.land("1", "2", "3")
                subprocess.run(["gh", "pr", "view", "1"], env=self.env, check=True, capture_output=True)
                self.git("fetch", "-q", "origin")
                self.git("checkout", "-q", "b")
                self.git("rebase", "-q", "--onto", "origin/main", "a", "b")
                if text:
                    self.commit("extra", text, "Extra")
                else:
                    with open(f"{self.work}/shared", "w") as handle:
                        handle.write("sneaked in\n")
                    self.git("add", "shared")
                    self.git("commit", "-q", "--amend", "--no-edit")
                self.git("push", "-q", "--force", "origin", "b")
                self.assert_stopped(self.land("--resume"), "which is not a rebase of")
                self.assertEqual(len(self.merges()), 1)

    def test_a_dry_run_changes_nothing(self):
        self.stack_of_three()
        before = self.git("show-ref", cwd=self.bare)
        self.assertEqual(self.land("--dry-run", "1", "2", "3").returncode, 0)
        self.assertEqual(self.git("show-ref", cwd=self.bare), before)
        for write in ("pr edit", "pr ready", "pr merge", "run rerun"):
            self.assertEqual(self.calls(write), [])

    def test_nothing_happens_without_the_typed_confirmation(self):
        self.stack_of_three()
        self.assert_stopped(self.land("1", "2", "3", typed="yes\n"), "not started")
        self.assertEqual(self.main_log(), ["Start"])

    def test_claude_cannot_start_it(self):
        self.stack_of_three()
        self.env["CLAUDECODE"] = "1"
        self.assert_stopped(self.land("1", "2", "3"), "run it from your own terminal")
        self.assertEqual(self.main_log(), ["Start"])

    def test_a_check_that_fails_once_is_rerun(self):
        self.add_pr(1, "a", "main", [("a1", "1")])
        self.data["outcomes"] = {"a": ["failure"]}
        self.assert_landed(self.land("1"), [1])
        self.assertEqual(len(self.calls("run rerun")), 1)

    def test_a_check_that_fails_twice_stops_before_the_merge(self):
        self.stack_of_three()
        self.data["outcomes"] = {"b": ["failure", "failure"]}
        self.assert_stopped(self.land("1", "2", "3"), "#2: failed twice")
        self.assertEqual(self.main_log(), ["Start", "a (#1)"])
        self.assertEqual(self.calls("pr ready"), [])

    def test_main_moving_during_the_checks_causes_another_rebase_and_check(self):
        self.add_pr(1, "a", "main", [("a1", "1")])
        self.data["main_moves"] = ["x", "y"]
        done = self.land("1")
        self.assert_landed(done, [1])
        self.assertEqual(done.stdout.count("all 2 required checks passed"), 3)
        self.assertEqual(self.main_log(), ["Start", "x", "y", "a (#1)"])

    def test_it_gives_up_when_main_never_stays_still(self):
        self.add_pr(1, "a", "main", [("a1", "1")])
        self.data["main_moves"] = list("uvwxyz")
        self.assert_stopped(self.land("1"), "moved 4 times")
        self.assertEqual(self.calls("pr merge"), [])

    def test_something_landing_at_the_moment_of_the_merge_stops_the_rest(self):
        self.stack_of_three()
        self.data["race"] = "surprise"
        self.assert_stopped(self.land("1", "2", "3"), "is not what the checks ran on")
        self.assertEqual(len(self.calls("pr merge")), 1)
        self.assert_landed(self.land("--resume"), [1, 2, 3])

    def test_a_conflict_waits_for_you_then_resumes_with_your_result(self):
        self.add_pr(1, "a", "main", [("shared", "ONE\ntwo\nthree\n")])
        self.add_pr(2, "b", "main", [("shared", "uno\ntwo\nthree\n"), ("b1", "1")])
        self.add_pr(3, "c", "b", [("c1", "1")])
        self.assert_stopped(self.land("1", "2", "3"), "#2: the rebase stopped on a conflict")
        self.assert_stopped(self.land("--resume"), "is not finished")
        clone = f"{self.home}/Org-repo/clone"
        with open(f"{clone}/shared", "w") as handle:
            handle.write("ONE uno\ntwo\nthree\n")
        self.git("add", "shared", cwd=clone)
        self.git("-c", "core.editor=true", "rebase", "--continue", cwd=clone)
        self.assert_landed(self.land("--resume"), [1, 2, 3])
        self.assertEqual(self.on_main("shared"), "ONE uno\ntwo\nthree")

    def test_an_aborted_conflict_stops_again_and_is_not_taken_as_a_result(self):
        self.add_pr(1, "a", "main", [("shared", "ONE\ntwo\nthree\n")])
        self.add_pr(2, "b", "main", [("shared", "uno\ntwo\nthree\n")])
        self.land("1", "2")
        self.git("rebase", "--abort", cwd=f"{self.home}/Org-repo/clone")
        self.assert_stopped(self.land("--resume"), "#2: the rebase stopped on a conflict")
        self.assertEqual(self.main_log(), ["Start", "a (#1)"])

    def test_a_commit_that_the_rebase_drops_stops_it(self):
        self.add_pr(1, "a", "main", [("same", "1")])
        self.add_pr(2, "b", "main", [("same", "1"), ("b1", "1")])
        self.assert_stopped(self.land("1", "2"), "dropped or changed commits")
        self.assertEqual(self.main_log(), ["Start", "a (#1)"])

    def test_a_migration_out_of_order_stops_before_the_push(self):
        self.git("checkout", "-q", "main")
        os.makedirs(f"{self.work}/tools")
        self.commit("tools/check_migration_order.sh", "echo out of order; exit 1\n", "Check")
        self.git("push", "-q", "origin", "main")
        self.add_pr(1, "a", "main", [("a1", "1")])
        self.assert_stopped(self.land("1"), "out of order")
        self.assertEqual(self.calls("pr merge"), [])

    def test_a_branch_somebody_else_pushed_to_is_left_alone(self):
        self.stack_of_three()
        self.data["die_after"] = "pr merge"
        self.land("1", "2", "3")
        self.git("checkout", "-q", "b")
        self.commit("theirs", "1", "Theirs")
        self.git("push", "-q", "origin", "b")
        theirs = self.git("rev-parse", "b")
        self.assert_stopped(self.land("--resume"), "Somebody pushed to it")
        self.assertEqual(self.git("rev-parse", "b", cwd=self.bare), theirs)

    def test_local_commits_that_are_not_pushed_stop_it_starting(self):
        self.add_pr(1, "a", "main", [("a1", "1")])
        self.commit("later", "1", "Not pushed")
        self.assert_stopped(self.land("1"), "a has 1 local commits")

    def test_a_child_that_is_behind_its_parent_stops_it_starting(self):
        self.stack_of_three()
        self.git("checkout", "-q", "a")
        self.commit("a2", "1", "Later")
        self.git("push", "-q", "origin", "a")
        self.assert_stopped(self.land("1", "2", "3"), "#2 does not contain the latest a")

    def test_being_killed_at_any_step_still_lands_everything_once(self):
        stacks = {"api repos/Org/repo/commits": self.github_stack_of_three, "pr edit": self.stack_of_three,
                  "pr ready": self.github_stack_of_three, "pr merge": self.stack_of_three,
                  STACKED_MERGE: self.github_stack_of_three, f"{STACKED_MERGE}/": self.github_stack_of_three}
        for step, make_stack in stacks.items():
            with self.subTest(step):
                self.doCleanups()
                self.setUp()
                make_stack()
                self.data["die_after"] = step
                self.assertEqual(self.land("1", "2", "3").returncode, -9)
                self.assert_landed(self.land("--resume"), [1, 2, 3])
                self.assertEqual(len(self.merges()), 3)


if __name__ == "__main__":
    unittest.main()
