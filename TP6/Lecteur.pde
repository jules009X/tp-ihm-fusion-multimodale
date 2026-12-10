enum EtatLecture { PRET, LECTURE, PAUSE, ARRET, FIN, ERREUR }
enum ModeLecture { CONCURRENT, SYNERGIQUE }

// Une seule demande vocale en cours. La fin de restitution fait avancer le curseur.
class Lecteur {
  DocumentTexte document;
  EtatLecture etat=EtatLecture.PRET;
  ModeLecture mode=ModeLecture.CONCURRENT;
  int index=0;
  boolean attendBraille=false,attendVoix=false,pretVoix=false;
  long limite=0;
  String message="Choisis un mode, puis clique sur Lire.",voix="",dernierStyle="";
  Lecteur(DocumentTexte doc){document=doc;}
  Passage courant(){return index<document.passages.size()?document.passages.get(index):null;}
  void lire(long now){
    if(document.passages.isEmpty()){message="Le document ne contient aucun texte.";return;}
    if(etat==EtatLecture.LECTURE||etat==EtatLecture.ARRET)return;
    if(etat==EtatLecture.FIN||etat==EtatLecture.ERREUR){index=0;dernierStyle="";}
    if(etat==EtatLecture.PAUSE){
      etat=EtatLecture.LECTURE;limite=now+(attendBraille?3000:120000);
      if(attendVoix)envoyer("ppilot5 Command=Resume");else if(!attendBraille)parler(now);
      message="Lecture en cours.";return;
    }
    if(!pretVoix){message="Lecture indisponible : connecte le ppilot5 officiel sur Windows.";return;}
    etat=EtatLecture.LECTURE;preparer(now);
  }
  void preparer(long now){
    if(courant()==null){etat=EtatLecture.FIN;message="Lecture terminée.";envoyer("Braille_display Text=");return;}
    attendBraille=true;attendVoix=false;limite=now+3000;
    message="Préparation du passage "+(index+1)+".";
    envoyer("Braille_display Text="+courant().code());
    println("PASSAGE Index="+index+" Mode="+mode+" Attributs="+courant().code()+" Texte="+courant().texte);
  }
  void parler(long now){
    Passage p=courant();if(p==null)return;
    voix=(mode==ModeLecture.CONCURRENT&&!p.code().equals(dernierStyle)?p.attributs()+". ":"")+p.texte;
    dernierStyle=p.code();attendVoix=true;limite=now+120000;
    envoyer("ppilot5 Say="+voix);message="Lecture en cours.";
  }
  void pause(){
    if(etat!=EtatLecture.LECTURE)return;
    etat=EtatLecture.PAUSE;message="En pause. Lire reprend à la même position.";
    if(attendVoix)envoyer("ppilot5 Command=Pause");
  }
  void retour(long now){
    if(etat==EtatLecture.ARRET)return;
    if(attendVoix){etat=EtatLecture.ARRET;message="Arrêt de la lecture…";limite=now+5000;envoyer("ppilot5 Command=Stop");}
    else reinitialiser();
  }
  void choisir(ModeLecture nouveau,long now){if(mode==nouveau)return;mode=nouveau;retour(now);}
  void reinitialiser(){
    etat=EtatLecture.PRET;index=0;attendVoix=attendBraille=false;dernierStyle="";voix="";
    message="Début du document. Clique sur Lire.";envoyer("Braille_display Text=");
  }
  void recevoir(String agent,String texte,long now){
    if(agent.equals("Braille_display")&&attendBraille&&courant()!=null&&texte.equals("Braille_display Characters_displayed="+courant().code().length())){
      attendBraille=false;if(etat==EtatLecture.LECTURE)parler(now);return;
    }
    if(!agent.equals("ppilot5")||!texte.startsWith("ppilot5 Answer="))return;
    String answer=texte.substring("ppilot5 Answer=".length());
    if(answer.equals("Stopped")&&etat==EtatLecture.ARRET){reinitialiser();return;}
    if(answer.startsWith("Error")){erreur("La synthèse vocale a signalé une erreur.");return;}
    if(answer.equals("Finished")&&attendVoix&&(etat==EtatLecture.LECTURE||etat==EtatLecture.PAUSE)){
      attendVoix=false;index++;
      if(index==document.passages.size()){etat=EtatLecture.FIN;message="Lecture terminée.";envoyer("Braille_display Text=");}
      else {preparer(now);if(etat==EtatLecture.PAUSE)message="En pause. Lire reprend à la même position.";}
    }
  }
  void erreur(String texte){
    etat=EtatLecture.ERREUR;attendVoix=attendBraille=false;message=texte;
    envoyer("ppilot5 Command=Stop");envoyer("Braille_display Text=");
  }
  void tick(long now){
    if((etat==EtatLecture.LECTURE||etat==EtatLecture.ARRET)&&now>limite)erreur("Un agent ne répond plus. Vérifie les journaux puis relance la lecture.");
  }
}
