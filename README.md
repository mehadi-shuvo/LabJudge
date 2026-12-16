# LabJudge

LabJudge is a lightweight, filesystem-based programming laboratory examination
and automated assessment system for university instructors.

It manages examinations, questions, test cases, student submissions, local
evaluation runs, detailed results, analytics, archives, and CSV exports from a
Bash command-line interface.

**Current application release:** 2.2.0  
**Debian distribution package:** 1.0.0

## Product overview

- Bash-based and directly executable on Ubuntu/Debian Linux.
- No database, web server, Docker, Python, Node.js, or external service.
- Supports C, C++, and Bash submissions.
- Uses the filesystem as the source of truth.
- Provides interactive and scriptable workflows.
- Preserves historical results and evaluation logs.
- Designed for trusted, instructor-reviewed local submissions.

## Security warning

LabJudge is not a security sandbox. Student programs execute as the invoking
Linux user on the local host. `timeout` and `ulimit` provide practical time and
memory controls, but do not provide filesystem, network, syscall, process,
capability, or privilege isolation.

Use LabJudge only with trusted or reviewed source code. Do not use it as a
production-grade execution boundary for arbitrary untrusted programs.

## Requirements

- Ubuntu or Debian-based Linux.
- Bash 4+.
- GCC and G++.
- GNU `timeout` from the `coreutils` package.
- `awk`, `cmp`, `tar`, `find`, `sed`, `mktemp`, and standard Linux utilities.
- `dpkg-deb` when building or inspecting the Debian package.

## Installation

### Debian package installation

Build the package:

```bash
scripts/build-deb.sh
```

The output is:

```text
dist/labjudge_1.0.0_all.deb
```

Inspect the package before installation:

```bash
dpkg-deb --info dist/labjudge_1.0.0_all.deb
dpkg-deb --contents dist/labjudge_1.0.0_all.deb
```

Install it with Debian’s package manager:

```bash
sudo apt install ./dist/labjudge_1.0.0_all.deb
```

The package installs application files under `/usr/lib/labjudge/` and exposes:

```bash
labjudge --version
labjudge --help
```

### Local installation without root

```bash
PREFIX="$HOME/.local" ./install.sh
```

Ensure `$HOME/.local/bin` is on `PATH`, then run:

```bash
labjudge
```

### Run from the repository

No installation is required for development or demonstrations:

```bash
./main.sh
```

## User data and workspaces

Installed usage stores user data under:

```text
$HOME/LabJudge/
```

Repository usage stores data inside the project directory unless a workspace is
selected explicitly.

Use an isolated workspace for a course, demonstration, or test:

```bash
./main.sh --workspace "$HOME/LabJudge-Demo"
```

The workspace is created automatically and starts without examinations. Existing
workspaces are not automatically deleted.

## Instructor workflow

The primary workflow is:

```text
Create New Exam
  -> Configure questions
  -> Create test cases and marks
  -> Import student answers
  -> Start evaluation
  -> View results and analytics
```

Start interactive mode with `labjudge` or `./main.sh`. The main menu is:

```text
1. Create New Exam
2. Manage Existing Exams
3. Import Student Answers
4. Start Evaluation
5. View Results
6. Storage & Settings
0. Exit
```

The selected examination and question remain in context. `0` returns to the
parent menu, while `0` on the main menu exits. Invalid input and EOF are handled
without modifying data.

### Create an examination

The guided wizard collects the examination name, question count, question title
and description, total marks, compilation marks, time and memory limits,
allowed languages, test cases, expected output, and test-case weights.

Multiline input and output entry ends with a line containing only:

```text
.
```

The wizard validates configuration, paired test-case files, and marking totals
before evaluation is allowed.

### Import student answers

Keep source files in an external directory:

```text
Student_Answers/
├── 222002101.c
├── 222002102.cpp
└── 222002103.sh
```

The import workflow copies valid files into the selected question. It never
moves, deletes, or executes the originals.

### Evaluate submissions

Before execution, LabJudge displays the examination, question, marks, test-case
count, and valid submission count. Evaluation requires explicit confirmation.

Evaluation is sequential and reports student ID, language, status, obtained
marks, result location, and log location.

## Command-line reference

```bash
labjudge --version
labjudge --help
```

```bash
./main.sh --workspace PATH --list-exams
./main.sh --list-questions --exam OS_Lab_Final
./main.sh --create-exam OS_Lab_Final
./main.sh --exam-details OS_Lab_Final
```

Import answers from an external directory:

```bash
./main.sh --workspace "$HOME/LabJudge-Demo" \
  --import-answers \
  --exam OS_Lab_Final \
  --question 1 \
  --from "/path/to/Student Answers"
```

Evaluate one question or all ready questions:

```bash
./main.sh --evaluate --exam OS_Lab_Final --question 1
./main.sh --evaluate-all --exam OS_Lab_Final
```

Generate analytics and combined results:

```bash
./main.sh --analytics --exam OS_Lab_Final --question 1
./main.sh --combined --exam OS_Lab_Final
```

## Filesystem layout

```text
workspace/
├── Exams/
│   └── EXAM_NAME/
│       └── QuestionsNo-N/
│           ├── config.conf
│           ├── testcases/
│           │   ├── input1.txt
│           │   ├── output1.txt
│           │   └── ...
│           └── submissions/
│               ├── STUDENT_ID.c
│               ├── STUDENT_ID.cpp
│               └── STUDENT_ID.sh
├── Results/       # Summary, detailed, and combined CSV reports
├── logs/          # Evaluation run logs
├── Archives/      # tar.gz examination archives
└── temp/          # Temporary managed data
```

Results and logs are separate from source data so source cleanup can preserve
historical grades.

## Question configuration and scoring

Configuration is parsed as data and is never sourced as shell code.

```conf
QUESTION_ID=1
QUESTION_TITLE="Find the Largest Number"
QUESTION_DESCRIPTION="Read three integers and print the largest."
ALLOWED_LANGUAGES="C,C++,Bash"
TOTAL_MARKS=20
COMPILE_MARKS=2
TEST_CASES=2
TEST_CASE_MARKS="9,9"
TIME_LIMIT=2
MEMORY_LIMIT_MB=128
```

The scoring rule is:

```text
obtained marks = compilation marks + marks for passed test cases
```

Compilation or syntax failure receives zero. Runtime errors, timeouts, and
wrong answers retain compilation marks but receive no marks for failed cases.
Test-case weights must match the configured count and compile marks plus
test-case marks must equal total marks.

Output comparison removes trailing whitespace and trailing blank lines while
preserving meaningful characters and line ordering.

## Submission rules

Supported extensions are `.c`, `.cpp`, and `.sh`. Filenames must contain
exactly nine numeric student-ID digits followed by the extension, for example
`222002101.cpp`. Duplicate student IDs are rejected from evaluation.

Importing or viewing source never executes it.

## Reports and results

The original summary CSV format is preserved:

```csv
Student_ID,Language,Obtained_Marks,Total_Marks,Status
```

Detailed reports are written to:

```text
Results/EXAM_NAME/Question-N.detailed.csv
```

They contain run ID, timestamp, examination and question IDs, student ID,
language, compilation status, test-case status, obtained and maximum marks,
execution duration in milliseconds, exit status, diagnostics, percentage, final
status, and stale state.

`Combined.csv` joins question reports by student ID. Missing questions remain
incomplete instead of silently becoming finalized zero grades.

Interactive result tables display student ID, language, marks, test-case status,
duration, and final status. ANSI colors are used only when supported by the
terminal; set `NO_COLOR=1` to disable them.

## Internal architecture

| Module | Responsibility |
|---|---|
| `main.sh` | Workspace selection, CLI parsing, menus, and application entry point |
| `question.sh` | Safe question configuration parsing and validation |
| `submission.sh` | Filename validation, scanning, and duplicate-ID detection |
| `compiler.sh` | C and C++ compilation helpers |
| `execution.sh` | Local process execution, resource limits, and timing |
| `evaluator.sh` | Test-case discovery, execution, and output comparison |
| `scoring.sh` | Marks, percentages, and final evaluation status |
| `report.sh` | Summary CSV generation and evaluation summaries |
| `batch.sh` | Sequential multi-submission evaluation and run logging |
| `management.sh` | Examination, question, test-case, and submission CRUD |
| `analytics.sh` | Detailed reports, statistics, combined reports, and history |
| `storage.sh` | Usage, cleanup, archive, restore, and source-data management |

### Evaluation flow

1. Load and validate `config.conf`.
2. Validate paired input/output test cases.
3. Validate mark distribution.
4. Scan submissions and reject invalid or duplicate IDs.
5. Compile C/C++ or validate Bash syntax.
6. Execute each test case with configured time and memory controls.
7. Compare normalized output with expected output.
8. Calculate marks and final status.
9. Write the standard summary CSV.
10. Persist detailed test-case data and the evaluation log.

The same evaluator, scoring, reporting, and storage modules are used by both
interactive and non-interactive commands.

## Storage and archives

Storage operations are restricted to application-managed directories. Archive
creation uses tar/gzip, validates the archive, and preserves source data by
default. Restoration stages extraction, rejects unsafe paths and links, and
refuses to overwrite an existing examination.

Destructive operations require explicit confirmation. Removing source data
preserves results and logs by default.

## Uninstallation

For a Debian installation:

```bash
sudo apt remove labjudge
```

For a local-prefix installation:

```bash
PREFIX="$HOME/.local" ./uninstall.sh
```

Application files and the `labjudge` command are removed. User examinations,
results, logs, archives, and other user data are preserved by default.

## Testing

Run the full regression suite:

```bash
bash tests/run_all.sh
```

The suite covers setup, compilation, execution, evaluation, scoring, reports,
management, archives, analytics, timing, workspace isolation, and interactive
CLI smoke checks. Tests use temporary fixtures.

## Documentation

- [Instructor User Guide](docs/USER_GUIDE.md)
- [Academic Demonstration Guide](docs/DEMONSTRATION_GUIDE.md)
- [Manual Testing Guide](docs/MANUAL_TESTING.md)
- [Test Report](docs/TEST_REPORT.md)

## Project status

LabJudge is maintained as a lightweight academic project. Review local
security, privacy, grading, and data-retention requirements before using it for
real examinations.
