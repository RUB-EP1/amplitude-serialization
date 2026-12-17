#!/bin/sh
# cspell:disable
# Checks the model files in models/building-blocks: sh check.sh <path to CascadeDecays.jl>
set -e
here=$(cd "$(dirname "$0")" && pwd)
for script in verify compare selfconsistency; do
  julia -O1 --project="$1/docs" "$here/$script.jl"
done
