import java.util.*;
public class UnifiedChecks {
 static void check(String label,boolean good){if(!good)throw new AssertionError(label);System.out.println("PASS "+label);}
 static class UI extends UnifiedApp {
  @Override void layout(){} // coordonnees logiques fixes pour tester le routage
  @Override public processing.data.JSONArray loadJSONArray(String path){return processing.core.PApplet.loadJSONArray(new java.io.File(path));} // instance de test sans setup Processing
  int points=0;List<String> emitted=new ArrayList<>();
  @Override public void pointAt(int x,int y){points++;}
  @Override public void emit(String message){emitted.add(message);}
 }
 public static void main(String[] args)throws Exception{
  GestureEngine e=new GestureEngine(args[0],false);
  List<String> names=Arrays.asList(e.allTemplateNames());
  check("H et N preserves",names.stream().anyMatch(x->x.contains("lettre_h"))&&names.stream().anyMatch(x->x.contains("lettre_n")));
  for(String name:new String[]{"triangle","carre","losange","deplacer"}){
   OneDollarIvyMultimodal.NDollarRecognizer.Multistroke model=null;
   for(OneDollarIvyMultimodal.NDollarRecognizer.Multistroke m:e.nRecognizer.Models)if(m.Name.equals(name)){model=m;break;}
   check("modele charge "+name,model!=null);
   OneDollarIvyMultimodal.Result result=e.nRecognizer.Recognize(model.OriginalStrokes);
   check("reconnaisseur original "+name,result.Name.equals(name));
  }
  UI u=new UI();u.gestures=e;u.welcome=false;
  u.mouseX=120;u.mouseY=220;u.mousePressed();u.mouseReleased();check("un clic = un seul pointage",u.points==1&&u.strokes.isEmpty());
  u.mousePressed();u.mouseX=200;u.mouseY=250;u.mouseDragged();u.mouseReleased();check("glissement en mode Pointer sans geste ni pointage",u.points==1&&u.strokes.isEmpty());
  u.mouseX=120;u.mouseY=220;u.drawing=true;u.mousePressed();u.mouseX=240;u.mouseY=300;u.mouseDragged();u.mouseReleased();check("glissement sans pointage",u.points==1&&u.strokes.size()==1);
  u.mousePressed();u.mouseReleased();check("clic parasite entre traits ignore",u.points==1&&u.strokes.size()==1);
  u.key=(char)27;u.keyPressed();check("Echap ne ferme pas la fenetre",u.strokes.isEmpty()&&!u.exitCalled());
  u.drawing=true;u.mouseX=120;u.mouseY=220;u.mousePressed();u.mouseX=260;u.mouseY=340;u.mouseReleased();check("deux points longs conserves",u.points==1&&u.strokes.size()==1);
  u.key=(char)27;u.keyPressed();u.mouseX=120;u.mouseY=220;u.mousePressed();u.mouseX=900;u.mouseY=220;u.mouseDragged();u.mouseReleased();check("sortie de zone sans faux pointage",u.points==1&&u.strokes.isEmpty());
  Fusion f=new Fusion();f.command=f.new FusionCommand(0);f.state=Fusion.FSM.COLLECTING;f.command.action="CREATE";
  check("consigne forme",f.currentPrompt().contains("forme"));
  f.command.action="MOVE";f.command.source.request(1,1);f.command.source.modality="VOICE";
  check("consigne source",f.currentPrompt().contains("objet a deplacer"));
  f.command.source.point=f.new Pointing(100,100,1);f.command.destination.request(1,2);
  check("consigne destination",f.currentPrompt().contains("destination"));
  class Sim extends VocalSimulator {String last="";@Override public void say(String words){last=words;}}
  Sim sim=new Sim();u.simulator=sim;u.typingSimulation=true;
  for(char character:"create triangle blue".toCharArray()){u.key=character;u.keyPressed();}
  u.key='\n';u.keyPressed();check("simulation dans la meme fenetre",sim.last.equals("CREATE TRIANGLE BLUE")&&!u.typingSimulation);
  DiscoveryGuide guide=new DiscoveryGuide();guide.start(false);guide.next();check("guide attend le micro reel",guide.step==DiscoveryGuide.Step.MIC);
  guide.microphone(true);guide.rejected();check("refus vocal conserve etape",guide.step==DiscoveryGuide.Step.CREATE);
  guide.fusion("CREATE","DIAMOND","GREEN","","VOICE","LITERAL",false,true);check("forme et couleur comprises",guide.step==DiscoveryGuide.Step.PLACE);
  guide.result("Create","id","DIAMOND","GREEN",false);check("pas de succes sans confirmation",guide.step==DiscoveryGuide.Step.PLACE);
  guide.result("Create","id","DIAMOND","GREEN",true);guide.next();guide.fusion("MOVE","_","BLUE","","_","DEFAULT",false,true);
  check("guide demande source",guide.step==DiscoveryGuide.Step.SOURCE);guide.fusion("MOVE","_","BLUE","id","_","DEFAULT",false,true);
  check("guide demande destination apres source",guide.step==DiscoveryGuide.Step.DESTINATION);
  guide.result("Move","autre","DIAMOND","GREEN",true);check("autre objet ne termine pas exercice",guide.step==DiscoveryGuide.Step.DESTINATION);
  guide.result("Move","id","DIAMOND","GREEN",true);check("deplacement confirme",guide.step==DiscoveryGuide.Step.MOVED);
  u.guide.start(true);int pointCount=u.points;u.placePoint(20,30);check("clic avant intention du guide ignore",u.points==pointCount);u.guide.quit();
  UnifiedApp scaled=new UnifiedApp();scaled.width=820;scaled.height=640;scaled.details=true;scaled.layout();
  scaled.mouseX=Math.round(scaled.canvasX+400*scaled.canvasScale);scaled.mouseY=Math.round(scaled.canvasY+300*scaled.canvasScale);
  check("coordonnees de pointage apres redimensionnement",Math.abs(scaled.px()-400)<2&&Math.abs(scaled.py()-300)<2);
  u.formes.add(u.new Rectangle(new java.awt.Point(10,10)));int before=u.formes.size();u.action("help");u.action("help");check("aide ne perd aucun objet",u.formes.size()==before&&!u.help);
  u.help=true;u.details=true;u.action("pointer");check("Pointer revient au tableau sans perdre les objets",!u.help&&!u.details&&!u.welcome&&!u.drawing&&u.formes.size()==before);
  u.help=true;u.action("draw");check("Dessiner ferme l'aide",u.drawing&&!u.help&&!u.guide.active());
  u.details=true;u.key=(char)27;u.keyPressed();check("Echap ferme les details sans perdre les objets",!u.details&&u.formes.size()==before);
  u.action("details");u.action("tableau");check("retour explicite ferme tous les panneaux",!u.details&&!u.help&&!u.welcome);
  UI palette=new UI();palette.execute("Fusion Create Request=c1 Type=RECTANGLE Color=BLUE X=20 Y=30");
  palette.execute("Fusion Create Request=c2 Type=DIAMOND Color=GREEN X=200 Y=100");String id=palette.formes.get(0).id,other=palette.formes.get(1).id;
  palette.execute("Fusion Delete Request=d1 Object="+id);check("seul l'objet cible est efface",palette.formes.size()==1&&palette.findObject(id)==null&&palette.findObject(other)!=null);
  palette.execute("Fusion Delete Request=d1 Object="+id);check("doublon de requete ne supprime pas un autre objet",palette.formes.size()==1&&palette.results.get("d1").contains("Status=OK"));
  palette.execute("Fusion Delete Request=d2 Object=inconnu");check("identifiant inexistant ne touche pas aux objets",palette.formes.size()==1&&palette.results.get("d2").contains("Status=ERROR"));
  for(String type:new String[]{"DIAMOND","RECTANGLE","TRIANGLE","CIRCLE"}){
   UI board=new UI();board.execute("Fusion Create Request=create Type="+type+" Color=BLUE X=200 Y=150");String object=board.formes.get(0).id;
   int sequence=0;
   for(int[] target:new int[][]{{1,1},{798,1},{1,598},{798,598},{310,270}}){
    board.execute("Fusion Move Request=move"+(sequence++)+" Object="+object+" X="+target[0]+" Y="+target[1]);
    java.awt.Point center=board.centerOf(board.findObject(object));check(type+" centre suit clic "+Arrays.toString(target),center.x==target[0]&&center.y==target[1]);
   }
   board.execute("Fusion Move Request=corner Object="+object+" X=1 Y=1");
   processing.data.JSONObject item=new processing.data.JSONObject();item.setString("Object",object);item.setString("Type",type);item.setString("Color","BLUE");
   item.setString("X",""+board.findObject(object).getLocation().x);item.setString("Y",""+board.findObject(object).getLocation().y);
   processing.data.JSONArray saved=new processing.data.JSONArray();saved.append(item);java.nio.file.Path snapshot=java.nio.file.Files.createTempFile("ihm-corner-",".json");saved.save(snapshot.toFile(),null);
   System.setProperty("ihm.restore.board",snapshot.toString());UI restored=new UI();restored.restoreBoard();System.clearProperty("ihm.restore.board");java.nio.file.Files.delete(snapshot);
   check(type+" reprise du tableau apres deplacement au bord",restored.formes.size()==1&&restored.centerOf(restored.formes.get(0)).equals(new java.awt.Point(1,1)));
  }
  int oldPoints=u.points;u.fusionAction="MOVE";u.placePoint(-1,200);check("hors tableau sans emission et avec consigne visible",u.points==oldPoints&&u.mainPrompt().contains("intérieur"));
  class Resized extends UnifiedApp {int sent=0;@Override public void pointAt(int x,int y){sent++;check("clic redimensionne dans les limites",inside(x,y));}}
  Resized resized=new Resized();resized.width=820;resized.height=640;resized.welcome=false;resized.layout();resized.mouseX=Math.round(resized.canvasX+10*resized.canvasScale);resized.mouseY=Math.round(resized.canvasY+10*resized.canvasScale);resized.mousePressed();resized.mouseReleased();
  resized.mouseX=1;resized.mouseY=220;resized.mousePressed();resized.mouseReleased();check("marge hors tableau ignoree apres redimensionnement",resized.sent==1&&resized.mainPrompt().contains("intérieur"));
  e.close();System.out.println("ALL PASS");
 }
}
