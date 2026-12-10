#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
exec sh installation/bootstrap.sh --tp6 "$@"
