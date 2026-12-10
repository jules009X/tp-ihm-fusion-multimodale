# SpeechLab — étape 3.2

Banc vocal indépendant en français : microphone → transcription locale → concepts.
Par défaut, il n'émet aucun message Ivy. L'étape 3.3 ajoute le mode agent `--ivy`,
activé par le lanceur complet `../lancer.command`. Voir `../multimodal/INTEGRATION_VOCALE.md`.
Les tests au clavier n'émettent jamais, même en mode agent.

## Fichiers

```text
SpeechLab/
  app.py                  interface Tkinter et commandes de test
  audio.py                microphone, découpage des phrases, Faster-Whisper
  bridge.py               passerelle Java et politique de qualité non probabiliste
  semantics.py            compréhension déterministe, indépendante de l'audio
  config.json             réglages de transcription et d'acquisition
  requirements.txt        versions figées des dépendances
  installer.command       installation Mac isolée
  lancer.command          lancement Mac, hors ligne
  installer.bat           installation Windows isolée
  lancer.bat              lancement Windows, hors ligne
  test_speechlab.py        tests textuels et découpage synthétique
  validation_audio.json   mesures sur les fichiers audio de test
  VALIDATION.md            bilan et manipulations manuelles
  .gitignore
  .python/                Python 3.11 local installé par uv sur ce Mac
  .venv/                  environnement propre à SpeechLab
  .uv-cache/              cache d'installation, non nécessaire à l'exécution
  models/small/           modèle utilisé, téléchargé une seule fois
  models/base/            modèle conservé pour la comparaison
```

Les dossiers cachés, les modèles et les fichiers Python compilés ne sont pas à
versionner. Ne pas copier un environnement `.venv` de Mac vers Windows.
La sauvegarde du projet précédent est `../TP_IHM_avant_SpeechLab.zip`.

## Lancer sur ce Mac

Déjà installé :

```sh
cd /chemin/vers/TP_IHM
./SpeechLab/lancer.command
```

Première installation sur un autre Mac : installer Python 3.11 avec Tcl/Tk depuis
[python.org](https://www.python.org/downloads/macos/) ou disposer de
[uv](https://docs.astral.sh/uv/). Puis, dans SpeechLab :

```sh
./installer.command
./lancer.command
```

L'installateur réutilise `.venv` s'il existe. Avec uv, Python 3.11 est installé dans
`.python` ; sinon il utilise `python3.11` pour créer `.venv`. Les paquets sont
toujours installés dans `.venv`, jamais dans Conda. Internet est nécessaire pour
l'installation et le premier téléchargement. Le lanceur impose ensuite le mode
hors ligne et le moteur charge uniquement le dossier local du modèle.

## Installer sur Windows x64

Installer Python 3.11 x64 avec Tcl/Tk et le lanceur `py` depuis
[python.org](https://www.python.org/downloads/windows/). Copier les sources de
SpeechLab, puis exécuter `installer.bat`, et enfin `lancer.bat`.
L'installation crée `.venv\Scripts\python.exe` et télécharge le même modèle.
Si nécessaire, installer le runtime Visual C++ x64 indiqué dans la
[documentation CTranslate2](https://opennmt.net/CTranslate2/installation.html).
Le dossier complet `models/small` peut aussi être transféré depuis le Mac.

La résolution des dépendances Windows a été vérifiée. **L'application n'a pas
été exécutée sur un ordinateur Windows.**

## Utilisation et réglages

Le microphone est désactivé au démarrage. Choisir le microphone, puis cliquer
« Activer le microphone ». Autoriser Terminal/Python si macOS le demande dans
Réglages système → Confidentialité et sécurité → Microphone. La transcription
ne demande pas l'autorisation Apple Speech. Désactiver l'écoute de l'ancien
SpeechAgent pendant les essais pour éviter qu'il agisse sur le projet principal.

Prononcer une commande, faire une pause, attendre le résultat. Le bouton d'arrêt
annule le trait audio en cours et invalide les résultats déjà en attente.
Deux phrases identiques réellement prononcées restent deux commandes distinctes.
Chaque phrase découpée possède un identifiant ; un résultat n'est affiché qu'une
fois pour cet identifiant. Aucun enregistrement micro n'est sauvegardé sur disque.

`config.json` se modifie application fermée :

- `model`, `model_directory`, `model_revision` : small multilingue et révision figée.
  Pour comparer base, utiliser `model="base"`, `model_directory="models/base"` et
  `model_revision=null`, puis exécuter l'installateur. Revenir aux valeurs small
  pour les essais de référence.
- `language="fr"`, CPU fixé à `int8`, `cpu_threads=6`, `beam_size=5`.
- `initial_prompt` fournit du contexte au décodeur Whisper. Il ne remplace aucun
  mot dans le texte obtenu et peut être vidé. Aucun correcteur phonétique n'est
  utilisé : « vers », « ver », « verre » et « encarrer » sont refusés.
- `device` : index audio ou `null` pour l'entrée système ; sélection aussi possible
  dans la fenêtre. Les index peuvent changer après un branchement.
- `silence_seconds=0.7`, `rms_threshold=0.008`, `preroll_seconds=0.3`,
  `minimum_speech_seconds=0.09`, durée maximale 12 secondes, mono 16 kHz.
- VAD Silero puis filtres expérimentaux : log-probabilité moyenne ≥ -1,
  probabilité de silence ≤ 0.6 et compression ≤ 2.4. Ils ne constituent pas une
  garantie de bonne reconnaissance. La télémétrie ONNX est désactivée par l'API.

Les expressions composées sont interprétées avant les mots isolés. Le parseur
conserve leur ordre, accepte les commandes partielles et refuse les mots inconnus,
les négations, les actions multiples et les formes/couleurs contradictoires.
Il traite « là » comme une destination ; « la » sans accent n'est une destination
que seule ou en fin de désignation. L'article « la » reste accepté devant un nom.

Tests sans microphone :

```sh
./lancer.command --text "Fais-moi un cercle de la même couleur ici."
./lancer.command --audio /chemin/commande.wav
.venv/bin/python -m unittest -v test_speechlab
```

Sous Windows : `lancer.bat --text "Créer un cercle rouge ici"`, ou
`.venv\Scripts\python.exe -m unittest -v test_speechlab`.

## Intégration de l'étape 3.3

La politique est désormais explicite : `Confidence=NA`, `Engine=FasterWhisper`,
`Policy=FW_LOCAL_V1`, `Quality=PASS`, avec les métriques réelles `LogProb`,
`NoSpeech`, `Compression`. Le minimum de log-probabilité et les maxima des deux
autres métriques sont pris sur les segments. Aucun score probabiliste n'est fabriqué.
Fusion vérifie la provenance et ces bornes dans `VoiceQuality.pde`. Le seuil 0,70
reste appliqué aux anciens messages numériques Apple/Simulator. Cette exception
est une décision expérimentale de qualité, pas une calibration ni une garantie.

Le mode laboratoire conserve l'aperçu `<A_DEFINIR>` non transmissible. Le mode
agent emploie la passerelle existante `SpeechAgent/IvyBridge.java`, la même adresse
`239.255.0.1:2010` et le protocole de suspension/reprise. Le texte saisi reste local.
Le modèle, le parseur et leurs réglages validés sont conservés.

La synthèse fonctionne avec say sur Mac et un adaptateur SAPI sur Windows ; ce
dernier n'a pas été exécuté sur Windows. Pour lancer toute la chaîne et réaliser
les essais avec la palette, lire `../multimodal/INTEGRATION_VOCALE.md`.

Références : [Faster-Whisper](https://github.com/SYSTRAN/faster-whisper),
[sounddevice](https://python-sounddevice.readthedocs.io/en/latest/installation.html),
[TP](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab3-5_fusion.md),
[sra5](https://github.com/truillet/ivy/blob/master/agents/doc_sra5.md).
