"""Passerelle Java existante ; aucune connexion Ivy dans le mode laboratoire."""
import subprocess
import threading
import math
import sys


def audio_message(concepts, result, np):
    metrics = result.get("metrics", [])
    if not concepts or result.get("refusal") or not metrics:
        return None
    logp = min(m["avg_logprob"] for m in metrics)
    silence = max(m["no_speech_prob"] for m in metrics)
    compression = max(m["compression_ratio"] for m in metrics)
    if not all(math.isfinite(x) for x in (logp, silence, compression)):
        return None
    # Politique non probabiliste, reproduite dans Fusion/VoiceQuality.pde.
    if not (-1 <= logp <= 0 and 0 <= silence <= .6 and 0 <= compression <= 2.4):
        return None
    message = (f"sra5 Parsed='{' '.join(concepts)}' Confidence=NA NP={np} Num_A=0 "
            f"Engine=FasterWhisper Policy=FW_LOCAL_V1 Quality=PASS "
            f"LogProb={logp:.6f} NoSpeech={silence:.6f} Compression={compression:.6f}")
    if result.get("utterance_id"):
        message += " Utterance=" + result["utterance_id"]
    return message


class Bridge:
    def __init__(self, java, classpath, events):
        self.ready = False
        self.events = events
        # Meme compatibilite UDP Java 17 que les autres agents de la palette Mac.
        network = ["-Djdk.net.usePlainDatagramSocketImpl=true"] if sys.platform == "darwin" else []
        self.process = subprocess.Popen([java, *network, "-cp", classpath, "IvyBridge"],
                                        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        text=True, encoding="utf-8", bufsize=1)
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.process.stdout:
            self.events.put(("bridge", line.strip()))
        self.events.put(("bridge", "CLOSED"))

    def send(self, message):
        if not self.ready:
            raise RuntimeError("Passerelle Ivy non prête : aucun envoi")
        try:
            self.process.stdin.write("SEND\t" + message + "\n")
            self.process.stdin.flush()
        except OSError as error:
            self.ready = False
            self.events.put(("bridge", "CLOSED"))
            raise RuntimeError("Passerelle fermée") from error

    def close(self):
        self.ready = False
        try:
            self.process.stdin.close()
        except OSError:
            pass
        try:
            self.process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
