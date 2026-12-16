# LabJudge 2.2 Academic Demonstration

This guide uses an isolated temporary workspace and does not change the
repository's existing examinations.

## Start empty

```bash
DEMO="$PWD/.labjudge-demo"
rm -rf "$DEMO"
./main.sh --workspace "$DEMO" --list-exams
```

The output is empty and the workspace contains no seeded examinations.

## Instructor workflow

Start the guided interface:

```bash
./main.sh --workspace "$DEMO"
```

Choose `1. Create New Exam`, enter `OS_Lab_Final`, and create two questions.
For each question enter marks, limits, languages, test cases, multiline input,
expected output, and weights. The wizard proceeds directly to the next
question and validates the resulting configuration.

Prepare trusted answer files outside the workspace:

```bash
mkdir -p "$DEMO/Student_Answers"
cp trusted/222002101.c trusted/222002102.cpp trusted/222002103.sh "$DEMO/Student_Answers/"
```

Import them with the interface or the non-interactive command:

```bash
./main.sh --workspace "$DEMO" --import-answers \
  --exam OS_Lab_Final --question 1 --from "$DEMO/Student_Answers"
```

The command copies supported files and leaves the external originals unchanged.
Repeat for Question 2, then use `Start Evaluation`. Choose one question or all
ready questions and confirm before execution.

## Results

Use `View Results` to inspect summary CSV, detailed per-test-case results,
statistics, combined results, and evaluation history. Detailed rows include
measured execution duration in milliseconds. Combined results distinguish
students missing a question from genuine zero marks.

Expected scoring is independently checkable: obtained marks equal compilation
marks plus the configured weights of passed test cases. No submission is
executed while importing or viewing source.

## Package and operating-system concepts

```bash
scripts/build-deb.sh
dpkg-deb --info dist/labjudge_2.2.0_all.deb
```

The package installs application files under `/usr/lib/labjudge/` and exposes
`/usr/bin/labjudge`. User data is stored under
`${XDG_DATA_HOME:-$HOME/.local/share}/labjudge/`. The system uses standard
Linux paths, permissions, `tar`, `timeout`, `ulimit`, GCC/G++, and filesystem
CSV reports. It is trusted-local execution, not production isolation.
