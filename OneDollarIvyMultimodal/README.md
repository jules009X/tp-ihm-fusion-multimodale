# Reconnaisseur pour le prototype multimodal

Copie du reconnaisseur final ; ouvrir `OneDollarIvyMultimodal.pde`.
Le nom de bus `OneDollarIvy` est inchangé. Le $N autorise désormais des nombres
de traits différents ; ses calculs de normalisation et de comparaison sont conservés.
Trois modèles géométriques de référence (`cercle`, `losange`, `deplacer`)
sont ajoutés au JSON, en préservant H/N. Ne pas lancer simultanément le sketch original.
Voir `../multimodal/LISEZMOI.txt` et `../multimodal/SPECIFICATION.txt`.

Documentation de la version de référence ci-dessous (son fichier principal
s'appelle `OneDollarIvy.pde` ; dans cette copie, utiliser le nom indiqué ci-dessus).

# OneDollarIvy

OneDollarIvy  est un agent codé en [Processing](https://www.processing.org) permettant de reconnaître un ensemble de gestes unistrokes appris au préalable (et stockés). Ce code implémente l'algorithme du $1 Recognizer (http://faculty.washington.edu/wobbrock/pubs/uist-07.01.pdf)

OneDollarIvy permet aussi d'envoyer le résultat de sa reconnaissance sur le [bus ivy](https://github.com/truillet/ivy).

## Objectif du TP

Étendre le projet de Ph. Truillet en Processing, mode Java : conserver le $1
Recognizer monotracé, ajouter le $N multitracé, apprendre et sauvegarder des
gestes, puis transmettre les reconnaissances sur Ivy.

Énoncé : https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab2_gestes.md

Code d'origine : https://github.com/truillet/OneDollarIvy

Algorithme $N : Anthony et Wobbrock (2010),
https://faculty.washington.edu/wobbrock/pubs/gi-10.02.pdf

## Architecture

| Fichier | Rôle |
| --- | --- |
| `OneDollarIvy.pde` | Initialisation, interface, clavier et émission Ivy. |
| `FSM.pde` | États et modes de l'application. |
| `Recorder.pde` | Acquisition et dessin des traits ; filtre multitracé de 5 pixels. |
| `Recognizer.pde` | Reconnaissance, apprentissage et fichiers `.dat` du $1. |
| `Template.pde` | Modèle normalisé du $1. |
| `NDollarRecognizer.pde` | Modèles, permutations et reconnaissance $N. |
| `MultistrokeStorage.pde` | Import/export JSON des modèles personnels $N. |
| `Point.pde`, `Rectangle.pde`, `Result.pde` | Structures communes. |
| `code/ivy-java-1.2.18.jar` | Bibliothèque Ivy fournie par le professeur. |
| `data/templates/` | Modèles $1 : circle, triangle, m, w. |
| `data/multistroke_templates/templates.json` | Traits originaux des modèles personnels H et N. |
| `data/onedollar.jpg`, `data/TwCenMT-Regular-16.vlw` | Image et police du sketch. |
| `../ivy-test/IvyReceiver.java` | Agent indépendant affichant les messages reçus. |
| `../ivy-test/recevoir.command` | Lanceur du récepteur sur Mac. |

Le $N crée en mémoire les exemples `croix`, `x`, `triangle` et `carre`.
Les variantes sont calculées à l'ajout ou au chargement du modèle.

## Lancer le sketch

Environnement vérifié : Processing 4.3.3, mode Java, Java 17.0.8 ARM64 fourni
avec Processing sur Mac Apple Silicon. Aucune bibliothèque supplémentaire à installer.

1. Ouvrir `OneDollarIvy.pde` dans Processing et sélectionner le mode Java.
2. Fermer toute ancienne fenêtre du sketch avant d'appuyer sur Exécuter.
3. Vérifier dans la console le chemin du sketch et le chargement des modèles.

Pour compiler en ligne de commande sur ce Mac, depuis `TP_IHM` :

```sh
"/Applications/Processing.app/Contents/PlugIns/jdk-17.0.8+7/Contents/Home/bin/java" \
  -cp "/Applications/Processing.app/Contents/Java/*:/Applications/Processing.app/Contents/Java/modes/java/mode/*" \
  processing.mode.java.Commander \
  --sketch="$PWD/OneDollarIvy" \
  --output="$(mktemp -d)/build" --build
```

Remplacer `--build` par `--run` pour lancer. Le dossier de sortie doit être neuf.
Sur Windows, ouvrir également le sketch en mode Java dans Processing ;
la validation Windows reste à effectuer.

## Commandes clavier

Les lettres fonctionnent en minuscules ou majuscules.

| Touche | Action |
| --- | --- |
| R | Reconnaissance $1 : dessiner en un seul trait, relâcher pour reconnaître. |
| L | Apprentissage $1 : dessiner un trait, puis donner un nom ; retour R. |
| N | Reconnaissance $N : dessiner un à quatre traits indépendants. |
| M | Apprentissage $N : dessiner, valider avec Entrée, puis donner un nom ; retour N. |
| Entrée en N | Terminer le geste, reconnaître et envoyer un seul résultat Ivy s'il est reconnu. |
| Échap en N/M | Annuler l'acquisition et revenir en N sans fermer l'application. |
| E | Sauvegarder explicitement les modèles du contexte courant. |
| I | Recharger les modèles du contexte courant depuis le disque. |
| T | Afficher les modèles $1 et $N ; flèches pour changer de page. |
| H | Afficher l'aide. |
| Espace dans T/H | Revenir en N/M si l'on venait de ce contexte, sinon en R. |

E/I utilisent le JSON $N en N/M et dans T/H ouverts depuis N/M.
Dans les autres contextes, ils utilisent les fichiers `.dat` du $1.
Passer explicitement en N avant E pour sauvegarder H et N.

En multitracé, chaque relâchement termine uniquement le trait courant.
Un trait de longueur cumulée inférieure à 5 pixels est éliminé au relâchement.
Les traits ne sont jamais reliés graphiquement. Après validation, le premier
appui du geste suivant vide l'acquisition précédente.

L'apprentissage $N refuse les noms vides, l'annulation et les noms déjà utilisés
(sans distinction de casse). Les noms des deux dictionnaires sont indépendants.
Pour le $1, utiliser des noms nouveaux : réutiliser un nom peut remplacer son
fichier lors de l'export ; ne pas réutiliser circle, triangle, m ou w.

**E est indispensable avant de fermer.** I remplace les modèles en mémoire par
ceux du disque : un apprentissage non sauvegardé sera perdu. Un import en erreur
conserve le dictionnaire courant. Le JSON $N est remplacé atomiquement après
validation ; les modèles intégrés ne sont pas écrits dans ce fichier.

## Ivy et récepteur

Adresse commune du sketch et du récepteur : `239.255.0.1:2010` (multicast).
Sur ce Mac, la découverte UDP sur `127.255.255.255:2010` n'a pas fonctionné ;
la découverte et les échanges multicast ont été vérifiés sans modifier le pare-feu.

Depuis le dossier `TP_IHM`, dans un Terminal :

```sh
./ivy-test/recevoir.command
```

On peut aussi double-cliquer sur `ivy-test/recevoir.command`. Ctrl+C arrête le
récepteur. Il affiche l'identité de l'agent et les messages effectivement reçus.
Ne garder qu'un sketch et un récepteur actifs pour la démonstration.
Deux notifications CONNECTE peuvent correspondre à deux instances ou à une
reconnexion ; compter les lignes RECU pour vérifier les émissions.

Avec Java 11 ou supérieur déjà installé, commande équivalente depuis `TP_IHM` :

```sh
java -cp "OneDollarIvy/code/ivy-java-1.2.18.jar" ivy-test/IvyReceiver.java
```

Sous Windows (commande non testée ici) :

```bat
java -cp "OneDollarIvy\code\ivy-java-1.2.18.jar" ivy-test\IvyReceiver.java
```

Formats des messages (exemples) :

```text
OneDollarIvy Template=circle Confidence=0.92
NDollarIvy Template=lettre_h Confidence=0.82 Strokes=3
```

Le score utilise toujours un point décimal sur le bus. Le champ Template est
encodé en UTF-8 avec échappement pour les caractères spéciaux (`%20` pour un
espace, `%3D` pour `=`). Les noms simples comme `lettre_h` restent identiques.
Un destinataire doit décoder ce champ s'il souhaite restituer un nom spécial.

En $N : aucun message pendant l'apprentissage, l'annulation ou pour NONE.
Répéter Entrée après validation ne renvoie pas le résultat. Le $1 conserve son
comportement historique et peut transmettre NONE. L'absence de récepteur
n'empêche pas la reconnaissance locale. Le nombre de destinataires affiché
par l'émetteur ne remplace pas une vérification dans le récepteur.

## Limites connues

- Le $N accepte un à quatre traits sans exiger le même nombre que le modèle.
  `StrokeExamples.pde` ajoute des articulations géométriques aux noms existants
  et deux exemples de rejet NONE (Z/étoile). Il gère les permutations et inversions de sens,
  avec une rotation bornée. Le seuil applicatif reste strictement supérieur à 0,70.
- Un geste arbitraire peut ressembler à un modèle et être accepté ; le score
  n'est pas une probabilité ni une garantie de reconnaissance.
- Le filtre de 5 pixels concerne le multitracé. Le $1 conserve ses calculs
  historiques et leur sensibilité aux traces dégénérées (lignes, clics immobiles).
  Son centroïde et sa boîte englobante ignorent le premier point, et ses
  constantes angulaires historiques n'ont pas été réécrites.
- Dans le $1 d'origine, `DeleteUserTemplates()` et certaines déclarations
  historiques sont inutilisées. Elles sont conservées pour respecter le code
  du professeur ; cette méthode n'est appelée par aucune commande.
- Sauvegarde manuelle avec E, sans fusion de fichiers ni gestion de plusieurs
  instances : deux fenêtres peuvent avoir des dictionnaires différents.
- Le lanceur `.command` est destiné au Mac. Le fonctionnement Windows et les
  échanges entre plusieurs ordinateurs n'ont pas été validés ici.
- Échap est intercepté pour annuler seulement en N/M ; ailleurs Processing
  conserve son comportement de fermeture habituel.

Les commentaires et crédits du professeur sont conservés dans les fichiers PDE.
