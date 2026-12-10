import java.util.*;
import processing.awt.PGraphicsJava2D;
// Parcours du guide avec les vrais controleurs, en memoire : pas de micro ni de reseau.
public class GuideChecks {
 static void check(String label,boolean good){if(!good)throw new AssertionError(label);System.out.println("PASS "+label);}
 static class Screen extends UnifiedApp {
  List<String> sent=new ArrayList<>();int clock=0;
  @Override public int millis(){return clock;}
  @Override public void emit(String text){sent.add(text);}
  @Override void previews(){}
 }
 static class Session {
  Screen ui=new Screen();FusionChecks.Engine engine=new FusionChecks.Engine();int sent=0,received=0;
  PGraphicsJava2D graphics=new PGraphicsJava2D();
  Session(){
   ui.width=1100;ui.height=830;ui.gotVoiceState=ui.gotFusionState=true;
   graphics.setParent(ui);graphics.setPrimary(false);graphics.setSize(ui.width,ui.height);ui.g=graphics;
   graphics.beginDraw();ui.textFont(ui.createFont("SansSerif",16));graphics.endDraw();
  }
  void frame(){graphics.beginDraw();ui.draw();graphics.endDraw();}
  void pump(){
   for(int i=0;i<30;i++){
    boolean changed=false;
    while(sent<ui.sent.size()){
     String text=ui.sent.get(sent++);changed=true;
     if(text.startsWith("Palette "))engine.receive(engine.new BusEvent("Palette",text,engine.clock+=10));
    }
    engine.publishPresentation();
    while(received<engine.messages.size()){
     String text=engine.messages.get(received++);changed=true;
     if(text.startsWith("Fusion "))ui.inbox.add(ui.new BusEvent("Fusion",text));
    }
    if(!changed)return;frame();
   }
   throw new AssertionError("boucle de messages");
  }
  void voice(String concepts){engine.voice(concepts);pump();}
  void point(int x,int y){ui.placePoint(x,y);pump();engine.finish();pump();}
  void next(){check("bouton suivant disponible "+ui.guide.step,ui.guide.canContinue());ui.action("guide-next");pump();}
  void step(DiscoveryGuide.Step expected){check("guide "+expected,ui.guide.step==expected);}
 }
 static class Recognizer extends GestureEngine {
  FusionChecks.Engine fusion;
  Recognizer(String path,FusionChecks.Engine engine)throws Exception{super(path,false);fusion=engine;}
  @Override public void sendRecognition(String source,Result r,int strokes){
   fusion.receive(fusion.new BusEvent("OneDollarIvy",source+" Template="+r.Name+" Confidence="+String.format(java.util.Locale.US,"%.2f",r.Score)+" Strokes="+strokes,fusion.clock+=10));
  }
 }
 public static void main(String[] args)throws Exception{
  Session s=new Session();s.ui.mode='R';
  s.ui.execute("Fusion Create Request=personnel Type=CIRCLE Color=BLUE X=50 Y=60");String personal=s.ui.formes.get(0).id;
  s.ui.startGuide();s.pump();s.step(DiscoveryGuide.Step.INTRO);check("tableau personnel isole",s.ui.formes.isEmpty()&&s.ui.beforeGuide.size()==1);
  s.next();s.step(DiscoveryGuide.Step.MIC);
  s.ui.inbox.add(s.ui.new BusEvent("SpeechAgent","SpeechAgent State Ready=1 Wanted=1 Listening=1 Suspended=0 Device=Micro Error=_"));s.frame();s.step(DiscoveryGuide.Step.CREATE);
  s.ui.inbox.add(s.ui.new BusEvent("SpeechAgent","SpeechAgent Transcript Status=REJECT Text=incompris"));s.frame();check("phrase refusee ne saute pas exercice",s.ui.guide.step==DiscoveryGuide.Step.CREATE&&!s.ui.guide.retry.isEmpty());
  s.voice("CREATE DIAMOND GREEN");s.step(DiscoveryGuide.Step.PLACE);s.point(180,120);s.step(DiscoveryGuide.Step.CREATED);
  String diamond=s.ui.guide.object;s.next();s.voice("MOVE THIS_OBJECT HERE");s.step(DiscoveryGuide.Step.SOURCE);
  s.point(10,10);s.step(DiscoveryGuide.Step.SOURCE); // mauvais objet : aucun pointage transmis
  s.point(180,175);s.step(DiscoveryGuide.Step.DESTINATION);s.point(620,140);s.step(DiscoveryGuide.Step.MOVED);
  check("centre du meme losange effectivement deplace",s.ui.centerOf(s.ui.findObject(diamond)).equals(new java.awt.Point(620,140)));
  s.next();s.voice("CREATE BLUE");s.step(DiscoveryGuide.Step.GESTURE_DRAW);s.ui.action("draw");check("Dessiner ne quitte plus le guide",s.ui.drawing&&s.ui.guide.active());
  Recognizer recognizer=new Recognizer(args[0],s.engine);s.ui.gestures=recognizer;
  for(OneDollarIvyMultimodal.NDollarRecognizer.Multistroke model:recognizer.nRecognizer.Models)if(model.Name.equals("triangle")){
   for(OneDollarIvyMultimodal.Point[] stroke:model.OriginalStrokes){ArrayList<float[]> points=new ArrayList<>();for(OneDollarIvyMultimodal.Point p:stroke)points.add(new float[]{p.X,p.Y});s.ui.strokes.add(points);}break;
  }
  s.ui.finishGesture();s.pump();s.engine.finish();s.pump();s.step(DiscoveryGuide.Step.GESTURE_CREATED);
  check("triangle bleu existe",s.ui.formes.stream().anyMatch(f->f.type.equals("TRIANGLE")&&f.colorName.equals("BLUE")));
  s.next();s.voice("CREATE RECTANGLE RED");s.step(DiscoveryGuide.Step.CANCEL);int before=s.ui.formes.size();s.point(120,180);check("clic interdit pendant exercice Annuler",s.ui.formes.size()==before);
  s.voice("CANCEL");s.step(DiscoveryGuide.Step.CANCELLED);check("annulation n'a cree aucun carre",s.ui.formes.size()==before);
  s.next();s.voice("CREATE RECTANGLE RED");s.point(120,180);s.step(DiscoveryGuide.Step.SQUARE_CREATED);String square=s.ui.guide.square;
  s.next();s.voice("CREATE CIRCLE THIS_COLOR HERE");s.step(DiscoveryGuide.Step.COPY_REFERENCE);
  s.ui.execute("Fusion Create Request=chevauchement Type=RECTANGLE Color=BLUE X=600 Y=120");s.pump();
  s.point(620,140);s.step(DiscoveryGuide.Step.COPY_REFERENCE);check("couleur ambigue conserve l'etape et explique la reprise",!s.ui.guide.retry.isEmpty());
  s.point(620,185);s.step(DiscoveryGuide.Step.COPY_PLACE);s.point(130,420);s.step(DiscoveryGuide.Step.COPIED);
  check("copie de couleur verte realisee",s.ui.formes.stream().anyMatch(f->f.type.equals("CIRCLE")&&f.colorName.equals("GREEN")));
  s.next();s.voice("DELETE RECTANGLE RED");s.step(DiscoveryGuide.Step.DELETE_POINT);s.point(140,200);s.step(DiscoveryGuide.Step.DONE);
  check("carre rouge effectivement efface",s.ui.findObject(square)==null);
  s.ui.clock=6000;s.frame();s.pump();s.ui.clock=6300;s.frame();
  check("retour automatique a l'accueil",s.ui.welcome&&!s.ui.guide.active()&&!s.ui.closingGuide);
  check("exercices nettoyes, objet personnel restaure",s.ui.formes.size()==1&&s.ui.findObject(personal)!=null&&s.ui.findObject(personal).getLocation().x==50);
  check("mode initial restaure et message pret",s.ui.mode=='R'&&s.ui.welcomeMessage.contains("Vous êtes prêt"));
  s.ui.startGuide();s.pump();s.ui.execute("Fusion Create Request=essai Type=RECTANGLE Color=RED X=20 Y=30");s.ui.exitGuide(false);s.pump();s.ui.clock+=200;s.frame();
  check("quitter avant la fin restaure aussi le tableau",s.ui.welcome&&s.ui.formes.size()==1&&s.ui.findObject(personal)!=null&&!s.ui.completedGuide);
  recognizer.close();s.graphics.dispose();System.out.println("GUIDE ALL PASS (evenements programmes, sans voix humaine)");
 }
}
