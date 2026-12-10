#!/bin/zsh
set -eu
cd "$(dirname "$0")"
if [[ ! -x .venv/bin/python ]]; then
  print 'Exécuter ./installer.command avant le premier lancement.'
  exit 1
fi
export HF_HUB_OFFLINE=1
export HF_HOME="$PWD/models/.hub"
exec .venv/bin/python -u app.py "$@"
