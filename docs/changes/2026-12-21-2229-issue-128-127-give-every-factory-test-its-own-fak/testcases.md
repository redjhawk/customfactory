# Test cases: every factory test runs on its own fake issue (#128)

"The helper" is the shared test helper that hands out a fresh issue; its name is fixed by the technical specification. "The guard" is the new offline check that refuses hand-picked issue numbers. Guard cases build throw-away test files in a temporary directory and run the guard on them, so they do not depend on the real files of `tests/`.

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-TESTISSUE-001, UC-TESTISSUE-001 | unit | Given the helper is loaded by a script. When it asks for one fresh issue. Then the value matches `^[1-9][0-9]*$` (a positive whole number, no sign, no leading zero, no empty output). | Value read through command capture and through a variable, both work. |
| TC-002 | FR-TESTISSUE-001, FR-TESTISSUE-003, UC-TESTISSUE-001 (4a) | unit | Given one script sources the helper. When it asks 50 times. Then the 50 numbers are all different (`sort -u` gives 50 lines). | Requests made inside `$( )` subshells are still distinct (a counter kept only in a variable would repeat). |
| TC-003 | FR-TESTISSUE-002, UC-TESTISSUE-001 (4) | integration | Given two throw-away test files that each ask for 5 fresh issues and print them, and a mini suite runner that runs both files like `tests/run.sh` does (separate processes). When the runner runs both. Then the 10 printed numbers are all different. | Files run in a different order give distinct numbers too. |
| TC-004 | FR-TESTISSUE-002, UC-TESTISSUE-001 (4b) | integration | Given the same two files run concurrently as background processes of one run. When both finish. Then no number appears twice. | Concurrency: no race gives the same number to both. |
| TC-005 | FR-TESTISSUE-003, UC-TESTISSUE-001 (4a) | integration | Given a throw-away test file that asks for 3 fresh issues. When it runs on its own with `bash <file>` outside `tests/run.sh` (no variable of the runner set). Then it prints 3 positive, different numbers and exits 0. | Two successive standalone runs each give unique numbers inside their own run. |
| TC-006 | FR-TESTISSUE-004, UC-TESTISSUE-001 (3) | integration | Given a fake GitHub with an issue prepared under a fresh number N, taken once into a variable. When the factory runs on N, stops, and is run on N again (run and resumption). Then both runs report issue N (the log names `#N`), the second run resumes the state the first left, and the test's check reads the comment on N. | The unprepared state of another fresh issue is untouched. |
| TC-007 | FR-TESTISSUE-001, UC-TESTISSUE-001 (2a) | integration | Given a fresh issue that the test does not prepare on its fake GitHub. When the factory runs on it. Then it fails with the "unknown issue" outcome the scenario expects, and the number in the message equals the fresh issue. | The number differs from every prepared issue of the same test. |
| TC-008 | FR-TESTISSUE-005, UC-TESTISSUE-001 (postcondition) | integration | Given the real `tests/` folder. When the guard runs on it. Then it exits 0 and prints only its own pass line. | Covers all `tests/*.test.sh` and `tests/*.test.mjs`. |
| TC-009 | FR-TESTISSUE-006, UC-TESTISSUE-001 (5) | end-to-end | Given the repository after the change. When `tests/run.sh` runs the whole offline suite. Then it exits 0 and no check fails. | Runs twice (second run is reversed or shuffled when the runner allows it) to show order does not matter. |
| TC-010 | FR-TESTISSUE-006, UC-TESTISSUE-001 (4b, 5a) | integration | Given the scenarios that used 60 (#79 TC-012 and #87 TC-034), 27 and 24 before. When each pair of scenarios runs in both orders. Then each scenario passes in both orders and each still makes the same checks it made before (the check titles of the files are unchanged except for the issue number). | The suite's check count of those files equals the count before the change (pre-change literal: the check count recorded in the technical specification). |
| TC-011 | FR-TESTISSUE-007, FR-TESTISSUE-008, UC-TESTISSUE-002 (1, 3) | integration | Given a throw-away test file with the line `factory run 70`. When the guard runs on that folder. Then it exits non-zero and its output contains the file name, the line number of that line, and the words "fresh issue" with the name of the helper call to use. | The line number is the real one (line 3 of a 3-line file). |
| TC-012 | FR-TESTISSUE-007, FR-TESTISSUE-008, UC-TESTISSUE-002 (1) | integration | Given a throw-away file that calls a helper that runs the factory with a literal issue (for example `run_factory 70 ...` for each such helper present in `tests/`). When the guard runs. Then it fails, naming the file and line. | One case per helper that runs the factory (the technical specification lists them); the same helper with a variable (`"$ISSUE"`) passes. |
| TC-013 | FR-TESTISSUE-007, UC-TESTISSUE-002 (1) | integration | Given files that write `factory run 7`, `.factory/core/bin/factory run 123` and `bash "$FACTORY" run 70` (path or variable before `run`). When the guard runs. Then each form is reported. | Single-digit, three-digit numbers; extra spaces or tabs between `run` and the number; the number inside quotes. |
| TC-014 | FR-TESTISSUE-007, UC-TESTISSUE-002 (1) | integration | Given a throw-away `.test.mjs` file with a `factory run 70` text. When the guard runs. Then it fails naming that file and line. | Non-shell test file type. |
| TC-015 | FR-TESTISSUE-007, FR-TESTISSUE-008, UC-TESTISSUE-002 (1a) | integration | Given a file whose only literal is in a check title, `check "factory run 42 refuses a draft" ...`. When the guard runs. Then it fails naming that line. | Same text in a comment line or an `echo` message. |
| TC-016 | FR-TESTISSUE-008, UC-TESTISSUE-002 (3a) | integration | Given two files with three offending lines in total (two in one file). When the guard runs. Then the output lists three entries, each with its own file and line, and each offender appears once. | Order is by file then line. |
| TC-017 | FR-TESTISSUE-009, UC-TESTISSUE-002 (1c) | integration | Given a file that checks `factory run abc` and `factory run ""` and `factory run` with no argument are refused. When the guard runs. Then it exits 0 and prints only its pass line. | Non-numeric and missing issue. |
| TC-018 | FR-TESTISSUE-009, UC-TESTISSUE-002 (1b) | integration | Given a file with a dependency `#60` in an issue body, a supervisor queue fixture with issue 12, a pull request 45, a workflow run id 987654, a comment id 31, and a duration `sleep 30`, none of them after `factory run`. When the guard runs. Then it exits 0 and prints only its pass line. | A line that has `factory run "$ISSUE"` plus other numbers (`--timeout 30`) passes. |
| TC-019 | FR-TESTISSUE-007, FR-TESTISSUE-009, UC-TESTISSUE-002 (5) | integration | Given a folder with the offending file of TC-011. When the literal is replaced by a fresh-issue variable and the guard runs again. Then it exits 0 and prints only its own pass line (no other output). | Pass output has no file names and no warnings. |
| TC-020 | FR-TESTISSUE-007, FR-TESTISSUE-008 | integration | Given the guard run on a folder with no test files, and on a folder with an unreadable file. When it runs. Then the empty folder passes with only the pass line, and the unreadable file fails with the file named (no silent pass). | Empty and error input. |
| TC-021 | FR-TESTISSUE-007, UC-TESTISSUE-002 (2) | end-to-end | Given the real repository where a temporary test file `tests/zz-tmp.test.sh` with `factory run 70` is added. When `tests/run.sh` runs. Then it exits non-zero and its output names `tests/zz-tmp.test.sh` and the line; after the file is removed the run is green again. | The guard is part of the whole suite, not only runnable alone. |
| TC-022 | FR-TESTISSUE-010, UC-TESTISSUE-003 (1-3) | unit | Given `README.md`. When the section "Development" (the section on the factory's tests) is read. Then it contains the name of the helper that gives a fresh issue and a sentence saying hand-picked issue numbers fail the offline tests. | Both facts are in the same section, and the helper name it gives exists in `tests/`. |
| TC-023 | FR-TESTISSUE-011, UC-TESTISSUE-003 (5) | unit | Given `CHANGELOG.md`. When its top unreleased entry is read. Then it has an entry mentioning that tests get fresh fake issues and that hand-picked numbers fail the offline tests, with the issue reference #127 or #128. | The entry sits under the unreleased or next-version heading, not under a past release. |
| TC-024 | FR-TESTISSUE-010, UC-TESTISSUE-003 (4a) | integration | Given the guard failing on a hand-picked number. When its message is read. Then the way it names to get a fresh issue is the same one the README names (the same helper name appears in both). | Keeps the README and the failure message in step. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-TESTISSUE-001 | TC-001, TC-002, TC-007 |
| FR-TESTISSUE-002 | TC-003, TC-004 |
| FR-TESTISSUE-003 | TC-002, TC-005 |
| FR-TESTISSUE-004 | TC-006 |
| FR-TESTISSUE-005 | TC-008 |
| FR-TESTISSUE-006 | TC-009, TC-010 |
| FR-TESTISSUE-007 | TC-011, TC-012, TC-013, TC-014, TC-015, TC-019, TC-020, TC-021 |
| FR-TESTISSUE-008 | TC-011, TC-012, TC-015, TC-016, TC-020 |
| FR-TESTISSUE-009 | TC-017, TC-018, TC-019 |
| FR-TESTISSUE-010 | TC-022, TC-024 |
| FR-TESTISSUE-011 | TC-023 |

| Use case | Cases |
|---|---|
| UC-TESTISSUE-001 | TC-001 to TC-010 |
| UC-TESTISSUE-002 | TC-011 to TC-021 |
| UC-TESTISSUE-003 | TC-022 to TC-024 |
