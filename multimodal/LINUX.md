# Adaptation Linux de la palette unifiée

Le code prend maintenant en charge Linux : même fenêtre, mêmes agents, mêmes
modèles, grammaire et protocole. La synthèse utilise **eSpeak NG en français**.
Mac conserve `say`, Windows conserve SAPI. La voix eSpeak est plus synthétique
que la voix Thomas du Mac ; les consignes et le guide restent identiques.

**État de validation :** compilation et tests de contrats exécutés depuis le Mac,
avec un programme eSpeak simulé. Pas encore d'essai matériel Linux. Ne pas écrire
« Linux validé » avant les essais réels ci-dessous. Windows reste lui aussi à
valider sur un PC réel. Aucun changement de l'algorithme gestuel, des modèles H/N,
de Fusion ou du protocole Ivy n'est requis pour cette adaptation.

## Premier lancement automatique

La racine propose désormais `lancer.sh` avec préparation en ligne : Python,
Whisper, Processing et Java sont préparés automatiquement si nécessaire.
Le processeur x64 ou ARM64 est détecté sans choix utilisateur.
Les paquets audio/graphiques manquants sur Debian/Ubuntu peuvent être installés
avec `apt-get` après une demande de mot de passe système (`pkexec` ou `sudo`).
Sur une autre distribution, le lanceur explique les composants manquants.
Voir [la procédure commune](../installation/README.md).

Les instructions ci-dessous restent une installation manuelle de maintenance.

## Système visé et prérequis

Linux de bureau 64 bits, x86_64 en priorité : Debian 12 / Ubuntu avec Python 3.11.
Les machines Linux ARM64 ne sont pas validées ici.
Une session X11, ou Wayland avec **XWayland**, est nécessaire pour Java 17 et Tk.
Le lanceur demande un `DISPLAY` actif ; une console SSH sans affichage ne suffit pas.
Utiliser Processing **4.3.3 pour Linux**, avec un **JDK 17** contenant `java` et
`javac`. Le bundle Mac Processing.app ne peut pas être copié sur Linux.

Sur Debian 12, les paquets système peuvent être installés ainsi :

```sh
sudo apt update
sudo apt install python3.11 python3.11-venv python3-tk openjdk-17-jdk \
  espeak-ng libportaudio2 libasound2-plugins libgomp1 fontconfig fonts-dejavu-core
```

Sur Ubuntu ou une autre distribution, adapter les noms des paquets. Si Python
3.11 n'est pas proposé, installer [uv selon sa documentation officielle](https://docs.astral.sh/uv/getting-started/installation/).
L'installateur du projet peut alors obtenir Python 3.11 dans `SpeechLab/.python`,
sans remplacer le Python du système ou Conda. Il vérifie la présence de Tkinter.
Sur une installation minimale, les bibliothèques graphiques X11/Tk et audio
doivent aussi être disponibles. Aucun `sudo` n'est exécuté par nos scripts.

## Installer une fois

1. Copier les sources du projet et ses modèles gestuels. **Ne pas copier les
   environnements `.venv` de Mac ou de Windows.** L'archive des sources les exclut.
   Si un environnement étranger existe déjà, l'installateur le signale sans l'effacer.
2. Télécharger et extraire Processing 4.3.3 **Linux** dans un sous-dossier du
   projet nommé, par exemple, `processing-4.3.3`. Il sera détecté automatiquement.
   Autre possibilité : définir `PROCESSING_HOME` sur son dossier d'installation.
3. Depuis la racine du projet :

```sh
chmod +x lancer.sh SpeechLab/installer-linux.sh
./SpeechLab/installer-linux.sh
```

L'installateur crée ou réutilise `SpeechLab/.venv`, installe les mêmes versions
Python que sur le Mac et télécharge la même révision du modèle Whisper small.
Internet est nécessaire pour cette installation, puis le lancement est local.

Si Processing est ailleurs, ou si plusieurs JDK sont installés :

```sh
export PROCESSING_HOME='/home/moi/Applications/processing-4.3.3'
export JAVA_HOME='/usr/lib/jvm/java-17-openjdk-amd64'
```

Ces chemins sont des **exemples à adapter**. Le chemin du JDK diffère selon la
machine et l'architecture. JAVA_HOME est prioritaire sous Linux ; sinon le
lanceur essaie le JDK de Processing puis celui du système. Un JDK autre que 17
est signalé avant compilation. Les exports d'un terminal ne s'appliquent pas
automatiquement à un autre : placer Processing dans le projet simplifie le lancement.

## Lancer

```sh
./lancer.sh
```

Ou choisir « Exécuter dans un terminal » pour ce script dans le gestionnaire de
fichiers, s'il propose cette option. Le comportement du double-clic dépend de
la configuration du bureau Linux. Une seule fenêtre sert aux interactions ; le
terminal affiche uniquement le démarrage et les diagnostics. Filmer la fenêtre
« La palette ».

```sh
./lancer.sh --simule      # sans microphone, simulateur intégré
./lancer.sh --build-only  # compilation seule
```

Fermer la fenêtre arrête les agents lancés et libère le micro. Les protections
contre les doubles ouvertures et l'arrêt des groupes de processus POSIX sont
conservés. Les messages Ivy restent sur `239.255.0.1:2010` ; autoriser le réseau
local si le pare-feu le demande. Le mode Apple Speech de secours reste réservé
au Mac et n'est pas utilisé sous Linux.

## Tests à faire sur une vraie machine Linux

1. Vérifier la voix française et l'audition réelle :

```sh
espeak-ng --voices=fr
printf '%s\n' 'La palette est prête.' | espeak-ng -v fr -b 1 --stdin
```

2. Lancer la palette et activer le micro. Choisir le bon périphérique dans
   Détails techniques si besoin. Tester une phrase et contrôler la reprise de
   l'écoute après la synthèse.
3. Créer un losange vert par voix/clic ; créer un triangle bleu par voix/geste ;
   déplacer par source puis destination. Contrôler la voix, les clics et le dessin.
4. Effectuer le guide jusqu'au retour automatique à l'accueil ; vérifier la
   copie de couleur, l'annulation, la suppression et la restauration des objets.
5. Fermer puis relancer : une instance par agent, micro de nouveau disponible.
   Vérifier aussi un chemin de projet contenant des espaces et le redimensionnement.

Les journaux UTC sont dans le dossier indiqué par `multimodal/dernier-journal.txt`.
En cas d'erreur, garder les fichiers Palette.log, Fusion.log, SpeechLab.log et
TTSAgent.log. Les tests de contrat exécutés ici figurent dans `traces/linux/`.

## Références techniques consultées

- [Manuel eSpeak NG : voix, entrée standard et UTF-8](https://github.com/espeak-ng/espeak-ng/blob/master/src/espeak-ng.1.ronn).
- [sounddevice : installation de PortAudio sous Linux](https://python-sounddevice.readthedocs.io/en/latest/installation.html).
- [Processing : distributions des différents systèmes](https://processing.org/download/).
