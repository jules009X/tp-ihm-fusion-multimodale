#!/bin/sh
# Premier Python local, puis preparation commune. Aucun changement de Conda/PATH.
set -eu
cd "$(dirname "$0")/.."
python=SpeechLab/.venv/bin/python
if [ ! -x "$python" ]; then
  if [ -e SpeechLab/.venv ]; then
    echo 'SpeechLab/.venv est incompatible ou incomplet. Le renommer puis relancer ; il est conserve.' >&2
    exit 1
  fi
  mkdir -p .runtime
  # Protege la creation de Python avant que le verrou Python soit disponible.
  if ! mkdir .runtime/bootstrap.lock 2>/dev/null; then
    if [ -f .runtime/bootstrap.lock/pid ] && ! kill -0 "$(cat .runtime/bootstrap.lock/pid)" 2>/dev/null; then
      rm .runtime/bootstrap.lock/pid
      rmdir .runtime/bootstrap.lock
      mkdir .runtime/bootstrap.lock
    else
      echo 'La premiere installation est deja en cours. Attendre sa fin.' >&2
      exit 1
    fi
  fi
  echo $$ > .runtime/bootstrap.lock/pid
  staging=''
  cleanup() {
    [ -z "$staging" ] || rm -rf "$staging"
    rm -f .runtime/bootstrap.lock/pid
    rmdir .runtime/bootstrap.lock 2>/dev/null || true
  }
  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  uv_bin=$(command -v uv || true)
  if [ -z "$uv_bin" ]; then
    case "$(uname -s):$(uname -m)" in
      Darwin:arm64) uv_target=aarch64-apple-darwin; sha=d905e1a64548255c3ed1235fc933e5f7d0d5b7351d2b458c715d47577fe1412c ;;
      Darwin:x86_64) uv_target=x86_64-apple-darwin; sha=ed4e96c5b2c69dc1d3f0866ad5e3b659eeb6bd3e0f2dcf60b7c7d8fa39e77e72 ;;
      Linux:x86_64) uv_target=x86_64-unknown-linux-gnu; sha=0bc2e0afabc7791518b20545e54bc5dec8c401b4063ce4b5060133a73210f8ee ;;
      Linux:aarch64|Linux:arm64) uv_target=aarch64-unknown-linux-gnu; sha=33566e9a9736a658745e843cae59e9d749c46b370ec1a96394a1bbae4cfc64bc ;;
      *) echo 'Systeme/architecture non pris en charge.' >&2; exit 1 ;;
    esac
    if [ -x .runtime/bin/uv ]; then
      uv_bin="$PWD/.runtime/bin/uv"
    else
      staging=$(mktemp -d "$PWD/.runtime/bootstrap.XXXXXX")
      echo 'Premier lancement : telechargement du preparateur Python local...'
      url="https://github.com/astral-sh/uv/releases/download/0.13.12/uv-$uv_target.tar.gz"
      if command -v curl >/dev/null 2>&1; then
        curl --fail --location --retry 2 "$url" -o "$staging/uv.tar.gz"
      elif command -v wget >/dev/null 2>&1; then
        wget -O "$staging/uv.tar.gz" "$url"
      else
        echo 'Installer curl ou wget pour le premier telechargement.' >&2; exit 1
      fi
      if command -v sha256sum >/dev/null 2>&1; then
        actual=$(sha256sum "$staging/uv.tar.gz" | cut -d ' ' -f 1)
      else
        actual=$(shasum -a 256 "$staging/uv.tar.gz" | cut -d ' ' -f 1)
      fi
      if [ "$actual" != "$sha" ]; then echo 'Empreinte uv incorrecte : installation arretee.' >&2; exit 1; fi
      tar -xzf "$staging/uv.tar.gz" -C "$staging"
      mkdir -p .runtime/bin
      mv "$staging/uv-$uv_target/uv" .runtime/bin/uv
      chmod +x .runtime/bin/uv
      uv_bin="$PWD/.runtime/bin/uv"
    fi
  fi
  export UV_PYTHON_INSTALL_DIR="$PWD/SpeechLab/.python"
  export UV_CACHE_DIR="$PWD/SpeechLab/.uv-cache"
  "$uv_bin" python install 3.11 --no-bin
  managed_python=$("$uv_bin" python find --managed-python 3.11)
  "$uv_bin" venv --seed --python "$managed_python" SpeechLab/.venv
  cleanup
  trap - EXIT INT TERM
fi
"$python" -c 'import sys; assert sys.version_info[:2] == (3, 11), "Python 3.11 requis ; environnement existant conserve"'
export PYTHONUTF8=1
export PIP_DISABLE_PIP_VERSION_CHECK=1
export PIP_CACHE_DIR="$PWD/SpeechLab/.uv-cache/pip"
exec "$python" -u installation/prepare.py "$@"
