# LabJudge 2.2 Instructor Guide

LabJudge is a local Bash application for trusted, instructor-reviewed C, C++,
and Bash submissions. It is not a security sandbox. `timeout` and `ulimit`
provide practical resource controls, but they do not provide filesystem,
network, syscall, or process isolation.

## Installation

```bash
scripts/build-deb.sh
sudo apt install ./dist/labjudge_2.2.0_all.deb
labjudge --version
```

For a writable local prefix, installation does not require root:

```bash
PREFIX="$HOME/.local" ./install.sh
```

Installed application files live under `/usr/lib/labjudge/`. User data lives
under `${XDG_DATA_HOME:-$HOME/.local/share}/labjudge/`. Repository usage
continues to work with `./main.sh`.

## Navigation and workflow

Run `labjudge` or `./main.sh`. The main menu covers examinations, questions,
test cases, submissions, evaluation, results, history, storage, and system
information. The selected examination and question remain visible in the
header. `B` goes back, `H` goes home, `E` changes examination, `Q` changes
question, and `0` exits. EOF safely exits or cancels the current prompt.

Create an examination, create questions, configure test cases, import source
files, and start evaluation explicitly. Multiline test-case entry ends with a
line containing only `.`. Imports copy files and never execute them. Invalid
questions cannot be evaluated. Destructive operations require confirmation.

Results are stored as summary `Question-N.csv`, detailed per-test-case
`Question-N.detailed.csv`, and combined `Combined.csv`. Detailed rows include
run ID, marks, diagnostics, exit status, and measured elapsed wall-clock
duration in milliseconds. Missing questions in combined reports are marked
incomplete.

Storage cleanup preserves results and logs by default. Archive restoration
validates contents, stages extraction, and refuses to overwrite an existing
examination.

## Troubleshooting and removal

Submissions must use nine digits followed by `.c`, `.cpp`, or `.sh`. If
evaluation is refused, validate question configuration and every input/output
pair. Check System Information for missing `gcc`, `g++`, `timeout`, `awk`,
`cmp`, or `tar`.

```bash
sudo apt remove labjudge
```

Uninstallation removes application files but preserves user examinations,
results, logs, and archives. Timeout and `ulimit` are resource controls, not a
complete security boundary.
