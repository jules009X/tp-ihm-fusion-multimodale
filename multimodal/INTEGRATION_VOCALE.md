# Intégration vocale — étape 3.3

SpeechLab fonctionne en laboratoire sans émission ou comme agent vocal Ivy.
Le projet complet comprend Palette, Fusion, OneDollarIvyMultimodal, SpeechLab
et TTSAgent ; le Java IvyBridge est le transport du seul agent SpeechAgent.

## Lancer et arrêter

Sur Mac, depuis TP_IHM :

```sh
./SpeechLab/installer.command  # première installation uniquement
./lancer.command              # Faster-Whisper, défaut
./lancer.command --simule     # VocalSimulator, aucun microphone
./lancer.command --apple      # secours Apple Speech
```

Sur Windows x64, installer Python 3.11 avec Tcl/Tk, puis :

```bat
SpeechLab\installer.bat
set "PROCESSING_HOME=C:\chemin\vers\processing-4.3.3"
lancer.bat
```

`lancer.bat --simule` conserve le simulateur. Processing 4.3.3 avec son JDK 17
est la référence ; si son JDK n'est pas détecté, définir JAVA_HOME sur un JDK 17.
Ne pas copier le .venv Mac vers Windows. Une voix française SAPI doit être
installée dans Windows ; une voix OneCore seule peut ne pas être exposée à SAPI.
L'absence de voix française est une erreur explicite de démarrage.

Garder le Terminal ouvert. Ctrl+C ferme les agents ; fermer une fenêtre arrête
également la chaîne pour ne pas laisser d'agents partiellement actifs. Sur Mac,
`./multimodal/arreter.command` ferme les agents de ce dossier. Le lanceur vérifie
les anciens processus et utilise un verrou ; SpeechLab a aussi son verrou propre.
Fermer sa fenêtre laboratoire avant de lancer toute la chaîne.

Les journaux sont conservés dans le dossier temporaire annoncé au lancement,
également indiqué dans `multimodal/dernier-journal.txt`. Les sources ne comportent
aucun chemin utilisateur fixe. PROCESSING_HOME est facultatif sur le Mac avec
Processing installé dans /Applications/Processing.app.

## Microphone et modèle

Activer une fois le microphone dans SpeechLab. Choisir explicitement « Micro
MacBook Pro » si le périphérique système par défaut échoue. Autoriser le microphone
pour Terminal/Python/l'application lanceuse demandée par macOS. Apple Speech n'est
pas nécessaire à Faster-Whisper. Autoriser aussi le réseau local de Java si demandé.

Une erreur CoreAudio -10851 / Unknown Object a été observée au premier essai,
puis l'ouverture a fonctionné et les commandes ont été exécutées. Le microphone
fonctionnait aussi dans les essais directs à 16 kHz. La cause matérielle exacte
n'est pas démontrée ; ne pas assimiler cette erreur à un refus d'autorisation.
Le journal indique désormais aussi l'exception exacte. Si un périphérique a changé,
arrêter l'écoute, actualiser la liste, sélectionner le micro intégré ; si l'erreur
persiste, relancer le projet pour réinitialiser CoreAudio/PortAudio.

Faster-Whisper 1.2.1, small multilingue, CPU int8, paramètres de SpeechLab conservés.
Python 3.11 isolé dans SpeechLab/.venv ; Conda inchangé. Le modèle est téléchargé
à l'installation, chargé une fois, puis utilisé hors ligne. Réglages et versions
figées : SpeechLab/config.json et requirements.txt. Le parseur est inchangé.
Le bouton « Analyser le texte » reste toujours un test local, même en mode Ivy.

## Messages et qualité

Bus : **239.255.0.1:2010**. Exemple réellement échangé pendant les tests :

```text
sra5 Parsed='CREATE RECTANGLE GREEN HERE' Confidence=NA NP=1 Num_A=0 Engine=FasterWhisper Policy=FW_LOCAL_V1 Quality=PASS LogProb=-0.243131 NoSpeech=0.000140 Compression=0.840000
Fusion Create Request=1b8319cd-2e66-468e-a4f4-95958d578e03_1 Type=RECTANGLE Color=GREEN X=150 Y=160
Palette Result Request=1b8319cd-2e66-468e-a4f4-95958d578e03_1 Status=OK Object=c6b50517-e3e3-49b0-8da4-380e08896122_1 Type=RECTANGLE Color=GREEN X=150 Y=160
```

Confidence=NA signifie **confiance indisponible**. Aucun score n'est fabriqué.
La politique FW_LOCAL_V1 admet un résultat audio finalisé sans refus acoustique
ni sémantique et vérifie : minimum des avg_logprob entre -1 et 0, maximum des
no_speech_prob entre 0 et 0.6, maximum des compression_ratio entre 0 et 2.4.
Ces métriques ne sont pas calibrées. Quality=PASS est un résultat de contrôles,
pas une probabilité. Fusion/VoiceQuality.pde isole cette exception pour les
messages de SpeechAgent portant Engine/Policy/Quality attendus, et revérifie les
bornes. Pour Apple Speech et VocalSimulator, le seuil numérique historique 0.70
reste inchangé. Ce protocole est une extension documentée du format sra5.

L'ordre des concepts est celui du parseur. NP augmente ; Num_A=0. Les phrases
rejetées et les silences ne sont pas émis. Un identifiant par acquisition évite
les doubles émissions ; Fusion conserve sa déduplication NP et Palette celle de
Request. Deux phrases réellement distinctes peuvent avoir un texte identique.

## Synthèse et suspension

TTSAgent détecte macOS/Windows. Sous Mac, il choisit Thomas si disponible, sinon
une autre voix fr_*. Sous Windows, le script fixe sapi.ps1 utilise SAPI.SpVoice,
une voix dont le code de langue est français, et lit le texte UTF-8 sur stdin.
Le code fixe est passé par EncodedCommand, sans modifier la politique d'exécution
Windows ; ni le texte ni le nom de voix ne sont interpolés dans du code.
Les réponses ppilot5 sont Finished / Stopped / Error ; Stop et Quit sont conservés.
L'encodage Java ISO-8859-1 de réception reste nécessaire au JAR Ivy 1.2.18,
avec conversion explicite du texte ; Fusion émet ses retours en ASCII.

```text
ppilot5 Say=Objet cree.
SpeechAgent Suspend Request=<id>
SpeechAgent Suspended Request=<id>
ppilot5 Answer=Finished
SpeechAgent Resume Request=<id>
SpeechAgent Resumed Request=<id>
```

SpeechLab attend la fin de l'acquisition ET du décodage/envoi en cours avant de
fermer réellement le flux et d'accuser réception. TTS attend au plus 20 secondes ;
sans accusé, il ne parle pas et envoie une erreur. Ainsi une phrase n'est pas coupée
par un feedback intermédiaire. Les retours en attente devenus obsolètes sont
remplacés par le plus récent ; une synthèse déjà commencée n'est pas interrompue.
Le doublon textuel de feedback est filtré pendant six secondes, comme auparavant.
Après la vraie fin de synthèse et 350 ms de marge, reprise si l'utilisateur voulait
toujours écouter. Un watchdog de 45 s est réarmé au moment de la suspension réelle.
Une reprise d'un autre identifiant est ignorée. L'arrêt utilisateur invalide aussi
les résultats audio déjà en attente. Durée maximale de synthèse : 30 secondes.

## Fichiers modifiés

- SpeechLab/app.py et audio.py : mode Ivy optionnel, déduplication finale, arrêt
  atomique conditionnel, suspension différée et reprise selon le souhait d'écoute.
- SpeechLab/bridge.py : nouveau transport stdio vers IvyBridge et qualité FW_LOCAL_V1.
- Fusion/VoiceQuality.pde : nouveau filtre isolé ; Voice.pde appelle ce filtre.
  Aucun autre fichier de Fusion modifié, ni règle de sélection ou délai changé.
- SpeechAgent/IvyBridge.java : stdout UTF-8 explicite pour Python sous Windows,
  comportement FIFO Apple conservé. Sources Swift non modifiées.
- TTSAgent/TTSAgent.java, SpeechOutput.java et sapi.ps1 : adaptateurs natifs,
  voix française, attente de fin de phrase, remplacement des retours obsolètes.
- lancer.command / lancer.bat et multimodal/lancer.py : points d'entrée communs ;
  multimodal/lancer.command redirige vers eux. Ancien lanceur Apple conservé dans
  multimodal/lancer-apple.command ; arreter.command reconnaît les deux lanceurs.
- Tests, README, LISEZMOI et ce bilan : documentation de la version actuelle.
  Aucun paquet ajouté ; aucun modèle gestuel ou réglage Whisper modifié.

## Tests exécutés

- Compilation des trois sketches et des classes Java : réussie sur Mac.
- Démarrage du mode simulé complet, puis du mode vocal complet : réussis.
- Six méthodes unittest, dont 44 cas textuels, contrôles qualité, pauses,
  identifiants et refus de suspendre une phrase/un décodage en cours : réussies.
- Onze contrôles programmés sur les vrais agents Ivy et les classes Processing :
  carré vert, triangle voix/geste, MOVE avec deux pointages, MOVE par flèche,
  copie de couleur, ambiguïté puis couleur discriminante, refus monomodal,
  annulation, déduplication et absence d'erreur des sketches : réussis.
- Trois fichiers audio réellement transcrits par Whisper et intégrés : carré,
  triangle et déplacement. Voix synthétisée Thomas, pas voix humaine.
- Simulation : vrai VocalSimulator compilé, message sra5 historique vérifié.
- Pointage avant transcription : clic 1.8 s avant le résultat ; MOVE avec source
  environ 4.4 s et destination 1.8 s avant le résultat ; bons rôles et coordonnées.
  Copie de couleur puis destination : deux clics consommés dans le bon ordre.
  **Aucun délai Fusion modifié** : association 5 s, READY 6 s, incomplet 30 s, ACK 5 s.
- Essais humains observés dans les journaux : carré vert créé à (710,448), cercle
  rouge créé à (494,124), retours « Objet créé » réellement terminés, micro suspendu
  puis repris. Autres sorties : jaune et plusieurs phrases hors grammaire refusés,
  traces de silence sans émission. Ces observations ne valident pas encore tous
  les scénarios avec la voix humaine.
- Dernière version relancée : compilation réussie, modèle chargé en 0.68 s,
  une instance par agent vérifiée dans la liste des processus. Sonde TTS finale :
  deux demandes identiques, un seul Finished, Suspended avant say, puis Resumed,
  aucune émission sra5. Microphone initialement inactif : cette sonde valide la
  restitution, la déduplication et le protocole, pas une nouvelle reprise de
  capture active. Les reprises de capture active sont observées dans les essais
  humains précédents. Le délai de 20 s sous parole humaine continue reste à retester.
- Une sonde de synthèse lancée pendant les essais humains a échoué sur l'ancien
  délai ACK de 2 s (MicrophoneNotSuspended). Elle n'est pas déclarée réussie :
  la phrase a continué. Le délai a ensuite été porté à 20 s et le watchdog réarmé.

Détails programmés : validation_integration.json. Les algorithmes $1/$N, modèles
personnels H/N, modèles originaux et fichiers Palette sont préservés (empreintes
comparées). Sauvegarde préalable : ../TP_IHM_avant_integration_vocale.zip.

## Essais rapides à faire avec sa voix

Les couleurs admises sont uniquement rouge, vert/verte, bleu/bleue.

1. Activer le micro, dire « Je voudrais un carré de couleur verte ici », cliquer
   une fois sur une zone vide pendant/juste après la phrase. Attendre la transcription,
   puis dire « Valider », ou attendre six secondes. Vérifier un seul carré vert,
   « Objet créé », puis reprise de l'écoute.
2. Dire « Déplace cet objet ici » ; cliquer d'abord DANS le carré, puis sur sa
   destination, dans l'ordre des mots. Attendre le résultat puis « Valider ».
   Pour les rectangles, la position affichée est leur coin supérieur gauche :
   cliquer au centre de la forme, pas à côté.
3. Dire « Créer », dessiner un triangle dans le reconnaisseur en mode N, Entrée,
   puis « Valider ». Deux modalités doivent contribuer.
4. Dire « cet objet ici », cliquer la source puis la destination, dessiner la flèche
   de déplacement en N puis Entrée. Vérifier que l'objet est déplacé, pas recréé.
5. Dire « Créer un cercle de cette couleur ici » ; cliquer un objet isolé pour sa
   couleur puis une zone vide pour la destination ; « Valider ».
6. Deux rectangles superposés de couleurs différentes : « Déplace ce rectangle
   ici », clic source puis destination ; vérifier l'ambiguïté ; dire « Vert »,
   puis « Valider » pour choisir le rectangle vert.
7. « Créer un cercle rouge » sans clic ni geste : aucune création. « Laisse tomber »
   annule. Parler hors sujet ou rester silencieux : aucune nouvelle commande.
8. Pendant un feedback demandé, vérifier que le micro affiche « suspendu », puis
   qu'il reprend. Si une phrase a déjà commencé, elle doit finir avant la synthèse.
   Attendre la fin du feedback avant de commencer volontairement une nouvelle phrase.

## Limites restantes

Windows/SAPI n'ont pas été exécutés sur Windows réel. Le secours Apple est conservé
et compilable ; il n'a pas fait l'objet d'une nouvelle campagne de tests vocaux.
Le corpus réduit et les contrôles expérimentaux ne garantissent pas la justesse
sémantique en bruit réel. Une pause de plus de 0.7 s peut produire des commandes
partielles ; le moteur Fusion sait les accumuler. Si le premier clic dépasse les
5 s d'association, redire la désignation et recliquer. Une parole continue au-delà
du délai TTS peut empêcher le feedback, sans ouvrir le micro pendant la synthèse.
Les essais complets de déplacement/copie/désambiguïsation avec la voix humaine
restent à confirmer. Aucune vidéo, aucun chronogramme ni rapport final commencé.

Références : [énoncé](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab3-5_fusion.md),
[sra5](https://github.com/truillet/ivy/blob/master/agents/doc_sra5.md),
[ppilot5](https://github.com/truillet/ivy/blob/master/agents/doc_ppilot5.md).
