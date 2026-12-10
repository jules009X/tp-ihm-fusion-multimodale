#!/bin/sh
# Installer dans le projet uniquement, sans toucher a Conda ni au Python global.
set -eu
cd "$(dirname "$0")"
if [ "$(uname -s)" != Linux ]; then
  echo 'Installateur Linux uniquement. Sur Mac : installer.command ; sur Windows : installer.bat.' >&2
  exit 1
fi
if ! command -v espeak-ng >/dev/null 2>&1; then
  echo 'Installer les prérequis système indiqués dans ../multimodal/LINUX.md, dont espeak-ng.' >&2
  exit 1
fi
if [ ! -d .venv ]; then
  if command -v uv >/dev/null 2>&1; then
    uv python install 3.11 --install-dir "$PWD/.python" --no-bin --cache-dir "$PWD/.uv-cache"
    py311=''
    for candidate in .python/cpython-3.11*-linux-*/bin/python3.11; do
      if [ -x "$candidate" ]; then py311="$candidate"; break; fi
    done
    if [ -z "$py311" ]; then echo 'Python 3.11 géré par uv introuvable.' >&2; exit 1; fi
  elif command -v python3.11 >/dev/null 2>&1; then
    py311=$(command -v python3.11)
  else
    echo 'Installer Python 3.11 avec venv et Tkinter, ou uv, puis relancer. Voir ../multimodal/LINUX.md.' >&2
    exit 1
  fi
  "$py311" -c 'import tkinter' || { echo 'Tkinter manque dans ce Python. Voir ../multimodal/LINUX.md.' >&2; exit 1; }
  "$py311" -m venv .venv
fi
if [ ! -x .venv/bin/python ]; then
  echo 'Le dossier .venv vient probablement d’un autre système. Le renommer puis relancer ; il n’a pas été supprimé.' >&2
  exit 1
fi
.venv/bin/python -c 'import sys, tkinter; assert sys.platform.startswith("linux"), "Environnement Python Linux requis"; assert sys.version_info[:2] == (3, 11), "Python 3.11 requis"' || {
  echo 'Environnement incompatible ou Tkinter absent. Voir ../multimodal/LINUX.md. Aucun environnement existant n’a été supprimé.' >&2
  exit 1
}
.venv/bin/python -c 'import ctypes.util; assert ctypes.util.find_library("portaudio"), "PortAudio absent : installer libportaudio2"'
export PIP_CACHE_DIR="$PWD/.uv-cache/pip"
export PIP_DISABLE_PIP_VERSION_CHECK=1
.venv/bin/python -m pip install -r requirements.txt
export HF_HOME="$PWD/models/.hub"
.venv/bin/python app.py --download
printf '%s\n' 'Installation terminée. Revenir à la racine du projet et exécuter ./lancer.sh'
