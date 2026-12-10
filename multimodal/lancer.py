"""Compilation et lancement communs Mac/Windows/Linux ; aucun chemin utilisateur fixe."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import json
import threading
import re
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parent.parent


def existing_agents():
    if os.name == "nt":
        script = "[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); Get-CimInstance Win32_Process | Where-Object { $_.Name -in @('java.exe','javaw.exe') } | Select-Object -ExpandProperty CommandLine"
        result = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script], capture_output=True, text=True, encoding="utf-8", check=True)
    else:
        result = subprocess.run(["ps", "-axo", "command="], capture_output=True, text=True, check=True)
    return any(str(ROOT).lower() in line.lower() and any(tag in line for tag in ("processing.core.PApplet", " UnifiedApp", " IvyBridge", " TTSAgent", "SpeechAgent.app/Contents/MacOS/SpeechAgent")) for line in result.stdout.splitlines())


def processing():
    configured = os.environ.get("PROCESSING_HOME")
    if configured:
        home = Path(configured)
    elif sys.platform == "darwin":
        home = Path("/Applications/Processing.app")
    else:
        choices = sorted(p for p in ROOT.glob("processing*") if p.is_dir())
        executable = shutil.which("processing") or shutil.which("processing-java")
        home = choices[0] if choices else Path(executable).resolve().parent if executable else None
        if home is not None and home.name == "bin" and (home.parent / "modes/java/mode").is_dir():
            home = home.parent
    if home is None or not home.is_dir():
        raise RuntimeError("Installer Processing 4.3.3 et définir PROCESSING_HOME sur son dossier.")
    mac = home / "Contents/Java"
    app = mac if mac.exists() else home
    suffix = ".exe" if os.name == "nt" else ""
    candidates = list(home.glob("Contents/PlugIns/*/Contents/Home/bin/java"))
    candidates += [home / f"java/bin/java{suffix}", home / f"runtime/bin/java{suffix}", home / f"lib/runtime/bin/java{suffix}"]
    if os.environ.get("JAVA_HOME"):
        configured_java = Path(os.environ["JAVA_HOME"]) / f"bin/java{suffix}"
        candidates.insert(0, configured_java)
    if sys.platform.startswith("linux"):
        system_javac = shutil.which("javac")
        if system_javac:
            candidates.append(Path(system_javac).resolve().with_name("java"))
    java = next((p for p in candidates if p.is_file() and p.with_name("javac" + suffix).is_file()), None)
    if java is None:
        raise RuntimeError("JDK Processing introuvable. Définir JAVA_HOME sur un JDK 17.")
    cp = os.pathsep.join(str(p / "*") for p in (app, app / "lib", app / "lib/app", app / "modes/java/mode", app / "core/library"))
    return java, java.with_name("javac" + suffix), cp, str(app / "core/library/*")


def check_linux_jdk(javac):
    result = subprocess.run([str(javac), "-version"], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, check=True)
    if not re.match(r"javac 17(?:[.\s]|$)", result.stdout.strip()):
        raise RuntimeError("JDK 17 requis pour cette version du TP. Definir JAVA_HOME sur le JDK 17.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simule", action="store_true", help="VocalSimulator sans microphone")
    parser.add_argument("--vocal", action="store_true", help="Faster-Whisper (défaut)")
    parser.add_argument("--build-only", action="store_true")
    parser.add_argument("--legacy", action="store_true", help="Anciennes fenêtres pour maintenance")
    args = parser.parse_args()
    if args.simule and args.vocal:
        parser.error("Choisir --simule ou --vocal")
    if sys.platform.startswith("linux") and not args.build_only:
        if not os.environ.get("DISPLAY"):
            raise SystemExit("Ouvrir une session graphique X11 ou activer XWayland sous Wayland (DISPLAY requis par Java 17).")
        if not shutil.which("espeak-ng"):
            raise SystemExit("Installer espeak-ng pour la voix francaise. Voir multimodal/LINUX.md.")
    if existing_agents():
        raise SystemExit("Des agents de ce projet sont déjà actifs. Fermer leur lanceur avant de relancer.")
    from filelock import FileLock, Timeout
    if not args.simule:
        speech_lock = FileLock(str(Path(tempfile.gettempdir()) / ("speechlab-" + hashlib.sha256(str(ROOT / "SpeechLab/app.py").encode()).hexdigest()[:12] + ".lock")))
        try:
            speech_lock.acquire(timeout=0)
            speech_lock.release()
        except Timeout:
            raise SystemExit("SpeechLab est déjà ouvert. Fermer sa fenêtre avant le lancement complet.")
    lock = FileLock(str(Path(tempfile.gettempdir()) / ("ihm-full-" + hashlib.sha256(str(ROOT).encode()).hexdigest()[:12] + ".lock")))
    try:
        lock.acquire(timeout=0)
    except Timeout:
        raise SystemExit("Le projet est déjà lancé. Fermer le lanceur précédent (Ctrl+C).")
    children, logs = [], []
    roles = {}
    from processes import WindowsJob
    job = WindowsJob()
    work = Path(tempfile.mkdtemp(prefix="ihm-integration-"))
    print("Journaux :", work, flush=True)
    (ROOT / "multimodal/dernier-journal.txt").write_text(str(work), encoding="utf-8")
    trace = open(work / "trace.jsonl", "a", encoding="utf-8")
    trace_lock = threading.Lock()
    readers = []
    def cleanup():
        for child in reversed(children):
            if child.poll() is None:
                if os.name == "nt":
                    child.terminate()
                else:
                    try:os.killpg(child.pid, signal.SIGTERM)
                    except ProcessLookupError:pass
        deadline = time.monotonic() + 4
        for child in reversed(children):
            try:
                child.wait(timeout=max(.1, deadline - time.monotonic()))
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
        if os.name != "nt":
            for child in children:
                try:os.killpg(child.pid, signal.SIGKILL)
                except ProcessLookupError:pass
        job.close()
        for reader in readers:
            reader.join(timeout=1)
        for log in logs:
            log.close()
        trace.close()
        lock.release()
    def spawn(name, command):
        # Ivy 1.2.18 : le DatagramSocket NIO de Java 17 ne decouvre pas
        # les autres agents sur certains reseaux macOS. Garder le protocole Ivy.
        if sys.platform == "darwin" and Path(command[0]).name == "java":
            command = [command[0], "-Djdk.net.usePlainDatagramSocketImpl=true", *command[1:]]
        log = open(work / (name + ".log"), "w", encoding="utf-8")
        logs.append(log)
        child = subprocess.Popen([str(x) for x in command], cwd=ROOT, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
                                 start_new_session=os.name != "nt")
        children.append(child)
        roles[child] = name
        job.add(child)
        def capture():
            for line in child.stdout:
                now = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
                record = {"timestamp": now, "epoch_ms": round(time.time()*1000), "agent": name, "line": line.rstrip()}
                with trace_lock:
                    log.write(now + " " + line); log.flush()
                    trace.write(json.dumps(record, ensure_ascii=False) + "\n"); trace.flush()
        reader = threading.Thread(target=capture, daemon=True)
        readers.append(reader); reader.start()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    try:
        java, javac, compile_cp, core = processing()
        if sys.platform.startswith("linux"):
            check_linux_jdk(javac)
        jar = ROOT / "OneDollarIvy/code/ivy-java-1.2.18.jar"
        sketches = ["Palette", "Fusion", "OneDollarIvyMultimodal"]
        if args.simule or not args.legacy:
            sketches.append("VocalSimulator")
        for sketch in sketches:
            print("Compilation", sketch, flush=True)
            with open(work / (sketch + "-build.log"), "w") as log:
                result = subprocess.run([java, "-cp", compile_cp, "processing.mode.java.Commander", f"--sketch={ROOT / sketch}", f"--output={work / sketch}", "--build"], stdout=log, stderr=subprocess.STDOUT)
            if result.returncode:
                raise RuntimeError((work / (sketch + "-build.log")).read_text(errors="replace"))
        voice = work / "voice"
        voice.mkdir()
        sources = [ROOT / "SpeechAgent/IvyBridge.java", ROOT / "TTSAgent/TTSAgent.java", ROOT / "TTSAgent/SpeechOutput.java"]
        subprocess.run([javac, "-encoding", "UTF-8", "-cp", str(jar), "-d", str(voice), *map(str, sources)], check=True)
        if not args.legacy:
            unified_cp = os.pathsep.join([str(work / "Palette"), str(work / "OneDollarIvyMultimodal"), str(work / "VocalSimulator"), str(jar), core])
            subprocess.run([javac, "-encoding", "UTF-8", "-sourcepath", str(ROOT / "multimodal"), "-cp", unified_cp,
                            "-d", str(work / "Palette"), str(ROOT / "multimodal/GestureEngine.java"), str(ROOT / "multimodal/UnifiedApp.java")], check=True)
        if args.build_only:
            print("Compilation complète réussie.")
            return
        classpath = os.pathsep.join([str(voice), str(jar)])
        os.environ["HF_HUB_OFFLINE"] = "1"
        os.environ["PYTHONUTF8"] = "1"
        spawn("TTSAgent", [java, "-Dfile.encoding=ISO-8859-1", f"-Dihm.tts.script={ROOT / 'TTSAgent/sapi.ps1'}", "-cp", classpath, "TTSAgent"])
        for sketch in (sketches if args.legacy else ["Fusion"]):
            cp = os.pathsep.join([str(work / sketch), str(ROOT / sketch / "code/*"), core])
            spawn(sketch, [java, f"-Dihm.hidden={str(not args.legacy).lower()}", "-cp", cp, "processing.core.PApplet", f"--sketch-path={ROOT / sketch}", sketch])
        if not args.legacy:
            preview = [f"-Dihm.preview.dir={os.environ['IHM_PREVIEW_DIR']}"] if os.environ.get("IHM_PREVIEW_DIR") else []
            if os.environ.get("IHM_RESTORE_BOARD"):
                preview.append(f"-Dihm.restore.board={os.environ['IHM_RESTORE_BOARD']}")
            spawn("Palette", [java, *preview, f"-Dihm.gesture.path={ROOT / 'OneDollarIvyMultimodal'}", f"-Dihm.logs={work}",
                              f"-Dihm.simulated={str(args.simule).lower()}", "-cp", unified_cp, "UnifiedApp", ROOT / "Palette"])
        if not args.simule:
            command = [sys.executable, "-u", ROOT / "SpeechLab/app.py", "--ivy", "--java", java, "--bridge-classpath", classpath]
            if not args.legacy:command.append("--hidden")
            spawn("SpeechLab", command)
        print("Agents lancés. Activer le micro dans la fenêtre Palette." if not args.simule else "Mode simulé : saisir des concepts avec F2 dans la fenêtre Palette.", flush=True)
        print("Garder ce Terminal ouvert. Ctrl+C ferme tous les agents.", flush=True)
        while True:
            for child in children:
                if child.poll() is not None:
                    if roles[child] == "Palette" and child.returncode == 0:
                        print("Fenêtre fermée : arrêt de tous les agents.", flush=True)
                        return
                    raise RuntimeError("Un agent a été fermé ou a échoué. Les autres sont arrêtés ; consulter les journaux.")
            time.sleep(.25)
    except KeyboardInterrupt:
        print("Arrêt du projet.")
    except Exception as error:
        print("Erreur :", error, file=sys.stderr)
        sys.exit(1)
    finally:
        cleanup()


if __name__ == "__main__":
    main()
