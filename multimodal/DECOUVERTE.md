# Palette avec découverte guidée

Version d'usage courant : `./lancer.command` sur Mac, `lancer.bat` sur Windows.
L'accueil présente les formes et les couleurs, « Découvrir la palette » et
« Commencer directement ». Le tableau reste sans boutons de création.

## Dans la fenêtre

- En haut : titre et une seule consigne liée à l'étape courante.
- Au centre : tableau, ou fiche d'aide à la demande.
- En bas : Activer/Couper le micro, Pointer/Dessiner, Aide et Détails techniques.
  L'état d'écoute et le mode de la souris sont indiqués en toutes lettres.
- Détails techniques, replié au départ : $1/$N, score, traits, périphérique,
  apprentissage et journaux. Les raccourcis d'apprentissage y sont actifs.
- L'aide montre les quatre silhouettes, les couleurs avec pastille et nom,
  et les quatre interactions (créer, dessiner, déplacer, effacer). Elle peut être rouverte sans effacer les objets.

La fenêtre est redimensionnable, avec un minimum de 820×640. Le tableau conserve
ses coordonnées logiques 800×600 et s'adapte par mise à l'échelle. Les clics et
les tracés sont reconvertis dans ces mêmes coordonnées. Accueil, aide et panneau
technique ont été rendus à la petite taille pour inspection des chevauchements.

## Revenir au tableau

L’aide et les détails possèdent chacun un bouton « Retour au tableau ». Le bouton Aide devient « Tableau » lorsqu’elle est ouverte ; les détails deviennent « Fermer les détails ». Échap ferme le panneau ouvert sans supprimer les objets. Pointer et Dessiner ferment aussi les panneaux et affichent leur usage. Dans le guide, Dessiner est utilisable pendant l’exercice du triangle ; Quitter le guide permet de passer à un usage libre. En dehors des panneaux, Échap conserve son rôle d’annulation du tracé.

## Parcours découverte complet

Le guide comprend huit chapitres, une consigne à la fois. Un bouton Continuer
sépare les exercices réussis ; il ne valide jamais une action à leur place.

1. Présenter les possibilités, les quatre silhouettes, les trois couleurs,
   les interactions voix/clic/dessin, Entrée, Échap et l'annulation.
2. Activer le micro s'il est coupé ; dire « Crée un losange vert », puis pointer
   son emplacement. Attendre la confirmation effective de Palette.
3. Dire « Déplace cet objet ici », sélectionner le losange mis en évidence,
   puis pointer un emplacement libre de son choix. Attendre son déplacement réel.
4. Dire « Créer bleu », choisir Dessiner, tracer un triangle, puis Entrée.
   La progression exige un triangle réellement reconnu et créé en bleu.
5. Dire « Crée un carré rouge », sans cliquer, puis « Annuler ». Le guide exige
   l'événement d'annulation d'une commande encore en cours, pas un simple état vide.
6. Dire de nouveau « Crée un carré rouge », puis pointer une zone libre.
7. Dire « Crée un cercle de cette couleur ici », pointer le losange vert,
   puis l'emplacement du cercle. La référence doit être résolue ; une zone
   ambiguë propose de recliquer sur une partie isolée du losange.
8. Dire « Efface le carré rouge », puis pointer ce carré. Après la suppression,
   afficher et demander vocalement « Guide terminé. Vous êtes prêt ! ».
   Revenir automatiquement à l'accueil après cinq secondes et l'acquittement
   de réinitialisation de Fusion ; la parole finale n'est pas interrompue.

Le guide utilise un tableau d'exercice temporaire. Les objets personnels sont
mis de côté en mémoire à l'entrée, puis restaurés aux mêmes positions à la fin
ou si l'utilisateur quitte avant la fin. Les objets d'exercice sont retirés,
les traces du geste et la commande incomplète sont réinitialisées, le mode de
reconnaissance et la demande de micro d'avant le guide sont rétablis. L'accueil
propose ensuite Commencer directement ou de refaire la découverte. Redémarrer
le guide depuis Aide repart avec un tableau d'exercice vide.

La progression dépend des messages de Fusion, des événements d'annulation,
des résultats de Palette et du reconnaisseur gestuel ; un échec ne fait pas
sauter l'exercice. Pointer le mauvais objet ne valide pas la sélection.
Les modèles appris et les algorithmes $1/$N ne sont pas modifiés.

Le guide peut être quitté à tout moment. En cas d'abandon, sa parole en cours
est arrêtée ; lors d'une fin réussie, l'annonce finale peut se terminer après
le retour visuel à l'accueil. Les consignes sont demandées une fois par étape,
et leur audition réelle reste à confirmer par l'utilisateur. En mode guide,
Fusion laisse à la fenêtre la responsabilité des consignes vocales équivalentes.
Les fenêtres d'association et de commande sont de deux minutes pour laisser
le temps de lire et d'essayer ; hors guide, les délais de 5 et 30 secondes
restent inchangés. Les commandes complètes s'exécutent sans dire Valider.

Le nettoyage attend l'état IDLE envoyé par Fusion après Guide=OFF : les
éventuelles demandes déjà en transit sont traitées dans le tableau d'exercice
avant la restauration du tableau personnel.

## Commandes naturelles

- « Crée un losange vert » + clic : un losange à la position pointée. Le mot
  « ici » reste utilisable mais n'est plus obligatoire pour ce placement.
- « Créer bleu » + triangle dessiné, terminé par Entrée : un triangle bleu.
- « Déplace cet objet ici » + clic source + clic destination : cet objet est déplacé.
- « Efface le carré bleu », « Efface le bleu » ou « Supprime cet objet » + clic sur la cible : un seul objet est effacé. La forme et la couleur prononcées filtrent les objets sous le pointeur. Une ambiguïté bloque la suppression et demande une précision. Un clic manqué peut être repris ; « Annuler » reste possible avant que la commande soit complète. Aucune suppression globale ni nouveau coloris n’est ajouté.
- Une commande complète s'exécute automatiquement après 250 ms de stabilisation.
  Aucune confirmation « Valider » supplémentaire n'est nécessaire. L'ancien mot
  reste accepté pour compatibilité. « Annuler » interrompt une commande incomplète.
- La copie de couleur et l'ordre flexible couleur/localisation restent préservés.
  Les deux désignations consomment deux clics distincts quand elles sont présentes.

Cas réel corrigé : la transcription « Cré bleu. » produit CREATE BLUE seulement
quand `cre` est en tête et accompagné d'un argument de forme/couleur connu. `cre`
seul, une conversation, une négation ou des intentions contradictoires restent
refusés. Le modèle Whisper et ses contrôles acoustiques, Confidence=NA et les
reconnaisseurs gestuels n'ont pas été remplacés.

## Vérification et traces

```sh
SpeechLab/.venv/bin/python -m unittest discover -s SpeechLab -p test_speechlab.py -v
SpeechLab/.venv/bin/python multimodal/tests/check.py
```

Les tests incluent les exemples affichés, le cas « Cré bleu », l'absence de création
sans action, les commandes naturelles sans confirmation, le clic avant transcription,
la non-duplication, l'annulation, la copie de couleur dans les deux ordres, la
progression du guide, le maintien des objets lors d'ouverture/fermeture de l'aide,
et la conservation des modèles H/N.

Les sorties par agent et `trace.jsonl` sont dans le dossier indiqué par
`multimodal/dernier-journal.txt`. Les actions `USER CONTROL`, les étapes `GUIDE`,
les transcriptions, messages et résultats sont horodatés. Les scénarios réussis
seront exportés en CSV/JSONL dans `multimodal/traces/decouverte` pendant les essais
réels. Aucun chronogramme ni vidéo n'est produit à cette étape.

## Lancement et limites de validation

`lancer.command` utilise le Python isolé de SpeechLab ; aucune modification de
Conda. `lancer.bat` utilise `cd /d "%~dp0"`, un chemin Python cité et un lanceur
commun qui passe les arguments séparément, y compris les chemins avec espaces.
Processing 4.3.3 / JDK 17 et les dépendances SpeechLab sont requis. PROCESSING_HOME
peut désigner le dossier de Processing. Le modèle small se télécharge lors de
l'installation, puis fonctionne localement.

Fermer la fenêtre arrête les agents et libère le micro. Les groupes de processus
Mac et le Job Object Windows sont conservés. Une deuxième tentative simultanée
est refusée. Le comportement de lancement/fermeture est vérifié sur Mac. Le double
clic du .bat, le redimensionnement, le microphone, la voix française SAPI et la
fermeture du Job Object nécessitent encore un PC Windows réel.

Les objets sont conservés pendant la consultation de l'aide, pas sauvegardés entre
deux lancements. Les modèles gestuels appris restent, eux, stockés sur disque.
Le bilan distingue tests programmés, audio synthétique, essais humains et audition
réellement confirmée. Référence : le cahier des charges du professeur, TP3–5.

## Mise à jour suppression et navigation

Le protocole ajoute `Fusion Delete Request=<id> Object=<id_objet>`. Le résultat de Palette porte `Status=OK`, l’identifiant, la forme, la couleur et `Action=DELETE`. Une requête répétée renvoie le résultat enregistré sans effacer un autre objet. Les algorithmes et les modèles $1/$N sont conservés. Le résultat visible et le retour vocal sont « effacé ».

Pour cette relance de maintenance, les quatre objets de la session précédente sont repris depuis un instantané local explicite (`IHM_RESTORE_BOARD` transmet son chemin au processus de la palette). Cela ne crée pas une sauvegarde automatique des sessions. Une relance ordinaire conserve le fonctionnement précédent. Les journaux de la session précédente et le code avant modification sont dans l’archive `TP_IHM_avant_effacement_navigation_20261210-071059.zip`.

Les vérifications de cette mise à jour sont détaillées dans `traces/effacement/ESSAIS.md`.

Bilan du guide complet : `traces/guide_complet/ESSAIS.md`.

## Destination des déplacements

Le centre de l’objet arrive sur le point cliqué, pour les quatre formes. La cible est brièvement marquée. Les clics répétés sur la source ne remplacent pas le point de dépôt. Un clic hors tableau affiche une consigne et ne transmet pas de pointage. Voir `traces/deplacement/ESSAIS.md` pour le diagnostic réel et les vérifications.
