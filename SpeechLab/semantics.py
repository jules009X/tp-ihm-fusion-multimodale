"""Grammaire française du banc : aucun audio, aucune connexion Ivy."""
import re
import unicodedata
from dataclasses import dataclass


@dataclass
class Meaning:
    concepts: list[str]
    refusal: str = ""


# Expressions longues en premier. None signifie une formule de politesse.
PHRASES = [
    ("de la meme couleur", "THIS_COLOR"),
    ("de couleur identique", "THIS_COLOR"),
    ("de cette couleur", "THIS_COLOR"),
    ("a cet endroit", "HERE"),
    ("cet objet", "THIS_OBJECT"), ("cette forme", "THIS_OBJECT"),
    ("laisse tomber", "CANCEL"),
    ("est ce que tu peux", None), ("s il vous plait", None),
    ("s il te plait", None), ("pouvez vous", None),
    ("pourriez vous", None), ("peux tu", None), ("pourrais tu", None),
    ("tu peux", None), ("vous pouvez", None), ("merci beaucoup", None),
    ("fais moi", "CREATE"), ("faites moi", "CREATE"),
    ("dessine moi", "CREATE"), ("dessinez moi", "CREATE"),
    ("ajoute moi", "CREATE"), ("cree moi", "CREATE"),
    ("je voudrais", "WANT"), ("je veux", "WANT"),
]
WORDS = {
    **dict.fromkeys(["creer", "cree", "creez", "dessiner", "dessine", "dessinez",
                     "ajouter", "ajoute", "ajoutez"], "CREATE"),
    **dict.fromkeys(["deplacer", "deplace", "deplacez", "bouger", "bouge", "bougez"], "MOVE"),
    **dict.fromkeys(["effacer", "efface", "effacez", "supprimer", "supprime", "supprimez"], "DELETE"),
    "rectangle": "RECTANGLE", "carre": "RECTANGLE", "triangle": "TRIANGLE",
    "cercle": "CIRCLE", "rond": "CIRCLE", "losange": "DIAMOND",
    "rouge": "RED", "vert": "GREEN", "verte": "GREEN", "bleu": "BLUE", "bleue": "BLUE",
    "ici": "HERE",
    **dict.fromkeys(["valider", "valide", "validez", "confirmer", "confirme", "confirmez"], "VALIDATE"),
    **dict.fromkeys(["annuler", "annule", "annulez"], "CANCEL"),
}
ARTICLES = {"un", "une", "le", "les", "l", "ce", "cet", "cette", "de", "du", "couleur", "objet"}
NEGATION = {"ne", "n", "pas", "non", "jamais", "aucun", "aucune", "sans", "ni", "plus"}
ACTIONS = {"CREATE", "MOVE", "DELETE", "VALIDATE", "CANCEL"}
SHAPES = {"RECTANGLE", "TRIANGLE", "CIRCLE", "DIAMOND"}
COLORS = {"RED", "GREEN", "BLUE", "THIS_COLOR"}


def parse(text: str) -> Meaning:
    # Garder la distinction entre « là » (HERE) et l'article « la ».
    text = re.sub(r"\blà\b", " ici ", unicodedata.normalize("NFC", text).lower())
    text = "".join(c for c in unicodedata.normalize("NFD", text) if not unicodedata.combining(c))
    words = re.findall(r"[^\W_]+", text)
    if NEGATION.intersection(words):
        return Meaning([], "Négation : aucune commande interprétée.")
    # Variante effectivement observee dans Whisper : « Cré bleu. ».
    # Seulement en tete d'une commande avec un argument du domaine ; « cre »
    # seul ou dans une conversation ne devient jamais une intention de creation.
    if words and words[0] == "cre" and any(WORDS.get(w) in SHAPES | COLORS for w in words[1:]):
        words[0] = "cree"
    result, unknown = [], []
    i = 0
    while i < len(words):
        matched = False
        for phrase, concept in PHRASES:
            pattern = phrase.split()
            if words[i:i + len(pattern)] == pattern:
                if concept:
                    result.append(concept)
                i += len(pattern)
                matched = True
                break
        if matched:
            continue
        word = words[i]
        # L'article « la » ne doit jamais annoncer une destination.
        if word == "la" and i == len(words) - 1 and (len(words) == 1 or
                (result and result[-1] in SHAPES | COLORS | {"THIS_OBJECT"})):
            result.append("HERE")
        elif word in {"la", "bonjour", "merci"} or word in ARTICLES:
            pass
        elif word in WORDS:
            result.append(WORDS[word])
        else:
            unknown.append(word)
        i += 1
    explicit = any(x in ACTIONS for x in result)
    result = [x for x in result if x != "WANT"] if explicit else ["CREATE" if x == "WANT" else x for x in result]
    if sum(x in ACTIONS for x in result) > 1:
        return Meaning([], "Plusieurs actions : commande contradictoire ou ambiguë.")
    if sum(x in SHAPES for x in result) > 1 or sum(x in COLORS for x in result) > 1:
        return Meaning([], "Plusieurs formes ou couleurs : précisez une seule commande.")
    if any(x in {"VALIDATE", "CANCEL"} for x in result) and len(result) > 1:
        return Meaning([], "Validation ou annulation mélangée à une autre commande.")
    if result.count("HERE") > 1 or result.count("THIS_OBJECT") > 1:
        return Meaning([], "Désignation répétée : commande ambiguë.")
    if unknown:
        return Meaning([], "Mots hors grammaire : " + ", ".join(unknown))
    if not result:
        return Meaning([], "Aucun concept reconnu.")
    return Meaning(result)


def preview(concepts: list[str], np: int) -> str:
    if not concepts:
        return "Aucun message proposé."
    return f"sra5 Parsed='{' '.join(concepts)}' Confidence=<A_DEFINIR> NP={np} Num_A=0"
