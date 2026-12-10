/* TP6 IHM - Fission multimodale : texte vocal et attributs braille.
 * Exemple Toulouse.html et simulateur braille : Philippe Truillet.
 * Mode concurrent : attributs annoncés + braille ; mode synergique : texte vocal + attributs braille.
 */
DocumentTexte document;
Lecteur lecteur;
BrailleDisplay braille;
PFont normal,titre;
String probleme="";
void settings(){size(1060,760);}
void setup(){
  surface.setTitle("TP6 - Lecture multimodale");surface.setResizable(true);
  ((processing.awt.PSurfaceAWT.SmoothCanvas)surface.getNative()).getFrame().setMinimumSize(new java.awt.Dimension(900,760));
  normal=createFont("SansSerif",17);titre=createFont("SansSerif.bold",22);
  try{
    String path=System.getProperty("tp6.document",dataPath("Toulouse.html"));
    document=new DocumentTexte(join(loadStrings(path),"\n"));
    ouvrirBus();braille=new BrailleDisplay();lecteur=new Lecteur(document);
    println("DOCUMENT Passages="+document.passages.size());
  }catch(Exception e){probleme="Impossible d’ouvrir le document ou les agents : "+e.getMessage();println(e);}
}
void draw(){
  background(249,250,252);textFont(titre);fill(22,50,74);text("Lire le texte et sa mise en forme",28,38);
  textFont(normal,15);fill(70);text("TP6 - voix et plage braille simulée",28,65);
  if(lecteur==null){text(probleme,28,110,width-56,160);return;}
  Evenement e;while((e=boite.poll())!=null){println("RECU "+e.agent+" "+e.texte);lecteur.recevoir(e.agent,e.texte,millis());}
  lecteur.pretVoix=!bus.getIvyClientsByName("ppilot5").isEmpty();lecteur.tick(millis());
  bouton("Concurrent",28,87,180,lecteur.mode==ModeLecture.CONCURRENT);
  bouton("Synergique",220,87,180,lecteur.mode==ModeLecture.SYNERGIQUE);
  fill(30);textFont(normal,14);text(lecteur.mode==ModeLecture.CONCURRENT?"Les attributs sont annoncés et affichés en braille.":"La voix lit le texte ; le braille transmet ses attributs.",28,153,width-56,40);
  textFont(titre,18);fill(22,50,74);text("Passage "+Math.min(lecteur.index+1,document.passages.size())+" / "+document.passages.size(),28,202);
  fill(255);stroke(215,225,233);rect(28,220,width-56,176,8);noStroke();
  Passage p=lecteur.courant();
  if(p!=null){textFont(normal,p.titre==1?25:p.titre>1?22:18);fill(25);text(p.texte,45,240,width-90,108);textFont(normal,14);fill(85);text(p.attributs(),45,373);}
  else{fill(30);textFont(normal,18);text("Fin du document.",45,260);}
  textFont(titre,18);fill(22,50,74);text("Plage braille simulée",28,431);
  if(braille!=null)braille.afficher(28,447,width-56);
  textFont(normal,12);fill(75);text("H1/H2 : titre | G : gras | I : italique | S : souligné | L : liste | TXT : texte normal",28,585);
  fill(25);textFont(normal,15);text(lecteur.message,28,height-139,width-56,42);
  bouton(lecteur.etat==EtatLecture.PAUSE?"Reprendre":"Lire",28,height-85,150,lecteur.etat==EtatLecture.LECTURE);
  bouton("Pause",192,height-85,150,lecteur.etat==EtatLecture.PAUSE);
  bouton("Retour au début",356,height-85,190,false);
  textFont(normal,12);fill(90);text(lecteur.pretVoix?"ppilot5 connecté":"ppilot5 Windows requis",width-290,height-57);
  text("Espace : lecture/pause | Début : retour | 1/2 : choisir le mode",28,height-15);
}
void bouton(String texte,float x,float y,float w,boolean actif){
  fill(actif?color(27,104,155):color(225,234,242));rect(x,y,w,43,7);fill(actif?255:color(22,50,74));
  textFont(normal,15);textAlign(CENTER,CENTER);text(texte,x+w/2,y+21);textAlign(LEFT,BASELINE);
}
boolean dans(float x,float y,float w){return mouseX>=x&&mouseX<x+w&&mouseY>=y&&mouseY<y+43;}
void mousePressed(){
  if(lecteur==null)return;
  println("USER CLICK X="+mouseX+" Y="+mouseY);
  if(dans(28,87,180))lecteur.choisir(ModeLecture.CONCURRENT,millis());
  else if(dans(220,87,180))lecteur.choisir(ModeLecture.SYNERGIQUE,millis());
  else if(dans(28,height-85,150))lecteur.lire(millis());
  else if(dans(192,height-85,150))lecteur.pause();
  else if(dans(356,height-85,190))lecteur.retour(millis());
}
void keyPressed(){
  if(key==ESC){key=0;return;}
  if(lecteur==null)return;
  if(key==' '){if(lecteur.etat==EtatLecture.LECTURE)lecteur.pause();else lecteur.lire(millis());}
  if(key==CODED&&keyCode==java.awt.event.KeyEvent.VK_HOME)lecteur.retour(millis());
  if(key=='1')lecteur.choisir(ModeLecture.CONCURRENT,millis());
  if(key=='2')lecteur.choisir(ModeLecture.SYNERGIQUE,millis());
}
void exit(){
  envoyer("ppilot5 Command=Stop");if(braille!=null)braille.fermer();if(bus!=null)bus.stop();super.exit();
}
