# TP6 — Lecture multimodale

Prototype Processing Java du TP de fission multimodale. Ce module est indépendant de la palette des TP3–5.

Le document `data/Toulouse.html` est découpé en passages selon ses attributs HTML : titres, gras, italique, souligné et éléments de liste.

- **Concurrent** : la voix annonce les attributs lorsqu'ils changent, puis lit le texte ; les attributs sont aussi affichés en braille.
- **Synergique** : la voix lit le texte ; le braille transmet les attributs.

Le moteur attend la confirmation de l'affichage braille, envoie un passage à ppilot5, puis attend `ppilot5 Answer=Finished` avant d'avancer. Il utilise les commandes officielles `Pause`, `Resume` et `Stop` pour suspendre, reprendre et revenir au début. Les contrôles sont aussi accessibles au clavier : Espace, Début, 1 et 2.

## Agent vocal obligatoire

Le projet utilise **l'exécutable ppilot5 v3.3 officiel**, sans remplacement. Il nécessite Windows, .NET Framework 4.6.1 ou une version 4.x compatible et un moteur SAPI5, de préférence une voix française. La hauteur de voix n'est pas utilisée : le README de l'archive indique que son réglage ne fonctionne pas.

Sous Windows, lancer `TP6/lancer.bat`. Il prépare Processing/Java, compile le sketch et lance ppilot5 et le lecteur. Un ppilot5 déjà ouvert est signalé, sans le fermer. Le paramètre facultatif `--voice "nom exact de la voix SAPI5"` sélectionne une voix. La fermeture du lecteur arrête les processus que ce lanceur a créés.

**Mac et Linux : ppilot5 ne s'exécute pas nativement.** Les lanceurs refusent donc une lecture locale et expliquent cette limite. La compilation seule reste possible :

```sh
./TP6/lancer.command --build-only   # Mac
sh TP6/lancer.sh --build-only      # Linux
```

Si un vrai ppilot5 tourne sur une machine Windows, le lecteur peut le rejoindre avec `--external-voice --bus ADRESSE:PORT`. Le bus par défaut est `239.255.0.2:2010`, séparé de celui de la palette. Exemple côté Windows :

```bat
TP6\tools\ppilot5\ppilot5.exe -b 239.255.0.2:2010 -r ppilot5
```

Puis sur Mac : `./TP6/lancer.command --external-voice`. Cette configuration exige un réseau permettant Ivy (découverte UDP multicast et connexions TCP entre agents), les pare-feu adaptés et éventuellement une VM en réseau ponté. Elle n'a pas été validée sur deux machines. Un agent vocal lancé séparément reste sous le contrôle de l'utilisateur.

## Fichiers

| Fichier | Rôle |
| --- | --- |
| `TP6.pde` | Fenêtre, contrôles et réception des événements |
| `Document.pde` | Analyse HTML et attributs de chaque passage |
| `Lecteur.pde` | États et coordination voix/braille |
| `IvyAgent.pde` | Connexion et messages Ivy |
| `BrailleDisplay.pde` | Adaptation intégrée du simulateur du professeur, dix caractères |
| `reference/Braille_display_original.pde` | Source originale conservée |
| `tools/ppilot5/` | Exécutable, DLL et documentation officiels non modifiés |
| `lancer.py` | Compilation, verrou d'instance, lancement et journaux horodatés |

La dernière adresse des journaux est dans `.runtime/tp6-dernier-journal.txt`. Ils restent locaux. `tests/ControleTP6.java` vérifie le moteur avec des réponses simulées ; il ne valide ni SAPI5, ni le son, ni l'exécution de ppilot5.

## Vérifications exécutées

- Compilation du sketch Processing réussie sur Mac avec Processing 4.3.3 / Java 17.
- Sept groupes de contrôles du document et du moteur réussis avec réponses simulées : analyse HTML, absence de ppilot5, modes concurrent et synergique, pause/reprise, retour au début, délais et changement de mode.
- Ces contrôles ne valident ni la communication avec le véritable exécutable ppilot5, ni SAPI5, ni le son. Aucune lecture officielle n'a été exécutée sur ce Mac.

## Validation restante

Sur Windows : vérifier la connexion ppilot5, les accents et la voix française ; écouter les deux modes ; tester pause/reprise pendant un passage, retour au début, changement de mode, fin de lecture, fermeture puis relance sans doublon. Confirmer l'affichage braille pendant la lecture. Le retour `Answer=Stopped` est documenté en ligne et présent parmi les chaînes de l'exécutable, mais son fonctionnement réel reste à vérifier.

Le prototype n'est pas encore validé fonctionnellement avec ppilot5. Sans Windows, aucune restitution vocale officielle n'a été exécutée. Le simulateur est visuel ; il ne remplace pas une plage braille matérielle. L'interface n'a pas encore fait l'objet d'une validation d'accessibilité avec une personne non voyante.

## Références et crédits

- [Énoncé TP6 — Philippe Truillet](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/lab6_multimodalite.md)
- [ppilot5 v3.3 officiel](https://github.com/truillet/ivy/blob/master/agents/ppilot5_3.3.zip) et [protocole](https://github.com/truillet/ivy/blob/master/agents/doc_ppilot5.md)
- [Simulateur Braille_display original](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/Code/Braille_display.zip)
- [Document Toulouse.html](https://github.com/truillet/upssitech/blob/master/SRI/5A/IHM/TP/Code/Toulouse.html)

Les outils et ressources du professeur conservent leurs crédits d'origine. Le code de coordination est celui du projet étudiant.
