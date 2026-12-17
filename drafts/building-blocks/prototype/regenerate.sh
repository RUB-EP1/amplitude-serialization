#!/bin/sh
# cspell:disable
# Rewrites models/building-blocks from make_examples.py: sh regenerate.sh <path to CascadeDecays.jl>
# Then run `pre-commit run prettier --all-files` and check.sh.
set -e
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$here/../examples"
python3 "$here/make_examples.py"
julia -O1 --project="$1/docs" "$here/sample.jl" "$here/../samples.json"
python3 "$here/make_models.py" "$here/../samples.json" "$here/../../../models/building-blocks"
