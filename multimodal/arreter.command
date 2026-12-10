#!/bin/sh
# Arreter uniquement les agents de CE dossier ; ne pas utiliser killall java.
set -eu
cd "$(dirname "$0")/.."
root="$PWD"
list="$(mktemp "${TMPDIR:-/tmp}/ihm-arret.XXXXXX")"
trap 'rm -f "$list"' EXIT
ps -axo pid=,ppid=,command= | awk -v root="$root" '
  index($0, root) && ($0 ~ /processing.core.PApplet/ || $0 ~ / UnifiedApp( |$)/ || $0 ~ / IvyBridge( |$)/ || $0 ~ / TTSAgent$/ || $0 ~ /SpeechAgent.app\/Contents\/MacOS\/SpeechAgent/) {
    if ($3 ~ /\/java$/ || $3 ~ /\/SpeechAgent$/) print $1, $2
  }' > "$list"
if [ ! -s "$list" ]; then echo "Aucun agent actif pour ce projet."; exit 0; fi
# Le parent lanceur ferme aussi ses autres enfants et libere son verrou.
while read -r pid parent; do
  command="$(ps -p "$parent" -o command= 2>/dev/null || true)"
  case "$command" in *multimodal/lancer.command*|*multimodal/lancer-apple.command*|*multimodal/lancer.py*) kill -TERM "$parent" 2>/dev/null || true ;; esac
done < "$list"
while read -r pid parent; do kill -TERM "$pid" 2>/dev/null || true; done < "$list"
# Certains threads Ivy restent bloques a l'arret : terminer seulement les PID
# identifies ci-dessus, si ce sont toujours des agents du meme projet.
sleep 2
while read -r pid parent; do
  command="$(ps -p "$pid" -o command= 2>/dev/null || true)"
  case "$command" in *"$root"*) kill -KILL "$pid" 2>/dev/null || true ;; esac
done < "$list"
echo "Agents de ce projet arretes. Vous pouvez relancer le mode souhaite."
