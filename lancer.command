#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "${1:-}" = --apple ]; then shift; exec ./multimodal/lancer-apple.command --vocal "$@"; fi
exec sh installation/bootstrap.sh "$@"
