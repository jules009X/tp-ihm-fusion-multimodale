#!/bin/sh
# Compiler/lancer les agents. --simule (defaut) ou --vocal. Ctrl+C les ferme.
set -eu
cd "$(dirname "$0")/.."
root="$PWD"
mode="${1:---simule}"
case "$mode" in --simule|--vocal) ;; *) echo "Usage : $0 [--simule|--vocal]"; exit 1 ;; esac
sketches="Palette Fusion OneDollarIvyMultimodal"
if [ "$mode" = --simule ]; then sketches="$sketches VocalSimulator"; fi
java_bin="/Applications/Processing.app/Contents/PlugIns/jdk-17.0.8+7/Contents/Home/bin/java"
if [ ! -x "$java_bin" ]; then
  echo "Processing 4.3.3 introuvable dans /Applications/Processing.app"; exit 1
fi
if pgrep -f '[S]peechAgent.app/Contents/MacOS/SpeechAgent|[j]ava .* TTSAgent$|[j]ava .* IvyBridge( |$)' >/dev/null; then
  echo "Un agent vocal est deja actif. Arret : ./multimodal/arreter.command ; puis relancer."; exit 1
fi
if pgrep -f '[p]rocessing.core.PApplet.*--sketch-path=.*/(OneDollarIvy|OneDollarIvyMultimodal|Palette|Fusion|VocalSimulator)( |$)' >/dev/null; then
  echo "Un sketch est deja actif. Arret : ./multimodal/arreter.command ; puis relancer."; exit 1
fi
lock="${TMPDIR:-/tmp}/ihm-multimodal-${UID:-$(id -u)}.lock"
if ! mkdir "$lock" 2>/dev/null; then
  if [ -f "$lock/pid" ] && kill -0 "$(cat "$lock/pid")" 2>/dev/null; then
    echo "Le lanceur est deja actif."; exit 1
  fi
  rm -f "$lock/pid"; rmdir "$lock"; mkdir "$lock"
fi
echo $$ > "$lock/pid"
children=""
cleanup() {
  trap - EXIT INT TERM
  if [ -n "${work:-}" ] && [ -f "$work/SpeechAgent.pid" ]; then kill "$(cat "$work/SpeechAgent.pid")" 2>/dev/null || true; fi
  for child in $children; do kill "$child" 2>/dev/null || true; done
  rm -f "$lock/pid"; rmdir "$lock" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
work="$(mktemp -d "${TMPDIR:-/tmp}/ihm-multimodal.XXXXXX")"
echo "Compilation Processing. Journaux : $work"
for sketch in $sketches; do
  "$java_bin" -cp "/Applications/Processing.app/Contents/Java/*:/Applications/Processing.app/Contents/Java/modes/java/mode/*" \
    processing.mode.java.Commander --sketch="$root/$sketch" --output="$work/$sketch" --build \
    > "$work/$sketch-build.log" 2>&1 || { cat "$work/$sketch-build.log"; exit 1; }
done
mkdir -p "$work/voice"
javac_bin="$(dirname "$java_bin")/javac"
"$javac_bin" -sourcepath "$root/SpeechAgent:$root/TTSAgent" -cp "$root/OneDollarIvy/code/ivy-java-1.2.18.jar" \
  -d "$work/voice" "$root/SpeechAgent/IvyBridge.java" "$root/TTSAgent/TTSAgent.java"
if [ "$mode" = --vocal ]; then speech_app="$("$root/SpeechAgent/compiler.command")"; fi
"$java_bin" -Dfile.encoding=ISO-8859-1 -cp "$work/voice:$root/OneDollarIvy/code/ivy-java-1.2.18.jar" TTSAgent > "$work/TTSAgent.log" 2>&1 &
children="$children $!"
for sketch in $sketches; do
  "$java_bin" -cp "$work/$sketch:$root/$sketch/code/*:/Applications/Processing.app/Contents/Java/core/library/*" \
    processing.core.PApplet --sketch-path="$root/$sketch" "$sketch" > "$work/$sketch.log" 2>&1 &
  children="$children $!"
done
if [ "$mode" = --vocal ]; then
  mkfifo -m 600 "$work/SpeechAgent.in" "$work/SpeechAgent.out"
  "$java_bin" -cp "$work/voice:$root/OneDollarIvy/code/ivy-java-1.2.18.jar" IvyBridge "$work/SpeechAgent.in" "$work/SpeechAgent.out" > "$work/IvyBridge.log" 2>&1 &
  children="$children $!"
  open -W "$speech_app" --args --root "$root" --pipe-in "$work/SpeechAgent.in" --pipe-out "$work/SpeechAgent.out" \
    --pid-file "$work/SpeechAgent.pid" --log-file "$work/SpeechAgent.log" --state-file "$work/SpeechAgent-state.json" &
  children="$children $!"
fi
echo "Agents lances ($mode). Laissez ce Terminal ouvert. Ctrl+C pour arreter."
if [ "$mode" = --vocal ]; then
  echo "Mode vocal : activer l'ecoute une fois dans SpeechAgent ; autoriser Speech et micro."
else
  echo "Mode simule : utiliser les boutons de VocalSimulator ; aucun microphone actif."
fi
echo "Pour suivre la fusion : tail -f '$work/Fusion.log'"
wait
