# LabJudge Test Report

Date: 2026-12-15

Environment: Linux workspace, Bash, GCC/G++, `timeout`; repository-local controlled fixtures.

Command:

```bash
bash tests/run_all.sh
```

Observed result:

- Passed: 8
- Failed: 0
- Skipped: 0
- Blocked: 0 for controlled module tests

The suite covered setup, question management, submissions, execution, evaluation, scoring, reporting, and batch integration. Execution tests use temporary controlled programs.

Release limitation: this trusted local academic edition uses the host execution backend by default. It has no complete OS-level sandbox and must not be used for arbitrary untrusted submissions.

Controlled demonstration verification:

- Question 1: 3 submissions, 3 Accepted, each 20/20.
- Question 2: 1 Accepted Shell submission and 1 Compilation_Error C submission; the report showed 10/10 and 0/10 respectively.
- Interactive menu navigation was verified with controlled input.
## LabJudge v2.2 regression status

The current focused regression command is:

```bash
bash tests/run_all.sh
```

Observed result after the v2.2 simplified workflow, timing, analytics, management, and package
additions: `Passed: 11`, `Failed: 0`. The suite covers setup, batch processing,
evaluator, execution, question parsing, reporting, scoring, submission
validation, management/archive safety, timing/analytics, and interactive CLI
navigation.

The Debian package was generated successfully with `scripts/build-deb.sh` and
inspected with `dpkg-deb --info` and `dpkg-deb --contents`. No system-wide
installation or removal was performed; those steps require manual `sudo`
verification.

An independent smoke workflow created an examination, created a question and
test case, duplicated the examination structure without submissions, created a
gzip archive, and deleted the duplicate using confirmation. The existing
`Lab_Final_2026` evaluation also completed with 3 accepted submissions at
20/20 for Question 1 and produced the detailed CSV snapshot.

Known limitations remain intentional: execution is trusted-local host
execution, detailed CSV parsing is designed for the documented fields rather
than arbitrary CSV quoting, and the interactive management submenu is a thin
CLI wrapper around the management functions.
