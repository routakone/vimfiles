#!/bin/sh
set -eu

# remove_submodule.sh asks questions, so keep the terminal on fd 3.
exec 3<&0
git clean -nd | sed -n 's/^Would \(remove\|skip repository\) //p' | while IFS= read -r path; do
  ./remove_submodule.sh "$path" <&3
done
git clean -nd
