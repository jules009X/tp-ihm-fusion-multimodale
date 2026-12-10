# TP IHM — fenêtre unique de fusion multimodale

> Version actuelle : accueil et découverte guidée. Les commandes complètes
> s’exécutent sans demander « Valider ». Aide et détails techniques sont repliables.
> Voir [le mode découverte](multimodal/DECOUVERTE.md).

Version actuelle : gestes Processing $1/$N, Palette, Fusion, SpeechLab (Faster-Whisper) et TTS natif.

## Télécharger et démarrer

Sur [le dépôt GitHub](https://github.com/jules009X/tp-ihm-fusion-multimodale),
choisir **Code → Download ZIP**, puis extraire l'archive. Aucun compte GitHub
n'est nécessaire pour télécharger le dépôt public.

Télécharger et **extraire tout le projet** dans un dossier modifiable, puis lancer :

| Système | Fichier à ouvrir |
| --- | --- |
| Mac Intel ou Apple Silicon, macOS 14+ | `lancer.command` |
| Windows 10/11 x64 | `lancer.bat` |
| Linux de bureau Intel/AMD ou ARM64 | `lancer.sh` (« Exécuter dans un terminal ») |

Le premier lancement nécessite Internet : il prépare automatiquement Python 3.11,
les bibliothèques vocales, le modèle Whisper small et Processing 4.3.3/Java 17
si nécessaire. Attendre la fin des téléchargements (plusieurs centaines de Mo).
Les installations compatibles sont réutilisées. Les environnements portables
restent dans le projet ; aucun changement du Python global ou de Conda.
Les lancements suivants réutilisent ces fichiers sans retéléchargement normal.

Sur Linux Debian/Ubuntu, des composants audio/graphiques manquants peuvent être
installés avec une demande de mot de passe système. Une session graphique est
nécessaire. Sur Windows, accepter si nécessaire l'installation du runtime Visual
C++ ; une voix française SAPI doit être disponible. Autoriser le microphone et
le réseau local si le système les demande. Voir [le premier lancement](installation/README.md)
et [les précisions Linux](multimodal/LINUX.md).

**Validation :** application complète validée manuellement sur Mac. Préparation
d'un Python neuf testée sur Mac ; archives officielles Linux x64/ARM64 et Windows
vérifiées. Le microphone, la synthèse, la fenêtre et la relance sur Linux/Windows
restent à valider sur ces systèmes réels.

Options : `--simule` (sans microphone), `--build-only` (compiler sans lancer),
`--prepare-only` (installation seule). Sur Mac, `--apple` conserve l'ancien
secours Apple Speech. Les installateurs SpeechLab séparés restent disponibles
pour la maintenance ; ils ne sont plus nécessaires avant le lanceur principal.

### Architecture

| Dossier | Rôle |
| --- | --- |
| `multimodal/` | Fenêtre unique, guide et supervision des processus |
| `Palette/` | Tableau et objets graphiques Processing |
| `Fusion/` | Interprétation et combinaison voix, gestes, pointages |
| `OneDollarIvyMultimodal/` | Reconnaisseurs $1/$N et modèles appris |
| `OneDollarIvy/` | Projet gestuel de référence conservé |
| `SpeechLab/` | Microphone, Whisper local, grammaire et filtre vocal |
| `SpeechAgent/` | Pont Java Ivy et ancien secours vocal Mac |
| `TTSAgent/` | Retours vocaux : Mac `say`, Windows SAPI, Linux eSpeak NG |
| `installation/` | Préparation locale et téléchargements par plateforme |

Les sources Processing du professeur, leurs commentaires et les modèles sont
conservés. Références : [énoncé TP3–5](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab3-5_fusion.md)
et [OneDollarIvy du professeur](https://github.com/truillet/OneDollarIvy).

La fenêtre unique réunit le microphone, la palette, le pointage et les gestes.
**Pointer** est actif par défaut ; choisir **Dessiner** pour un geste, puis Entrée.

## Essayer la palette

Choisir **Découvrir la palette** pour le guide pas à pas, ou **Commencer directement**.
Activer le micro, attendre l'indication d'écoute, puis essayer une action à la fois :

1. **Voix + pointage :** dire « Crée un losange vert », puis cliquer une fois sur
   le tableau blanc. Un seul losange apparaît ; aucun « Valider » supplémentaire.
2. **Voix + geste :** dire « Créer bleu », choisir **Dessiner**, tracer un triangle
   en un ou plusieurs traits, puis appuyer sur **Entrée**.
3. **Déplacement :** choisir **Pointer**, dire « Déplace cet objet ici », cliquer
   sur l'objet, puis sur sa destination. Son centre arrive au point choisi.
4. **Effacement :** dire « Efface le carré rouge », puis pointer le carré concerné.
   « Annuler » abandonne l'action en attente.

Formes proposées : carré/rectangle, cercle, triangle et losange. Couleurs vocales :
rouge, vert et bleu. « De cette couleur » permet de copier la couleur d'un objet
par pointage. **Aide** rappelle ces interactions ; **Retour au tableau** retrouve
les objets. Le guide utilise un tableau d'exercice et restitue la scène initiale.
La scène courante redémarre vide après fermeture ; les modèles gestuels sauvegardés
restent disponibles. Les informations avancées sont dans **Détails techniques**.

Les instructions actuelles sont dans [multimodal/DECOUVERTE.md](multimodal/DECOUVERTE.md).
Les traces originales de validation restent conservées dans le dossier de travail Mac.
L’ancienne description de la fenêtre unique reste dans [multimodal/FENETRE_UNIQUE.md](multimodal/FENETRE_UNIQUE.md).
Le précédent bilan vocal reste dans [multimodal/INTEGRATION_VOCALE.md](multimodal/INTEGRATION_VOCALE.md).
Fermer les agents précédents avant de relancer. Garder le Terminal ouvert ; Ctrl+C les ferme.
Le mode laboratoire seul reste accessible avec `./SpeechLab/lancer.command` (aucun envoi Ivy).

## État du rendu

Le code et les lanceurs sont disponibles. La vidéo, les PDF des chronogrammes et
les diagrammes du rendu seront ajoutés après la validation Linux ; ils ne sont
pas encore présents dans ce dépôt. Le TP6 reste un travail séparé.

