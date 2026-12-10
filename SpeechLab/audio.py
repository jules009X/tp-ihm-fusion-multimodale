"""Acquisition et transcription locales. Ce module ne connaît pas la grammaire."""
from collections import deque
from dataclasses import dataclass
from pathlib import Path
import json
import threading
import time
import uuid

import numpy as np
import sounddevice as sd

ROOT = Path(__file__).resolve().parent


def load_config(path=ROOT / "config.json"):
    config = json.loads(Path(path).read_text(encoding="utf-8"))
    if config["sample_rate"] != 16000:
        raise ValueError("Ce banc utilise une acquisition mono fixe à 16 000 Hz.")
    if not 0 < config["minimum_speech_seconds"] < config["maximum_phrase_seconds"]:
        raise ValueError("Durées de parole invalides dans config.json")
    if config["silence_seconds"] <= 0 or config["rms_threshold"] <= 0:
        raise ValueError("Seuil de silence ou seuil RMS invalide")
    return config


@dataclass
class Clip:
    samples: np.ndarray
    speech_end: float
    id: str
    generation: int = 0


class Segmenter:
    """Une seule sortie par phrase ; pré-roll pour conserver l'attaque d'« ici »."""
    def __init__(self, config):
        self.config = config
        self.rate = config["sample_rate"]
        self.preroll = deque(maxlen=max(1, round(config["preroll_seconds"] * 1000 / config["block_ms"])))
        self.reset()

    def reset(self):
        self.preroll.clear()
        self.parts = []
        self.voiced = self.silent = self.total = 0.0
        self.last_voice = 0.0

    def feed(self, block, now):
        duration = len(block) / self.rate
        loud = float(np.sqrt(np.mean(block * block))) >= self.config["rms_threshold"]
        if not self.parts:
            if not loud:
                self.preroll.append(block)
                return None
            self.parts = list(self.preroll)
            self.preroll.clear()
        self.parts.append(block)
        self.total += duration
        if loud:
            self.voiced += duration
            self.silent = 0.0
            self.last_voice = now
        else:
            self.silent += duration
        if self.silent < self.config["silence_seconds"] and self.total < self.config["maximum_phrase_seconds"]:
            return None
        result = None
        if self.voiced >= self.config["minimum_speech_seconds"]:
            result = Clip(np.concatenate(self.parts), self.last_voice, str(uuid.uuid4()))
        self.reset()
        return result


class Microphone:
    def __init__(self, config, on_clip, on_status):
        self.config, self.on_clip, self.on_status = config, on_clip, on_status
        self.stream = None
        self.generation = 0
        self.lock = threading.RLock()
        self.segmenter = Segmenter(config)

    def start(self, device=None):
        self.stop()
        generation = self.generation

        def callback(indata, frames, timing, status):
            if status:
                # Ne pas reconnaître une phrase amputée par une perte audio.
                with self.lock:
                    self.segmenter.reset()
                self.on_status("Audio interrompu : " + str(status))
                return
            with self.lock:
                if generation != self.generation:
                    return
                clip = self.segmenter.feed(indata[:, 0].copy(), time.perf_counter())
                if clip:
                    clip.generation = generation
                    self.on_clip(clip)

        self.stream = sd.InputStream(device=device, channels=1, dtype="float32",
                                     samplerate=self.config["sample_rate"],
                                     blocksize=round(self.config["sample_rate"] * self.config["block_ms"] / 1000),
                                     callback=callback)
        self.stream.start()

    def stop(self, only_if_idle=False, pending=None):
        # Invalider aussi les résultats de transcription déjà en cours.
        with self.lock:
            if only_if_idle and (self.segmenter.parts or pending):
                return False
            self.generation += 1
            self.segmenter.reset()
        if self.stream:
            self.stream.stop()
            self.stream.close()
            self.stream = None
        return True


class Transcriber:
    def __init__(self, config):
        import onnxruntime
        onnxruntime.disable_telemetry_events()
        from faster_whisper import WhisperModel
        self.config = config
        directory = ROOT / config["model_directory"]
        if not (directory / "model.bin").exists():
            raise FileNotFoundError("Modèle absent. Exécuter installer.command ou installer.bat une première fois.")
        started = time.perf_counter()
        # Chemin local et local_files_only : aucun téléchargement pendant l'écoute.
        self.model = WhisperModel(str(directory), device="cpu", compute_type="int8",
                                  cpu_threads=config["cpu_threads"], local_files_only=True)
        self.load_seconds = time.perf_counter() - started

    def transcribe(self, audio):
        from faster_whisper.audio import decode_audio
        samples = decode_audio(str(audio), sampling_rate=16000) if isinstance(audio, (str, Path)) else audio
        started = time.perf_counter()
        result = {"text": "", "metrics": [], "refusal": "", "decode_seconds": 0.0}
        if len(samples) == 0 or float(np.sqrt(np.mean(samples * samples))) < self.config["rms_threshold"] / 2:
            result["refusal"] = "Silence ou niveau audio insuffisant."
            return result
        segments, _ = self.model.transcribe(
            samples, language=self.config["language"], beam_size=self.config["beam_size"],
            initial_prompt=self.config.get("initial_prompt") or None,
            temperature=0, condition_on_previous_text=False, vad_filter=True,
            vad_parameters={"threshold": self.config["vad_threshold"], "min_speech_duration_ms": 64,
                            "min_silence_duration_ms": 200, "speech_pad_ms": 200})
        segments = list(segments)  # La transcription est paresseuse dans faster-whisper.
        result["decode_seconds"] = time.perf_counter() - started
        result["text"] = " ".join(s.text.strip() for s in segments).strip()
        result["metrics"] = [{"avg_logprob": s.avg_logprob, "no_speech_prob": s.no_speech_prob,
                              "compression_ratio": s.compression_ratio} for s in segments]
        if not segments:
            result["refusal"] = "Aucune parole reconnue (filtre VAD ou décodeur)."
        elif any(not np.isfinite(m[k]) for m in result["metrics"] for k in m):
            result["refusal"] = "Métriques invalides : résultat écarté."
        elif any(m["avg_logprob"] < self.config["min_avg_logprob"] or
                 m["no_speech_prob"] > self.config["max_no_speech_prob"] or
                 m["compression_ratio"] > self.config["max_compression_ratio"] for m in result["metrics"]):
            result["refusal"] = "Qualité acoustique insuffisante selon les seuils expérimentaux."
        return result


def download(config):
    # Appelé uniquement par l'installateur, jamais automatiquement au lancement.
    from faster_whisper.utils import download_model
    return download_model(config["model"], output_dir=str(ROOT / config["model_directory"]),
                          revision=config.get("model_revision"))
