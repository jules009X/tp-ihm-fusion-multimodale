# Premier lancement avec Internet

Extraire l'archive, puis ouvrir le lanceur correspondant au système :
`lancer.command` sur Mac, `lancer.bat` sur Windows, `lancer.sh` sur Linux.
Sous Linux, le gestionnaire de fichiers doit proposer « Exécuter dans un terminal » ;
sinon utiliser `sh lancer.sh`. Le comportement du double-clic dépend du bureau.
Une archive téléchargée doit être extraite avant d'exécuter le `.bat`.

Le lanceur détecte le système et le processeur. Il réutilise les installations
compatibles, sinon prépare les composants suivants dans le dossier du projet :

- `SpeechLab/.python` et `.venv` : Python 3.11 et dépendances vocales isolées.
- `SpeechLab/models/small` : même révision du modèle Whisper que la version validée.
- `.runtime` : outil uv, Processing 4.3.3 et JDK 17 si ceux-ci manquent.

Les téléchargements proviennent des distributions officielles :
[uv](https://github.com/astral-sh/uv/releases/tag/0.13.12),
[Processing](https://github.com/processing/processing4/releases/tag/processing-1296-4.3.3),
[Temurin Java 17](https://adoptium.net/temurin/releases/?version=17), PyPI et Hugging Face.
Versions et empreintes sont dans `downloads.json`. uv et le JDK sont vérifiés par
SHA-256 ; Processing est contrôlé par taille, version et, pour les archives
vérifiées ici, SHA-256. Les licences incluses dans ces distributions restent
avec leurs fichiers. Les sources et crédits du professeur restent conservés.

Prévoir Internet, de l'espace disque (environ 2 Go libres) et plusieurs minutes
au premier lancement selon la connexion. Un téléchargement interrompu peut
être retenté en relançant. Un environnement incompatible n'est jamais effacé
automatiquement : renommer uniquement le dossier signalé avant de réessayer.
Ne pas copier une `.venv` d'un système vers un autre.

## Composants propres au système

- **Mac macOS 14+ :** autoriser le microphone et le réseau local. La synthèse utilise `say`.
- **Windows 10/11 x64 :** PowerShell est utilisé par le `.bat`, avec des chemins
  correctement cités. Le runtime Microsoft Visual C++ est proposé s'il manque
  (autorisation Windows possible). Une voix française SAPI doit être installée.
- **Linux de bureau :** x64 et ARM64, glibc, X11 ou Wayland avec XWayland.
  Les composants manquants sont proposés via `apt-get` sur Debian/Ubuntu avec
  `pkexec` ou `sudo` (mot de passe système). Sur une autre distribution, un
  message indique les bibliothèques à installer. eSpeak NG fournit la voix française.

Internet ne remplace pas ces autorisations système, un microphone fonctionnel,
ni une session graphique. Les lanceurs ne désactivent pas les protections du système.

## Vérifier sans ouvrir la palette

Ajouter `--prepare-only` au lanceur pour préparer seulement l'environnement,
ou `--build-only` pour compiler sans lancer les agents. `--simule` permet
ensuite d'utiliser la palette sans microphone. Les verrous existants empêchent
de démarrer deux fois les agents ; fermer la palette arrête ses processus.

## État des essais

Sur Mac : 21 tests de contrats réussis ; véritable création d'un Python local
dans un chemin avec espaces, import de Tk et deuxième lancement réussis.
Dans cette copie neuve : installation des dépendances Python et compilation
complète des quatre sketches et des classes Java réussies. Le modèle Whisper
déjà téléchargé et Processing déjà installé ont été réutilisés pour cet essai.
L'installation Mac existante est réutilisée sans téléchargement.
Les vraies archives Processing Windows et Linux x64/ARM64 ont été téléchargées
et leur structure contrôlée. Cela ne constitue pas un essai d'exécution sur ces systèmes.

À faire dans la VM Linux puis sur Windows : premier lancement complet, affichage,
autorisations et enregistrement micro, audition réelle du guide, trois scénarios
multimodaux, fermeture et réouverture sans doublon. Les essais vocaux Mac déjà
validés ne sont pas présentés comme des essais Linux ou Windows.
