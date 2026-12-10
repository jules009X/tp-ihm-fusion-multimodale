#!/bin/zsh
set -eu
cd "$(dirname "$0")"
# Aucun paquet n'est installé dans Conda ni dans le Python global.
if [[ ! -x .venv/bin/python ]]; then
  if command -v uv >/dev/null 2>&1; then
    uv python install 3.11 --install-dir "$PWD/.python" --no-bin --cache-dir "$PWD/.uv-cache"
    py311=(.python/cpython-3.11-macos-*/bin/python3.11(N))
    "${py311[1]}" -m venv .venv
  elif command -v python3.11 >/dev/null 2>&1; then
    python3.11 -m venv .venv
  else
    print 'Installer Python 3.11 avec Tkinter depuis python.org, ou uv, puis relancer.'
    exit 1
  fi
fi
.venv/bin/python -c 'import sys, tkinter; assert sys.version_info[:2] == (3, 11), "Python 3.11 requis"'
export PIP_CACHE_DIR="$PWD/.uv-cache/pip"
export PIP_DISABLE_PIP_VERSION_CHECK=1
.venv/bin/python -m pip install -r requirements.txt
export HF_HOME="$PWD/models/.hub"
.venv/bin/python app.py --download
print 'Installation terminée. Lancer ./lancer.command'
