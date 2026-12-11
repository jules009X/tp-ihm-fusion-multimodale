# TP IHM — fenêtre unique de fusion multimodale

**APEDOH Senam Amenyo Jules et Samy Janaty**

## Vidéo de démonstration

**[▶ Regarder la démonstration des TP3–5 (7 min 08)](rendu/TP3-5/Demonstration_TP_IHM_3-5_APEDOH_JANATY.mp4)**

[Télécharger directement la vidéo MP4](https://github.com/jules009X/tp-ihm-fusion-multimodale/raw/refs/heads/main/rendu/TP3-5/Demonstration_TP_IHM_3-5_APEDOH_JANATY.mp4)

Vidéo complète avec audio, au format MP4 (environ 5 Mo). GitHub n’affiche pas
le lecteur pour ce fichier : cliquer sur **View raw** ou sur le lien de téléchargement
ci-dessus, puis ouvrir le MP4 sur son ordinateur.
Elle présente le guide, la création par voix et pointage, le geste, le déplacement,
la copie de couleur, l’annulation et l’effacement.

## Documents du rendu TP3–5

| Document | Accès |
| --- | --- |
| Rapport : conception, diagrammes, tests et limites (6 pages) | [Ouvrir le rapport PDF](rendu/TP3-5/Rapport_TP35_APEDOH_JANATY.pdf) |
| Chronogrammes : dix situations (7 pages) | [Ouvrir les chronogrammes PDF](rendu/TP3-5/Chronogrammes_TP_IHM_APEDOH_JANATY.pdf) |
| Machine à états : parcours principal | [Image PNG](rendu/TP3-5/Fusion_machine_etats_principale.png) · [SVG](rendu/TP3-5/Fusion_machine_etats_principale.svg) |
| Machine à états : cas particuliers | [Image PNG](rendu/TP3-5/Fusion_machine_etats_complement.png) · [SVG](rendu/TP3-5/Fusion_machine_etats_complement.svg) |
| Figures des chronogrammes et événements relatifs | [SVG et CSV](rendu/TP3-5/chronogrammes/) |
| Rapport modifiable | [Source LaTeX et figures](rendu/TP3-5/sources_rapport/) |

Le rapport couvre les TP3–5. Les trois premiers chronogrammes proviennent
d’essais humains sur Mac ; les autres sont des scénarios illustratifs.
Les résultats humains, les tests programmés et les limites sont distingués.
La vidéo de démonstration est accessible en haut de cette page.

## TP6 — Fission voix et braille

Le [module TP6 et ses instructions](TP6/README.md) sont fournis séparément.
Il comprend le lecteur Processing Java, le simulateur braille adapté du code
fourni et le **ppilot5 v3.3 officiel** avec sa DLL et sa documentation.

**État : prototype, compilation et contrôles du moteur avec réponses simulées
réussis sur Mac ; lecture réelle avec ppilot5 non validée.** ppilot5 exige
Windows/SAPI5. Le TP6 n’est donc pas présenté comme fonctionnant nativement
avec la voix sur Mac ou Linux. Le rapport TP3–5 ne vaut pas validation du TP6.

- Windows : ouvrir `TP6/lancer.bat` (préparation et lancement prévus, à tester).
- Mac : `./TP6/lancer.command --build-only` pour compiler uniquement.
- Linux : `sh TP6/lancer.sh --build-only` pour compiler uniquement (non testé sur Linux).
- Un ppilot5 Windows externe peut être visé avec `--external-voice` ; cette
  configuration réseau n’a pas été validée sur deux machines.

Le lancement de la palette TP3–5 reste inchangé à la racine du dépôt.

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

Le code, les lanceurs et les documents TP3–5 sont disponibles dans les liens en
haut de cette page. La vidéo de démonstration est également disponible. Les essais matériels Windows/Linux
ne sont pas validés. Le TP6 est fourni comme prototype distinct, avec sa propre
liste de vérifications restantes.

