"""SpeechLab : laboratoire par défaut ; agent vocal avec --ivy."""
import argparse
import json
from pathlib import Path
import queue
import threading
import time
import sys

from semantics import parse, preview


def microphone_hint(platform=None):
    platform = platform or sys.platform
    if platform.startswith("linux"):
        return "Vérifier le périphérique d’entrée et les réglages audio Linux : entrée active et non coupée."
    if platform == "win32":
        return "Vérifier le périphérique et l’autorisation Microphone des applications de bureau dans Windows."
    return "Vérifier le périphérique et l'autorisation Microphone de Terminal/Python dans macOS."


class SpeechLab:
    def __init__(self, root, config, ivy=None):
        import tkinter as tk
        from tkinter import ttk
        from audio import Microphone
        self.root, self.config = root, config
        self.events = queue.Queue()
        self.jobs = queue.Queue(maxsize=2)
        self.microphone = Microphone(config, self.enqueue, lambda s: self.events.put(("status", s)))
        self.ready = self.listening = self.closed = False
        self.seen = set()
        self.np = 0
        self.pending_audio = set()
        self.lease = None
        self.lease_acked = False
        self.lease_until = 0
        self.bridge = None
        self.device_error = ""
        self.last_state = ""
        self.mode = "Agent vocal Ivy" if ivy else "Laboratoire sans envoi Ivy"
        root.title("SpeechLab — " + self.mode)
        root.geometry("860x680")
        frame = ttk.Frame(root, padding=16)
        frame.pack(fill="both", expand=True)
        ttk.Label(frame, text=self.mode,
                  font=("TkDefaultFont", 14, "bold")).pack(anchor="w")
        controls = ttk.Frame(frame)
        controls.pack(fill="x", pady=12)
        self.toggle_button = ttk.Button(controls, text="Activer le microphone", command=self.toggle, state="disabled")
        self.toggle_button.pack(side="left", padx=(0, 10))
        self.device = ttk.Combobox(controls, state="readonly", width=39)
        self.device.pack(side="left", padx=(0, 8))
        ttk.Button(controls, text="Actualiser", command=self.devices).pack(side="left")
        self.status = tk.StringVar(value="Chargement unique du modèle small CPU int8…")
        ttk.Label(frame, textvariable=self.status, wraplength=810).pack(anchor="w")
        self.transcript = tk.StringVar(value="Transcription audio : —")
        self.concepts = tk.StringVar(value="Concepts : —")
        self.refusal = tk.StringVar(value="Motif de refus : —")
        self.latency = tk.StringVar(value="Latence fin de parole → résultat : —")
        self.metrics = tk.StringVar(value="Métriques Whisper non calibrées : —")
        for value in (self.transcript, self.concepts, self.refusal, self.latency, self.metrics):
            ttk.Label(frame, textvariable=value, wraplength=810).pack(anchor="w", pady=5)
        ttk.Separator(frame).pack(fill="x", pady=10)
        ttk.Label(frame, text="Test de compréhension au clavier (ne teste pas Whisper)").pack(anchor="w")
        typed = ttk.Frame(frame)
        typed.pack(fill="x", pady=6)
        self.entry = ttk.Entry(typed)
        self.entry.insert(0, "Je voudrais un carré de couleur verte ici.")
        self.entry.pack(side="left", fill="x", expand=True)
        self.entry.bind("<Return>", lambda e: self.test_text())
        ttk.Button(typed, text="Analyser le texte", command=self.test_text).pack(side="left", padx=8)
        self.message = tk.StringVar(value="Aperçu sra5 : —")
        ttk.Label(frame, textvariable=self.message, wraplength=810).pack(anchor="w", pady=8)
        ttk.Label(frame, text="Confidence=NA ; qualité FW_LOCAL_V1. Le texte saisi reste un aperçu sans émission.",
                  wraplength=810).pack(anchor="w")
        self.log_view = tk.Text(frame, height=10, wrap="word", state="disabled")
        self.log_view.pack(fill="both", expand=True, pady=(12, 0))
        self.devices()
        if ivy:
            from bridge import Bridge
            self.bridge = Bridge(ivy[0], ivy[1], self.events)
        root.protocol("WM_DELETE_WINDOW", self.close)
        threading.Thread(target=self.worker, daemon=True).start()
        root.after(80, self.poll)
        self.log("Microphone inactif. Parler puis laisser environ une seconde de silence.")

    def log(self, text):
        print(text, flush=True)
        self.log_view.configure(state="normal")
        self.log_view.insert("end", text + "\n")
        if int(self.log_view.index("end-1c").split(".")[0]) > 220:
            self.log_view.delete("1.0", "50.0")
        self.log_view.see("end")
        self.log_view.configure(state="disabled")

    def devices(self):
        import sounddevice as sd
        if self.listening:
            return
        try:
            inputs = [(i, d) for i, d in enumerate(sd.query_devices()) if d["max_input_channels"] > 0]
            self.device_ids = [None] + [i for i, _ in inputs]
            self.device["values"] = ["Entrée système par défaut"] + [f"{i} — {d['name']}" for i, d in inputs]
            configured = self.config["device"]
            self.device.current(self.device_ids.index(configured) if configured in self.device_ids else 0)
        except Exception as e:
            self.status.set("Erreur de périphériques audio : " + str(e))

    def toggle(self):
        if self.listening:
            self.microphone.stop()
            self.pending_audio.clear()
            self.listening = False
            self.toggle_button.configure(text="Activer le microphone")
            self.device.configure(state="readonly")
            self.status.set("Microphone inactif — acquisition et résultats en attente annulés.")
        else:
            if self.bridge and not self.bridge.ready:
                self.status.set("Attendre la passerelle Ivy avant d'activer le microphone.")
                return
            if self.lease:
                self.listening = True
                self.toggle_button.configure(text="Désactiver le microphone")
                self.status.set("Écoute souhaitée ; reprise après la synthèse.")
                return
            try:
                self.microphone.start(self.device_ids[self.device.current()])
                self.device_error = ""
                self.listening = True
                self.toggle_button.configure(text="Désactiver le microphone")
                self.device.configure(state="disabled")
                self.status.set("Écoute active — " + self.mode)
            except Exception as e:
                self.microphone.stop()
                self.device_error = str(e)
                self.status.set("Microphone indisponible : " + str(e))
                self.log("ERREUR MICROPHONE : " + repr(e))
                self.log(microphone_hint())

    def enqueue(self, clip):
        self.pending_audio.add(clip.id)  # Sous le verrou de Microphone.callback.
        try:
            self.jobs.put_nowait(clip)
        except queue.Full:
            self.pending_audio.discard(clip.id)
            self.events.put(("status", "Décodeur occupé : phrase écartée. Attendre le résultat avant de reparler."))

    def worker(self):
        from audio import Transcriber
        try:
            transcriber = Transcriber(self.config)
            self.events.put(("ready", transcriber.load_seconds))
        except Exception as e:
            self.events.put(("status", "Échec du chargement : " + str(e)))
            return
        while not self.closed:
            try:
                clip = self.jobs.get(timeout=0.2)
            except queue.Empty:
                continue
            if clip.generation != self.microphone.generation:
                self.events.put(("discard", clip.id))
                continue
            try:
                result = transcriber.transcribe(clip.samples)
                result["utterance_id"] = clip.id
                # Inclut silence de fin, attente en file et décodage.
                result["end_to_result_seconds"] = time.perf_counter() - clip.speech_end
                self.events.put(("audio", (clip, result)))
            except Exception as e:
                self.events.put(("discard", clip.id))
                self.events.put(("status", "Erreur de transcription : " + str(e)))

    def poll(self):
        if self.closed:
            return
        while True:
            try:
                kind, data = self.events.get_nowait()
            except queue.Empty:
                break
            if kind == "ready":
                self.ready = True
                self.toggle_button.configure(state="normal")
                self.status.set(f"Modèle chargé une fois en {data:.2f} s — microphone inactif.")
                self.log(self.status.get())
                self.log(f"Fenêtre Tk affichée : {bool(self.root.winfo_viewable())} ; {self.root.winfo_geometry()}")
            elif kind == "status":
                self.status.set(data)
                self.log(data)
            elif kind == "bridge":
                try:
                    self.read_bridge(data)
                except RuntimeError as error:
                    self.log(str(error))
            elif kind == "discard":
                with self.microphone.lock:
                    self.pending_audio.discard(data)
            elif kind == "audio":
                clip, result = data
                import os
                diagnostic = os.environ.get("IHM_AUDIO_DIAGNOSTICS")
                if diagnostic:
                    import wave
                    import numpy as np
                    directory = Path(diagnostic); directory.mkdir(parents=True, exist_ok=True)
                    with wave.open(str(directory / (clip.id + ".wav")), "wb") as recording:
                        recording.setnchannels(1); recording.setsampwidth(2); recording.setframerate(16000)
                        recording.writeframes((np.clip(clip.samples, -1, 1)*32767).astype('<i2').tobytes())
                    (directory / (clip.id + ".json")).write_text(json.dumps(result, ensure_ascii=False), encoding="utf-8")
                    self.log("AUDIO_ID " + clip.id)
                with self.microphone.lock:
                    self.pending_audio.discard(clip.id)
                if not self.listening or clip.generation != self.microphone.generation or clip.id in self.seen:
                    continue
                self.seen.add(clip.id)
                if len(self.seen) > 256:
                    self.seen = {clip.id}
                self.status.set("Écoute active — " + self.mode)
                self.log(f"USER SPEECH_FINAL Id={clip.id} EndEpochMs={round((time.time()-(time.perf_counter()-clip.speech_end))*1000)}")
                self.transcript.set("Transcription audio : " + (result["text"] or "(vide)"))
                self.latency.set(f"Latence fin de parole → résultat : {result['end_to_result_seconds']:.2f} s "
                                 f"(décodage {result['decode_seconds']:.2f} s)")
                self.log(self.latency.get())
                metrics = "; ".join(f"logp={m['avg_logprob']:.3f}, p_silence={m['no_speech_prob']:.3f}, "
                                    f"compression={m['compression_ratio']:.2f}" for m in result["metrics"])
                self.metrics.set("Métriques Whisper non calibrées : " + (metrics or "—"))
                self.show_meaning(result["text"], "AUDIO", result["refusal"], result)
        try:
            self.try_suspend()
            self.publish_state()
        except RuntimeError as error:
            self.log(str(error))
        self.root.after(80, self.poll)

    def show_meaning(self, text, source, acoustic_refusal="", result=None):
        meaning = parse(text)
        refusal = acoustic_refusal or meaning.refusal
        concepts = [] if refusal else meaning.concepts
        if concepts:
            self.np += 1
        self.concepts.set("Concepts : " + (" ".join(concepts) or "—"))
        self.refusal.set("Motif de refus : " + (refusal or "aucun"))
        self.message.set("Aperçu sra5 : " + preview(concepts, self.np))
        self.log(f"{source} : {text!r} → {refusal or ' '.join(concepts)}")
        if self.bridge and source == "AUDIO" and self.bridge.ready:
            from urllib.parse import quote
            self.bridge.send("SpeechAgent Transcript Text=" + (quote(text, safe="") or "_") + " Status=" + ("REJECT" if refusal else "ACCEPT"))
            if refusal and ("ambigu" in refusal or "Plusieurs" in refusal):
                self.bridge.send("sra5 Event=Speech_Rejected Kind=AMBIGUOUS")
        if self.bridge and source == "AUDIO" and concepts:
            from bridge import audio_message
            message = audio_message(concepts, result, self.np)
            if message:
                try:
                    self.bridge.send(message)
                    self.message.set("Envoyé : " + message)
                    self.log("ENVOI " + message)
                except Exception as e:
                    self.log("Envoi impossible : " + str(e))
            else:
                self.refusal.set("Refus d'émission : qualité FW_LOCAL_V1 insuffisante.")

    def read_bridge(self, line):
        self.log("IVY " + line)
        if line.startswith("READY\t"):
            self.bridge.ready = True
        elif line.startswith("MESSAGE\tPalette\tSpeechLab "):
            command = line.split("\t", 2)[2]
            if command == "SpeechLab Status":
                self.last_state = ""
            elif command.startswith("SpeechLab Microphone="):
                wanted = command.endswith("=ON")
                if wanted != self.listening and self.ready:
                    self.log("USER MICROPHONE requested=" + str(wanted))
                    self.toggle()
            elif command.startswith("SpeechLab Device=") and not self.listening:
                index = int(command.split("=", 1)[1])
                if 0 <= index < len(self.device_ids):
                    self.device.current(index)
                    self.device_error = ""
        elif line == "CLOSED":
            self.bridge.ready = False
            self.lease = None
            self.lease_acked = False
            if self.listening:
                self.toggle()
            self.status.set("Passerelle fermée ; microphone arrêté.")
        elif line.startswith("MESSAGE\tTTSAgent\t"):
            message = line.split("\t", 2)[2]
            request = message.split("Request=", 1)[-1]
            if message.startswith("SpeechAgent Suspend "):
                if self.lease and self.lease != request:
                    return
                self.lease, self.lease_until = request, time.monotonic() + 45
                self.status.set("Synthèse en attente : laisser finir la phrase et son décodage.")
            elif message.startswith("SpeechAgent Resume ") and self.lease == request:
                self.resume()

    def try_suspend(self):
        if not self.lease or not self.bridge.ready:
            return
        if time.monotonic() >= self.lease_until:
            self.log("Fin du délai de sécurité TTS.")
            self.resume()
            return
        if self.lease_acked:
            return
        # Contrôle et invalidation atomiques par rapport au callback audio.
        if not self.microphone.stop(only_if_idle=True, pending=self.pending_audio):
            return
        self.lease_acked = True
        self.lease_until = time.monotonic() + 45
        self.log("MICRO ARRETE avant ACK TTS : " + self.lease)
        self.bridge.send("SpeechAgent Suspended Request=" + self.lease)
        self.status.set("Microphone suspendu pendant la synthèse.")

    def resume(self):
        request, paused = self.lease, self.lease_acked
        self.lease = None
        self.lease_acked = False
        self.bridge.send("SpeechAgent Resumed Request=" + request)
        if paused and self.listening:
            try:
                self.microphone.start(self.device_ids[self.device.current()])
                self.device_error = ""
                self.log("MICRO REPRIS apres TTS : " + request)
                self.status.set("Écoute reprise — " + self.mode)
            except Exception as e:
                self.listening = False
                self.toggle_button.configure(text="Activer le microphone")
                self.status.set("Erreur de reprise : " + str(e))
        elif not self.listening:
            self.status.set("Microphone inactif.")

    def test_text(self):
        # Laisser la dernière transcription audio visible et distincte de la saisie.
        self.show_meaning(self.entry.get(), "TEXTE")

    def publish_state(self):
        if not self.bridge or not self.bridge.ready:
            return
        from urllib.parse import quote
        active = self.microphone.stream is not None and self.microphone.stream.active
        message = (f"SpeechAgent State Ready={int(self.ready)} Wanted={int(self.listening)} "
                   f"Listening={int(active)} Suspended={int(self.lease_acked)} "
                   f"DeviceIndex={self.device.current()} DeviceCount={len(self.device_ids)} "
                   f"Device={quote(self.device.get(), safe='')} Error={quote(self.device_error, safe='')}")
        if message != self.last_state:
            self.bridge.send(message)
            self.last_state = message

    def close(self):
        if self.closed:
            return
        self.closed = True
        self.listening = False
        self.microphone.stop()
        if self.bridge:
            self.bridge.close()
        self.root.destroy()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--text", help="Tester uniquement le parseur, sans charger Whisper")
    parser.add_argument("--audio", nargs="+", type=Path, help="Tester des fichiers enregistrés (pas le micro)")
    parser.add_argument("--download", action="store_true", help="Télécharger le modèle configuré une fois")
    parser.add_argument("--devices", action="store_true")
    parser.add_argument("--ivy", action="store_true", help="Émettre les seuls résultats audio finalisés")
    parser.add_argument("--java", help="Exécutable Java fourni par le lanceur")
    parser.add_argument("--bridge-classpath", help="Classes compilées et Ivy JAR")
    parser.add_argument("--hidden", action="store_true", help="Contrôle micro depuis la fenêtre unifiée")
    args = parser.parse_args()
    if args.text is not None:
        meaning = parse(args.text)
        print(json.dumps({"concepts": meaning.concepts, "refusal": meaning.refusal,
                          "preview": preview(meaning.concepts, 1)}, ensure_ascii=False))
        return
    from audio import load_config
    config = load_config()
    if args.download:
        from audio import download
        print(download(config))
    elif args.devices:
        import sounddevice as sd
        print(sd.query_devices())
    elif args.audio:
        from audio import Transcriber
        engine = Transcriber(config)
        print(json.dumps({"model_load_seconds": engine.load_seconds}))
        for path in args.audio:
            result = engine.transcribe(path)
            meaning = parse(result["text"])
            result.update(file=str(path), concepts=[] if result["refusal"] else meaning.concepts,
                          semantic_refusal=meaning.refusal)
            print(json.dumps(result, ensure_ascii=False))
    else:
        if args.ivy and (not args.java or not args.bridge_classpath):
            parser.error("--ivy nécessite --java et --bridge-classpath (utiliser le lanceur complet)")
        import tkinter as tk
        import signal
        import tempfile
        import hashlib
        from filelock import FileLock, Timeout
        lock = FileLock(str(Path(tempfile.gettempdir()) / ("speechlab-" + hashlib.sha256(str(Path(__file__).resolve()).encode()).hexdigest()[:12] + ".lock")))
        try:
            lock.acquire(timeout=0)
        except Timeout:
            raise SystemExit("SpeechLab est déjà actif. Fermer sa fenêtre avant de relancer.")
        root = tk.Tk()
        application = SpeechLab(root, config, (args.java, args.bridge_classpath) if args.ivy else None)
        if args.hidden:
            root.withdraw()
        signal.signal(signal.SIGTERM, lambda *_: application.close())
        try:
            root.mainloop()
        finally:
            lock.release()


if __name__ == "__main__":
    main()
