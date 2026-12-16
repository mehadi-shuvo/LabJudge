#!/usr/bin/env bash

read -r a b c

largest=$a

(( b > largest )) && largest=$b
(( c > largest )) && largest=$c

echo "$largest"
