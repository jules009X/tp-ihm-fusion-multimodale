/* Chaque bouton represente une parole reconnue ; aucune creation directe dans la palette. */
String[] labels={"Creer","Deplacer","Cercle","Rectangle / carre","Triangle","Losange","Rouge","Vert","Bleu","Ici","Cet objet / cette forme","De cette couleur","Valider","Annuler"};
String[] concepts={"CREATE","MOVE","CIRCLE","RECTANGLE","TRIANGLE","DIAMOND","RED","GREEN","BLUE","HERE","THIS_OBJECT","THIS_COLOR","VALIDATE","CANCEL"};
int np=0;
void setup() {
  size(450,455); surface.setTitle("VocalSimulator - parole simulee"); surface.setLocation(10,620);
  startIvy("VocalSimulator","^(Fusion Feedback .*)$");
}
void draw() {
  background(245); fill(20);text("Simulation vocale : un clic = un concept sra5",15,22);
  for(int i=0;i<labels.length;i++) {
    int x=15+(i%2)*215,y=45+(i/2)*49;fill(225);stroke(110);rect(x,y,205,40);
    fill(10);text(labels[i],x+8,y+24);
  }
  noStroke();fill(30);text(feedback,15,405,420,45);
}
void say(String words) {
  String message="sra5 Parsed='"+words+"' Confidence=1.0 NP="+(++np)+" Num_A=0";
  emit(message);report(words);
}
void mousePressed() {
  for(int i=0;i<labels.length;i++) {
    int x=15+(i%2)*215,y=45+(i/2)*49;
    if(mouseX>=x&&mouseX<x+205&&mouseY>=y&&mouseY<y+40) {say(concepts[i]);return;}
  }
}
