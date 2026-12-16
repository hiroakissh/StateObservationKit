#!/usr/bin/env python3
"""Check the Alpha package graph and known Swift safety escape hatches."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
CORE = "StateObservationKit"
TESTING = "StateObservationKitTesting"
ESCAPE = re.compile(
    r"@unchecked\s+Sendable|@preconcurrency\s+import|\bnonisolated\s*\(\s*unsafe\s*\)"
    r"|\b(?:unsafeBitCast|assumeIsolated)\s*[({]"
)
TEST_IMPORT = re.compile(r"\bimport\s+(?:\w+\s+)?(?:StateObservationKitTesting|XCTest|Testing)\b")
LEGACY = {
    "Sources/StateObservationKit/ObservationTrace.swift":
        "public final class ObservationTraceRecorder<State: Sendable, Action: Sendable>: @unchecked Sendable {",
    "Sources/StateObservationKit/Core/TransitionRecorder.swift":
        "public final class TransitionRecorder<T: TransitionType>: @unchecked Sendable {",
    "Sources/StateObservationKitTesting/StateSequenceRecorder.swift":
        "public final class StateSequenceRecorder<State: Sendable>: @unchecked Sendable {",
}


def graph_errors(manifest):
    errors = []
    targets = {target["name"]: target for target in manifest["targets"]}
    if CORE not in targets or TESTING not in targets:
        return ["Missing production or testing target"]
    if manifest["dependencies"]:
        errors.append("External package dependencies require an approved change to the contract")
    if targets[CORE]["dependencies"]:
        errors.append("The production target must not depend on another target")
    testing_dependencies = targets[TESTING]["dependencies"]
    if testing_dependencies != [{"byName": [CORE, None]}] and testing_dependencies != [{"target": [CORE, None]}]:
        errors.append("The testing target must depend only on the production target")
    for target in manifest["targets"]:
        if target["name"] not in {CORE, TESTING} and target.get("type") != "test":
            for dependency in target["dependencies"]:
                if any(TESTING in selection for selection in dependency.values()):
                    errors.append(f"{target['name']}: testing dependency in a production example")
        for setting in target.get("settings", []):
            if "unsafeFlags" in setting.get("kind", {}):
                errors.append(f"{target['name']}: unsafe compiler flags")
    return errors


def source_errors(path, source):
    errors = []
    lines = source.splitlines()
    checked = "\n".join("" if line.lstrip().startswith("//") else line for line in lines)
    for index, line in enumerate(lines, 1):
        if line.lstrip().startswith("//"):
            continue
        if (path.startswith(f"Sources/{CORE}/") or path.startswith("Examples/")) and TEST_IMPORT.search(line):
            errors.append(f"{path}:{index}: test-only import in production or sample")
    for match in ESCAPE.finditer(checked):
        index = checked.count("\n", 0, match.start())
        if LEGACY.get(path) != lines[index].strip():
            errors.append(f"{path}:{index + 1}: unapproved Swift safety escape hatch")
    return errors


class BoundaryFixtures(unittest.TestCase):
    def test_valid_graph_and_source(self):
        graph = {"dependencies": [], "targets": [
            {"name": CORE, "dependencies": []},
            {"name": TESTING, "dependencies": [{"byName": [CORE, None]}]},
        ]}
        self.assertEqual(graph_errors(graph), [])
        self.assertEqual(source_errors(f"Sources/{CORE}/Machine.swift", "import Observation"), [])

    def test_forbidden_graph_and_source(self):
        graph = {"dependencies": [], "targets": [
            {"name": CORE, "dependencies": [{"byName": [TESTING, None]}]},
            {"name": TESTING, "dependencies": [{"byName": [CORE, None]}]},
        ]}
        self.assertTrue(graph_errors(graph))
        self.assertTrue(source_errors(f"Sources/{CORE}/Machine.swift", "import StateObservationKitTesting"))
        self.assertTrue(source_errors(f"Sources/{CORE}/Machine.swift", "struct S: @unchecked Sendable {}"))
        self.assertTrue(source_errors(f"Sources/{CORE}/Machine.swift", "struct S: @unchecked\n Sendable {}"))
        self.assertTrue(source_errors(f"Sources/{CORE}/Machine.swift", "MainActor.assumeIsolated\n { }"))
        self.assertTrue(source_errors("Examples/TimerApp/Case.swift", "import StateObservationKitTesting"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-test", action="store_true")
    if parser.parse_args().self_test:
        result = unittest.TextTestRunner().run(unittest.defaultTestLoader.loadTestsFromTestCase(BoundaryFixtures))
        return 0 if result.wasSuccessful() else 1

    scratch = ROOT / ".build" / "quality"
    scratch.mkdir(parents=True, exist_ok=True)
    manifest = json.loads(subprocess.check_output(
        ["swift", "package", "--disable-sandbox", "--cache-path", str(scratch), "dump-package"],
        cwd=ROOT, env={**os.environ, "CLANG_MODULE_CACHE_PATH": str(scratch / "clang")}
    ))
    errors = graph_errors(manifest)
    for directory in ("Sources", "Examples"):
        for path in sorted((ROOT / directory).rglob("*.swift")):
            errors.extend(source_errors(path.relative_to(ROOT).as_posix(), path.read_text()))
    for error in errors:
        print(error, file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
