/*
 * Palette Graphique - prélude au projet multimodal 3A SRI
 * 4 objets gérés : cercle, rectangle(carré), losange et triangle
 * (c) 05/11/2019 - Dernière révision originale : 28/04/2020
 * Adaptation : commandes Ivy, identifiants et pointage sans modification locale.
 */
import java.awt.Point;
import java.util.HashMap;
ArrayList<Forme> formes=new ArrayList<Forme>();
HashMap<String,String> results=new HashMap<String,String>();
String session=java.util.UUID.randomUUID().toString();
int nextId=1;
final int CANVAS_WIDTH=800,CANVAS_HEIGHT=600;
void setup() {
  size(800,600); surface.setTitle("Palette multimodale"); surface.setLocation(480,40);
  surface.setIcon(loadImage("Palette.jpg")); noStroke();
  startIvy("Palette","^(Fusion (?:Create|Move|Delete) .*)$");
}
void draw() {
  BusEvent e; while((e=inbox.poll())!=null) {
    if(e.source.equals("Fusion")) execute(e.text);
  }
  background(255); for(Forme f:formes) f.update();
  fill(70); text("Palette : "+formes.size()+" objet(s) | clic = pointage uniquement",12,18);
  text(feedback,12,height-12);
}
color namedColor(String name) {
  if(name.equals("RED")) return color(220,45,45);
  if(name.equals("GREEN")) return color(40,170,75);
  if(name.equals("BLUE")) return color(40,100,220);
  throw new IllegalArgumentException("COLOR");
}
Forme findObject(String id) { for(Forme f:formes) if(f.id.equals(id)) return f; return null; }
Forme makeShape(String type,String name,Point p) {
  Forme f;
  if(type.equals("CIRCLE"))f=new Cercle(p);
  else if(type.equals("RECTANGLE"))f=new Rectangle(p);
  else if(type.equals("TRIANGLE"))f=new Triangle(p);
  else if(type.equals("DIAMOND"))f=new Losange(p);
  else throw new IllegalArgumentException("TYPE");
  f.type=type;f.colorName=name;f.setColor(namedColor(name));return f;
}
// Les classes originales n'ont pas toutes la meme origine graphique.
// La destination d'un deplacement designe maintenant le centre de la forme.
Point centerOf(Forme f){
  Point p=new Point(f.getLocation());
  if(f.type.equals("RECTANGLE"))p.translate(30,30);
  if(f.type.equals("TRIANGLE"))p.translate(0,40);
  if(f.type.equals("DIAMOND"))p.translate(0,60);
  return p;
}
void moveCenterTo(Forme f,int x,int y){
  Point center=centerOf(f),origin=f.getLocation();
  f.setLocation(new Point(origin.x+x-center.x,origin.y+y-center.y));
}
void execute(String message) {
  String request=field(message,"Request");
  if(!request.matches("[A-Za-z0-9_-]{1,100}")) { report("Requete invalide"); return; }
  if(results.containsKey(request)) { emit(results.get(request)); return; }
  String result;
  try {
    boolean deleting=message.startsWith("Fusion Delete "),moving=message.startsWith("Fusion Move ");
    int x=deleting?0:Integer.parseInt(field(message,"X")),y=deleting?0:Integer.parseInt(field(message,"Y"));
    if(x<0||x>=CANVAS_WIDTH||y<0||y>=CANVAS_HEIGHT) throw new IllegalArgumentException("POSITION");
    Forme f;
    if(message.startsWith("Fusion Create ")) {
      String type=field(message,"Type"),name=field(message,"Color");
      f=makeShape(type,name,new Point(x,y));
      f.id=session+"_"+(nextId++);formes.add(f);
    } else if(deleting||message.startsWith("Fusion Move ")) {
      f=findObject(field(message,"Object"));
      if(f==null) throw new IllegalArgumentException("OBJECT");
      if(deleting){x=f.getLocation().x;y=f.getLocation().y;formes.remove(f);}
      else moveCenterTo(f,x,y);
    } else throw new IllegalArgumentException("ACTION");
    result="Palette Result Request="+request+" Status=OK Object="+f.id+" Type="+f.type
      +" Color="+f.colorName+" X="+(moving?f.getLocation().x:x)+" Y="+(moving?f.getLocation().y:y)
      +(moving?" TargetX="+x+" TargetY="+y:"")+(deleting?" Action=DELETE":"");
  } catch(Exception error) { result="Palette Result Request="+request+" Status=ERROR Reason=INVALID_COMMAND"; }
  results.put(request,result);
  report(result.contains("Status=OK") ? "Objet : "+field(result,"Type")+" "+field(result,"Color")
    +(result.contains("Action=DELETE")?" efface":result.contains("TargetX=")?" centre a ("+field(result,"TargetX")+", "+field(result,"TargetY")+")":" a ("+field(result,"X")+", "+field(result,"Y")+")") : "Commande refusee : parametres invalides");
  emit(result);
}
void mousePressed() {
  pointAt(mouseX,mouseY);
}
void pointAt(int x,int y) {
  Point p=new Point(x,y); String hits="";
  for(int i=formes.size()-1;i>=0;i--) {
    Forme f=formes.get(i);
    if(f.isClicked(p)) hits+=(hits.length()==0?"":",")+f.id+":"+f.type+":"+f.colorName;
  }
  emit("Palette Point X="+x+" Y="+y+" Hits="+(hits.length()==0?"_":hits));
}
// Aucun raccourci de creation, deplacement ou coloration locale.
