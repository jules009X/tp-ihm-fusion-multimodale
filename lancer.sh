#!/bin/sh
# Point d'entree Linux ; les chemins avec espaces restent des arguments uniques.
set -eu
cd "$(dirname "$0")"
exec sh installation/bootstrap.sh "$@"
