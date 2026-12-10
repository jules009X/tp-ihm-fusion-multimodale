"""Tests courts : texte et découpage audio synthétique, sans réseau ni micro."""
import unittest
import numpy as np
from audio import Segmenter, Microphone, load_config
from semantics import parse


CASES = [
    ("Créer un cercle rouge ici.", "CREATE CIRCLE RED HERE"),
    ("Dessine-moi un triangle bleu.", "CREATE TRIANGLE BLUE"),
    ("Je voudrais un carré de couleur verte ici.", "CREATE RECTANGLE GREEN HERE"),
    ("Fais-moi un cercle de la même couleur.", "CREATE CIRCLE THIS_COLOR"),
    ("Déplace cet objet ici.", "MOVE THIS_OBJECT HERE"),
    ("Bouge cette forme là.", "MOVE THIS_OBJECT HERE"),
    ("Déplace ce rectangle de couleur rouge ici.", "MOVE RECTANGLE RED HERE"),
    ("Créer.", "CREATE"), ("Ici.", "HERE"), ("Vert.", "GREEN"),
    ("Annuler.", "CANCEL"), ("Laisse tomber.", "CANCEL"),
    ("Ne crée pas de cercle.", ""),
    ("Une phrase sans rapport avec le projet.", ""),
    ("Crée un cercle et déplace cet objet.", ""),
    ("S'il vous plaît, ajoute un rond de couleur bleue ici, merci.", "CREATE CIRCLE BLUE HERE"),
    ("JE VEUX UN OBJET", "CREATE"),
    ("Je voudrais déplacer cet objet à cet endroit.", "MOVE THIS_OBJECT HERE"),
    ("Créer la forme.", ""),  # 'la' est un article et 'forme' seule reste hors grammaire.
    ("Crée le rectangle de couleur verte.", "CREATE RECTANGLE GREEN"),
    ("Crée un losange ici de couleur identique.", "CREATE DIAMOND HERE THIS_COLOR"),
    ("Crée un carré de cette couleur ici.", "CREATE RECTANGLE THIS_COLOR HERE"),
    ("Dessiner un triangle là.", "CREATE TRIANGLE HERE"),
    ("Confirme.", "VALIDATE"), ("Valider.", "VALIDATE"),
    ("Non, crée un cercle.", ""), ("N'ajoute aucun cercle.", ""),
    ("Déplace cet objet mais ne crée rien.", ""),
    ("Crée un cercle bleu rouge.", ""),
    ("Crée un cercle ou un triangle.", ""),
    ("Annule et crée un carré.", ""),
    ("Je parle de créer un cercle demain.", ""),
    ("Vers.", ""), ("De couleur vers.", ""),
    ("Crée un cercle jaune.", ""), ("Supprime cet objet.", "DELETE THIS_OBJECT"),
    ("Crée un cercle ici ici.", ""), ("Bonjour merci.", ""),
    ("", ""), ("Crée un cercle 2.", ""),
    ("Bouge cette forme la.", "MOVE THIS_OBJECT HERE"),
    ("La", "HERE"), ("La\u0300", "HERE"),
    ("Tu peux créer un cercle rouge, merci beaucoup.", "CREATE CIRCLE RED"),
]


class SpeechLabTests(unittest.TestCase):
    def test_examples_displayed_in_help(self):
        for text,expected in [
            ('Crée un losange vert',['CREATE','DIAMOND','GREEN']),
            ('Créer bleu',['CREATE','BLUE']),
            ('Déplace cet objet ici',['MOVE','THIS_OBJECT','HERE']),
            ('Efface le carré bleu',['DELETE','RECTANGLE','BLUE'])]:
            self.assertEqual(parse(text).concepts,expected)

    def test_targeted_deletion(self):
        for text,expected in [
            ('Efface le bleu',['DELETE','BLUE']),
            ('Effacer le losange',['DELETE','DIAMOND']),
            ('Supprime le carré bleu',['DELETE','RECTANGLE','BLUE']),
            ('Efface cet objet ici',['DELETE','THIS_OBJECT','HERE'])]:
            self.assertEqual(parse(text).concepts,expected)
        for text in ['Ne supprime pas le carré bleu','Efface le carré jaune','Efface ou crée le cercle','Efface tout','Le bleu']:
            meaning=parse(text)
            if text=='Le bleu':self.assertNotIn('DELETE',meaning.concepts)
            else:self.assertFalse(meaning.concepts,text)

    def test_observed_cre_only_in_creation_context(self):
        self.assertEqual(parse('Cré bleu.').concepts,['CREATE','BLUE'])
        self.assertEqual(parse('Cré un losange vert').concepts,['CREATE','DIAMOND','GREEN'])
        for text in ['cré','cre demain','je parle de cre bleu','cre bleu déplacer','ne cre pas bleu']:
            self.assertFalse(parse(text).concepts, text)

    def test_ambiguous_audio_requests_clarification_without_command(self):
        from app import SpeechLab
        from types import SimpleNamespace
        sent = []
        application = SpeechLab.__new__(SpeechLab)
        application.bridge = SimpleNamespace(ready=True, send=sent.append)
        application.np = 0
        application.log = lambda text: None
        for field in ['concepts', 'refusal', 'message']:
            setattr(application, field, SimpleNamespace(set=lambda text: None))
        application.show_meaning('Crée un cercle ou un losange vert ici', 'AUDIO', result={'metrics': []})
        self.assertIn('sra5 Event=Speech_Rejected Kind=AMBIGUOUS', sent)
        self.assertFalse(any(message.startswith('sra5 Parsed=') for message in sent))
        sent.clear()
        application.show_meaning('Créer un losange vert ici', 'TEXTE')
        self.assertEqual(sent, [])

    def test_four_shapes_and_three_colours(self):
        for word, shape in [("carré", "RECTANGLE"), ("rectangle", "RECTANGLE"), ("cercle", "CIRCLE"), ("triangle", "TRIANGLE"), ("losange", "DIAMOND")]:
            for colour, concept in [("rouge", "RED"), ("vert", "GREEN"), ("bleu", "BLUE")]:
                self.assertEqual(parse(f"Crée un {word} {colour} ici").concepts, ["CREATE", shape, concept, "HERE"])
        self.assertEqual(parse("Créer une losange verte ici").concepts, ["CREATE", "DIAMOND", "GREEN", "HERE"])
        self.assertFalse(parse("Crée un cercle ou un losange vert ici").concepts)

    def test_quality_policy(self):
        from bridge import audio_message
        good = {"metrics": [{"avg_logprob": -.3, "no_speech_prob": .02, "compression_ratio": .8}]}
        self.assertIn("Confidence=NA", audio_message(["HERE"], good, 1))
        self.assertIsNone(audio_message(["HERE"], {"metrics": []}, 2))
        for key, value in [("avg_logprob", -2), ("no_speech_prob", .9), ("compression_ratio", 3), ("avg_logprob", float('nan'))]:
            bad = {"metrics": [dict(good["metrics"][0], **{key: value})]}
            self.assertIsNone(audio_message(["HERE"], bad, 3))

    def test_tts_waits_for_current_phrase_and_decode(self):
        mic = Microphone(load_config(), lambda clip: None, lambda status: None)
        before = mic.generation
        mic.segmenter.feed(np.full(480, .05, dtype=np.float32), 1.)
        self.assertFalse(mic.stop(only_if_idle=True))
        self.assertEqual(mic.generation, before)
        mic.segmenter.reset()
        self.assertFalse(mic.stop(only_if_idle=True, pending={"phrase_en_decodage"}))
        self.assertTrue(mic.stop(only_if_idle=True, pending=set()))

    def test_text_cases(self):
        for text, expected in CASES:
            with self.subTest(text=text):
                result = parse(text)
                self.assertEqual(" ".join(result.concepts), expected)
                self.assertEqual(bool(result.refusal), not bool(expected))

    def test_silence_and_short_command(self):
        config = load_config()
        gate = Segmenter(config)
        silence = np.zeros(480, dtype=np.float32)
        # Signal synthétique : teste le découpage uniquement, pas la reconnaissance.
        voice = (0.05 * np.sin(np.arange(480) * 0.1)).astype(np.float32)
        now = 0
        clips = []
        for block in [silence] * 100 + [voice] * 5 + [silence] * 50:
            now += .03
            clip = gate.feed(block, now)
            if clip:
                clips.append(clip)
        self.assertEqual(len(clips), 1)
        self.assertLessEqual(len(clips[0].samples) / 16000, 1.3)
        self.assertAlmostEqual(clips[0].speech_end, 3.15)

    def test_pause_between_words_and_distinct_phrases(self):
        gate = Segmenter(load_config())
        voice = np.full(480, .05, dtype=np.float32)
        silence = np.zeros(480, dtype=np.float32)
        now, clips = 0, []
        blocks = ([voice] * 8 + [silence] * 10 + [voice] * 8 + [silence] * 30 +
                  [voice] * 5 + [silence] * 30)
        for block in blocks:
            now += .03
            clip = gate.feed(block, now)
            if clip:
                clips.append(clip)
        self.assertEqual(len(clips), 2)
        self.assertNotEqual(clips[0].id, clips[1].id)

    def test_pause_invalidates_capture(self):
        mic = Microphone(load_config(), lambda clip: None, lambda status: None)
        before = mic.generation
        mic.segmenter.feed(np.full(480, .05, dtype=np.float32), 1.0)
        mic.stop()
        self.assertGreater(mic.generation, before)
        self.assertEqual(mic.segmenter.parts, [])
        self.assertIsNone(mic.stream)


if __name__ == "__main__":
    unittest.main(verbosity=2)
