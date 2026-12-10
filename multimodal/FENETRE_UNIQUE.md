> Mise à jour : la découverte et la fin naturelle des commandes remplacent les consignes de confirmation ci-dessous. Voir [DECOUVERTE.md](DECOUVERTE.md).

# Démonstration dans une fenêtre unique

La version courante se lance avec `./lancer.command` sur Mac et `lancer.bat` sur
Windows x64. La fenêtre « TP IHM — Fusion multimodale » réunit la palette 800×600,
le microphone, les gestes $1/$N, le pointage et une seule consigne contextuelle.
Les agents Ivy restent sur **239.255.0.1:2010**.

## Installation et lancement

- Mac : Processing 4.3.3 ; `./SpeechLab/installer.command` une première fois.
  Puis double-cliquer sur `lancer.command` ou l'exécuter dans le Terminal.
- Windows : Python 3.11 x64 avec Tcl/Tk, `SpeechLab\installer.bat`, Processing 4.3.3.
  Définir PROCESSING_HOME sur le dossier de Processing (sans ajouter de guillemets
  dans sa valeur). Le JDK de Processing est recherché ; JAVA_HOME peut désigner
  un JDK 17. Une voix française SAPI est nécessaire au retour vocal.
  Double-cliquer sur `lancer.bat`. Le fichier utilise `cd /d "%~dp0"` et cite le
  chemin Python ; les sous-processus sont lancés avec des tableaux d'arguments.
- `--simule` : même fenêtre, sans microphone. Cliquer « Parole simulée (F2) »
  et saisir les concepts, par exemple `CREATE TRIANGLE BLUE`, puis Entrée.
- `--legacy` : anciennes fenêtres pour diagnostic/maintenance.
  `--apple` conserve le secours Apple Speech dans son ancien lanceur Mac.
- Fermer la fenêtre arrête les agents. Ctrl+C dans le Terminal fonctionne aussi.
  Un verrou et un contrôle des anciens processus refusent les doubles lancements.

Sur Mac, les sous-processus appartiennent à des groupes propres au lanceur :
ils sont arrêtés avec leurs descendants. Sur Windows, un Job Object avec
KILL_ON_JOB_CLOSE regroupe les descendants, y compris le pont Java et SAPI.
L'implémentation Windows n'a pas été exécutée sur une machine Windows réelle.

## Utiliser la fenêtre

La grande zone blanche ne comporte aucun bouton de création/déplacement/couleur.
Les contrôles techniques du micro et des outils se trouvent à l'extérieur.

1. Activer le micro en haut à gauche. Son état indique écoute, suspension TTS,
   chargement ou erreur. Micro coupé, « Changer de microphone » permet de choisir
   l'entrée intégrée. Aucun accès Apple Speech n'est nécessaire à Whisper.
2. **Pointer** est actif par défaut. Un clic bref produit un seul pointage au
   relâchement. Un glissement est ignoré dans cet outil : il ne devient pas un geste.
3. Cliquer **Dessiner** pour tracer un geste sur la palette. Les traits indépendants
   sont conservés sans ligne entre eux. Entrée soumet le geste complet au reconnaisseur.
   Un clic parasite ne produit aucun pointage. Retour automatique à Pointer après
   reconnaissance ; Échap efface les traits et revient à Pointer.
4. Parole « Valider » ou délai de six secondes quand la commande est prête.
   « Annuler » / « Laisse tomber » annule la commande de Fusion.
   Échap annule seulement l'acquisition gestuelle, comme dans le sketch initial.
5. En déplacement, pointer à l'intérieur de l'objet source, puis sa destination,
   dans l'ordre des désignations prononcées. La consigne reflète l'état de Fusion.
   Si une désignation a expiré, redire « ici » ou « cet objet » et recliquer.
6. R/N choisissent $1/$N et l'outil Dessiner. L/M préparent l'apprentissage ; saisir
   le nom dans la fenêtre après Entrée, sans boîte de dialogue séparée. E sauvegarde
   explicitement ; I recharge. Ne pas apprendre de modèle pendant l'enregistrement
   d'une démonstration si l'on souhaite préserver le dictionnaire.

Les couleurs admises sont rouge, vert/verte, bleu/bleue. Carré et rectangle ont le
concept RECTANGLE ; losange a DIAMOND. Les mots inconnus ne sont pas corrigés
phonétiquement. Une phrase contenant plusieurs formes/actions incompatibles est
refusée, annule la commande ambiguë en attente et demande une reformulation avant
création. Les phrases valides partielles restent acceptées par Fusion.

## Architecture et changements

- `multimodal/UnifiedApp.java` hérite de Palette compilée : géométrie, objets,
  identifiants, création/déplacement et hit-tests sont réutilisés.
- `multimodal/GestureEngine.java` hérite du sketch OneDollarIvyMultimodal compilé.
  Il initialise les mêmes classes, charge les mêmes modèles et appelle les mêmes
  reconnaisseurs. Les accès JSON passent par des fichiers car il n'a pas de surface
  Processing propre. Aucun fichier source ni modèle des reconnaisseurs n'est modifié.
- `Palette.pde` expose `pointAt(x,y)` et garde les bornes 800×600 indépendamment de
  la taille de la fenêtre. La classification Pointer/Dessiner se fait dans l'interface.
- `Fusion/Presentation.pde` publie une consigne calculée depuis les vrais états et
  désignations. Fusion est invisible, ses règles multimodales et délais sont conservés.
- SpeechLab conserve son laboratoire autonome. En lancement complet, sa fenêtre
  est masquée ; seuls les messages du client Palette contrôlent le micro/périphérique.
  Il publie son état et la transcription ; TTS conserve suspension/reprise effective.
- La grammaire, le modèle small/int8, le filtre vocal et Confidence=NA sont conservés.
  `Utterance=<UUID>` relie le résultat final audio à son émission sra5.
- `lancer.py` compile les PDE puis les adaptateurs Java, et n'ouvre qu'UnifiedApp.
  Les sorties sont horodatées et regroupées en JSONL. Les scripts Mac/Windows restent
  les points d'entrée et n'imposent aucun chemin utilisateur particulier.

## Diagnostic « losange » effectué avec la voix humaine

Avant toute modification du vocabulaire :

| Essai demandé | Transcription réelle | Concepts | Palette |
|---|---|---|---|
| Crée un losange vert ici | Créer un losange vert ici. | CREATE DIAMOND GREEN HERE | DIAMOND GREEN à (713,305) |
| Créer une losange verte ici | Créer une losange verte ici. | CREATE DIAMOND GREEN HERE | DIAMOND GREEN à (540,177) |

Aucune perte de « losange » dans ces deux essais. Les anciens journaux contenaient
« Créer une losange jaune ici », refusé pour « jaune ». Cela explique ce refus
observé, sans démontrer la cause de toutes les tentatives antérieures.
Aucune nouvelle règle DIAMOND ni substitution phonétique n'a donc été ajoutée.
Preuves horodatées dans `traces/diagnostic_losange_avant.jsonl`.

Le premier essai de l'interface automatique a, en revanche, reproduit une perte
DU POINTAGE : un glissement de 88 pixels restait en attente, puis les clics étaient
ignorés pour ne pas devenir des parasites de geste. Whisper et Fusion recevaient
bien HERE. Le correctif est le choix explicite Pointer/Dessiner, avec Pointer par
défaut ; une consigne de geste en cours est aussi prioritaire.

## Tests et limites

- Huit méthodes de tests Python réussies : grammaire, 15 combinaisons textuelles (carré/rectangle inclus),
  formulation féminine, ambiguïtés sans émission de création, saisie clavier sans
  émission, silence, segmentation, seuils et suspension.
- Tests Java sur les vraies classes : chargement H/N, modèles de formes/flèche,
  reconnaissance originale, clic unique, séparation des outils, parasites,
  trait rapide à deux points, sortie de zone, Échap et consignes.
- Audio synthétique Thomas : 12/12 combinaisons des quatre formes avec les trois
  couleurs reconnues. Ce ne sont pas des essais humains.
- Compilation complète réussie dans un chemin Mac contenant des espaces.
- Double ouverture refusée sans lancer de nouveaux agents.
- Fermeture de la première fenêtre unique : le lanceur s'est arrêté normalement
  (code 0), aucun agent restant ; ouverture suivante réussie.
- Les essais manuels de la version finale et leurs traces sont consignés dans
  `traces/ESSAIS.md` au fur et à mesure. Aucun succès non observé n'y est déclaré.
- Windows : syntaxe/arguments et logique de fermeture implémentés, mais double-clic
  réel, périphériques audio, Job Object et SAPI restent à tester sous Windows.
- L'association demeure de cinq secondes, READY six secondes. Une transcription
  lente ou un clic trop ancien exige de redire la désignation puis recliquer.
  Les contrôles acoustiques sont expérimentaux, pas une confiance calibrée.

## Traces pour les chronogrammes

Le dossier du lancement est indiqué dans `multimodal/dernier-journal.txt`.
`trace.jsonl` regroupe les événements ; chaque ligne contient timestamp UTC,
epoch_ms, agent et message. Les fichiers par agent restent disponibles. F1 ouvre
ce dossier depuis la fenêtre ; les détails ne sont pas affichés sur la palette.
Les horodatages du journal sont les instants de collecte locale, avec un léger
écart de transport/thread. EndEpochMs est l'estimation de fin de parole par RMS
(blocs de 30 ms), pas une annotation humaine précise de chaque mot.

`USER POINT`, `USER STROKE`, `USER GESTURE_VALIDATE` identifient les actions.
`AUDIO` relie transcription et concepts ; Utterance et NP identifient le message
vocal, Request et Object relient la décision de Fusion à l'effet visible de Palette.
L'ordre flexible des désignations est conservé.

```sh
SpeechLab/.venv/bin/python multimodal/export_trace.py mon_essai --start 0
```

L'export produit JSONL et CSV (UTC et temps écoulé) dans `multimodal/traces`.
Pour un essai isolé, `--start`/`--stop` sont des indices de lignes du JSONL courant.
Les exports préparés pendant les essais guidés sont listés dans `traces/ESSAIS.md`.
Ils constituent des données pour les chronogrammes ; aucun chronogramme ni vidéo
n'est réalisé ici. Le TP6 reste hors périmètre.

Sauvegarde préalable : `TP_IHM_avant_fenetre_unique_20261209-223613.zip`.
Référence : [cahier des charges du professeur](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab3-5_fusion.md).
