# Manual Testing Guide

Record human results in the `Actual result` and `Evidence` fields; do not mark a test passed without performing it.

| ID | Objective | Command | Expected result | Actual result | Evidence |
|---|---|---|---|---|---|
| M01 | Check setup syntax | `bash -n setup.sh` | Exit 0 | | |
| M02 | List examinations | `./main.sh --list-exams` | `Lab_Final_2026` appears | | |
| M03 | List questions | `./main.sh --list-questions --exam Lab_Final_2026` | Question directories appear | | |
| M04 | Load question data | `bash -c 'source modules/question.sh; load_question_config Exams/Lab_Final_2026/QuestionsNo-1/config.conf; declare -p QUESTION_CONFIG'` | Associative config is printed | | |
| M05 | Scan submissions | `bash -c 'source modules/submission.sh; scan_submissions Exams/Lab_Final_2026/QuestionsNo-1; declare -p VALID_SUBMISSIONS'` | Valid paths are listed | | |
| M06 | Validate marking | `bash tests/test_scoring.sh` | Controlled scoring tests pass | | |
| M07 | Generate controlled report | `bash tests/test_report.sh` | CSV header and rows are valid | | |
| M08 | Run batch fixture | `bash tests/test_batch.sh` | Batch report and log are created | | |
| M09 | Run CLI evaluation | `./main.sh --evaluate --exam Lab_Final_2026 --question 1` | Warning, progress, summary, CSV, and log appear | | |

M09 executes submissions on the local host. Run it only with trusted, instructor-reviewed fixtures. `timeout` and `ulimit` are practical controls, not a complete sandbox.

## v2.2 checks

```bash
./main.sh --version
scripts/build-deb.sh
dpkg-deb --info dist/labjudge_2.2.0_all.deb
bash tests/run_all.sh
```

The focused v2.2 suites use temporary fixtures and verify management/archive
safety, measured execution timing, detailed result persistence, and analytics.
## v2 management workflow

Use a temporary examination for management tests:

```bash
source modules/question.sh; source modules/submission.sh; source modules/management.sh; source modules/analytics.sh; source modules/storage.sh
exam_create Demo_Exam
question_create Demo_Exam 1 "Echo" 10 2 2 128
testcase_create "$EXAM_ROOT/Demo_Exam/QuestionsNo-1" 1 $'hello\n' $'hello\n' 8
```

`exam_delete NAME NAME`, `question_delete EXAM ID CONFIRM`,
`testcase_delete DIR ID CONFIRM`, and `submission_delete DIR FILE CONFIRM`
are confirmation-gated. Imports copy files and reject unsupported names or
existing destinations. Archive a source examination with `archive_create`; a
restore refuses to overwrite an existing examination.

After evaluation inspect `Results/EXAM/Question-N.detailed.csv`, run
`question_analytics` on that file, and generate the consolidated report with
`combined_results EXAM`. Configuration or test-case updates mark an existing
detailed snapshot stale when the analytics module is loaded.
