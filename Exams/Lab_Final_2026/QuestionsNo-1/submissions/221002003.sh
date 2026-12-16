#!/usr/bin/env bash
set -euo pipefail
read -r a b c
largest=$a
(( b > largest )) && largest=$b
(( c > largest )) && largest=$c
printf "%s\n" "$largest"
