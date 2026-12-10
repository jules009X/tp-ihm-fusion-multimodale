import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;

// Reponses simulees : aucun ppilot5 et aucun son ne sont lances par ces controles.
public class ControleTP6 extends TP6 {
  final ArrayList<String> messages = new ArrayList<>();
  @Override public void envoyer(String texte) { messages.add(texte); }
  static void verifier(boolean condition, String nom) {
    if (!condition) throw new AssertionError(nom);
  }
  Lecteur moteur(String html) throws Exception {
    messages.clear();
    Lecteur l = new Lecteur(new DocumentTexte(html));
    l.pretVoix = true;
    return l;
  }
  void braille(Lecteur l) {
    l.recevoir("Braille_display", "Braille_display Characters_displayed=" + l.courant().code().length(), 10);
  }
  void controles(Path document) throws Exception {
    DocumentTexte d = new DocumentTexte(Files.readString(document));
    verifier(d.passages.size() > 10, "Document professeur charge");
    verifier(d.passages.stream().anyMatch(p -> p.titre == 1), "Titre HTML");
    verifier(d.passages.stream().anyMatch(p -> p.gras), "Gras HTML");
    verifier(d.passages.stream().anyMatch(p -> p.italique), "Italique HTML");
    verifier(d.passages.stream().anyMatch(p -> p.souligne), "Souligne HTML");
    verifier(d.passages.stream().anyMatch(p -> p.liste), "Liste HTML");
    verifier(d.passages.stream().allMatch(p -> p.code().length() <= 10), "Limite braille");
    DocumentTexte imbrique = new DocumentTexte("<p>A <b>gras <i>double</i> gras</b> normal</p>");
    verifier(imbrique.passages.stream().anyMatch(p -> p.texte.equals("double") && p.gras && p.italique), "Attributs imbriques");
    verifier(!imbrique.passages.get(imbrique.passages.size()-1).gras, "Fin du gras");
    System.out.println("OK Analyse HTML et document professeur : " + d.passages.size() + " passages");

    Lecteur l = moteur("<p>Bonjour</p>");
    l.pretVoix = false;l.lire(0);
    verifier(l.etat == EtatLecture.PRET && messages.isEmpty(), "Sans ppilot5, pas de fausse lecture");
    System.out.println("OK Absence de ppilot5");

    l = moteur("<p><b>Bonjour</b></p>");l.lire(0);
    verifier(messages.size()==1 && messages.get(0).equals("Braille_display Text=G"), "Braille avant voix");
    l.recevoir("inconnu", "Braille_display Characters_displayed=1", 1);
    verifier(messages.size()==1, "Autre agent ignore");
    braille(l);verifier(messages.get(1).equals("ppilot5 Say=Gras. Bonjour"), "Concurrent avec attributs");
    l.recevoir("ppilot5", "ppilot5 Answer=Finished", 20);
    verifier(l.etat == EtatLecture.FIN && l.index == 1, "Fin du passage");
    l.recevoir("ppilot5", "ppilot5 Answer=Finished", 21);
    verifier(l.index==1, "Fin dupliquee ignoree");
    System.out.println("OK Mode concurrent, synchronisation et fin");

    l=moteur("<p><b>Bonjour</b></p>");l.mode=ModeLecture.SYNERGIQUE;l.lire(0);braille(l);
    verifier(messages.get(1).equals("ppilot5 Say=Bonjour"), "Synergie : texte seul en voix");
    System.out.println("OK Mode synergique");

    l=moteur("<p>Un</p><p><b>Deux</b></p>");l.lire(0);braille(l);l.pause();
    verifier(messages.get(messages.size()-1).equals("ppilot5 Command=Pause"), "Pause officielle");
    l.recevoir("ppilot5", "ppilot5 Answer=Finished", 30);
    verifier(l.etat==EtatLecture.PAUSE && l.index==1 && l.attendBraille, "Fin pendant pause prepare prochain braille");
    int n=messages.size();braille(l);verifier(messages.size()==n, "Pas de parole pendant pause");
    l.lire(40);verifier(messages.get(messages.size()-1).equals("ppilot5 Say=Gras. Deux"), "Reprise avec attributs corrects");
    l.pause();l.lire(50);
    verifier(messages.get(messages.size()-1).equals("ppilot5 Command=Resume"), "Reprise officielle");
    System.out.println("OK Pause/reprise, y compris fin pendant pause");

    l=moteur("<p>Un</p>");l.lire(0);l.pause();braille(l);
    verifier(messages.size()==1, "Pause avant confirmation braille");
    l.lire(40);verifier(messages.size()==2, "Reprise avant premiere parole");
    l.retour(50);verifier(l.etat==EtatLecture.ARRET, "Attend arret officiel");
    l.recevoir("ppilot5", "ppilot5 Answer=Finished", 55);
    verifier(l.etat==EtatLecture.ARRET, "Fin tardive ignoree pendant arret");
    l.recevoir("ppilot5", "ppilot5 Answer=Stopped", 60);
    verifier(l.etat==EtatLecture.PRET && l.index==0, "Retour au debut apres Stopped");
    System.out.println("OK Retour au debut et fin tardive");

    l=moteur("<p>Un</p>");l.lire(0);l.tick(3001);
    verifier(l.etat==EtatLecture.ERREUR, "Agent muet signale");
    l=moteur("<p>Un</p>");l.lire(0);braille(l);l.choisir(ModeLecture.SYNERGIQUE, 20);
    verifier(l.mode==ModeLecture.SYNERGIQUE && l.etat==EtatLecture.ARRET, "Changement de mode arrete la voix");
    System.out.println("OK Delais et changement de mode");
    System.out.println("7 groupes de controles reussis. Reponses simulees, audio officiel NON TESTE.");
  }
  public static void main(String[] args) {
    try { new ControleTP6().controles(Path.of(args[0])); }
    catch (Exception e) { throw new RuntimeException(e); }
  }
}
