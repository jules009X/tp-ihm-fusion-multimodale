import processing.core.PApplet;
import java.util.ArrayList;
import java.util.List;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;

// Une seule surface graphique. La geometrie de Palette et les reconnaisseurs
// sont les classes originales compilees, pas des copies d'algorithmes.
public class UnifiedApp extends Palette {
  GestureEngine gestures;
  final ArrayList<ArrayList<float[]>> strokes=new ArrayList<>();
  ArrayList<float[]> current=new ArrayList<>();
  boolean pressedInside=false,drag=false,validated=false,microWanted=false,microActive=false,microPaused=false,microReady=false;
  float startX,startY,pathLength,maxDrift;
  char mode='N';
  String instruction="Active le micro pour commencer.",heard="",gestureResult="",audioDevice="Micro système",learningName="",voiceError="";
  boolean naming=false;
  int deviceIndex=0,deviceCount=0;
  long lastStatus=-2000,gestureAt=0;
  boolean simulated=Boolean.getBoolean("ihm.simulated"),typingSimulation=false;
  String simulatedWords="";
  VocalSimulator simulator;
  boolean drawing=false;
  boolean gotVoiceState=false,gotFusionState=false;
  String fusionAction="",fusionState="IDLE";

  @Override public void settings(){size(1100,830);}
  @Override public void setup(){
    surface.setTitle("La palette — voix et dessin");surface.setLocation(50,30);surface.setResizable(true);
    ((processing.awt.PSurfaceAWT.SmoothCanvas)surface.getNative()).getFrame().setMinimumSize(new java.awt.Dimension(820,640));
    surface.setIcon(loadImage("Palette.jpg"));textFont(createFont("SansSerif",16));
    startIvy("Palette","^((?:Fusion (?:Create|Move|Delete|State|Event)|SpeechAgent (?:State|Transcript)|VocalSimulator State).*)$");
    try {gestures=new GestureEngine(System.getProperty("ihm.gesture.path"));}
    catch(Exception error){throw new RuntimeException("Initialisation des gestes impossible",error);}
    if(simulated){simulator=new VocalSimulator();simulator.startIvy("VocalSimulator","^Palette Simulation (.*)$");microReady=true;}
    restoreBoard();
    noStroke();
  }
  // Reprise ponctuelle lors d'une mise a jour, depuis un instantane local explicite.
  // Aucun chargement implicite ni effacement du tableau courant.
  void restoreBoard(){
    String path=System.getProperty("ihm.restore.board");if(path==null)return;
    try{
      processing.data.JSONArray saved=loadJSONArray(path);ArrayList<Forme> restored=new ArrayList<>();
      for(int i=0;i<saved.size();i++){
        processing.data.JSONObject item=saved.getJSONObject(i);int x=Integer.parseInt(item.getString("X")),y=Integer.parseInt(item.getString("Y"));
        Forme shape=makeShape(item.getString("Type"),item.getString("Color"),new java.awt.Point(x,y));
        java.awt.Point center=centerOf(shape);
        if(!inside(x,y)&&!inside(center.x,center.y))throw new IllegalArgumentException("POSITION");
        shape.id=item.getString("Object");restored.add(shape);
      }
      formes.addAll(restored);if(!restored.isEmpty())welcome=false;println("TABLEAU_REPRIS Objects="+restored.size());
    }catch(Exception error){println("Reprise du tableau impossible : "+error);}
  }
  String decode(String value){return value.equals("_")?"":URLDecoder.decode(value,StandardCharsets.UTF_8);}
  final DiscoveryGuide guide=new DiscoveryGuide();
  boolean welcome=true,help=false,details=false,guideVoice=true;
  ArrayList<Forme> beforeGuide=null;
  boolean beforeGuideMicro=false,closingGuide=false,guideResetAck=false,completedGuide=false;
  char beforeGuideMode='N';long guideDoneAt=-1,guideExitAt=0;
  String welcomeMessage="";
  String notice="",lastPromptKey="";long noticeUntil=0;
  long inputWarningUntil=0,targetUntil=0;int targetX,targetY;
  float canvasX=20,canvasY=120,canvasScale=1,bodyTop,bodyBottom;
  final ArrayList<Control> controls=new ArrayList<>();
  final java.util.HashSet<String> spoken=new java.util.HashSet<>();
  static class Control {
    String id;float x,y,w,h;
    Control(String id,float x,float y,float w,float h){this.id=id;this.x=x;this.y=y;this.w=w;this.h=h;}
    boolean contains(float px,float py){return px>=x&&px<=x+w&&py>=y&&py<=y+h;}
  }
  void layout(){
    if(width<=0||height<=0)return;
    bodyTop=guide.active()?166:116;bodyBottom=height-106;
    float available=width-48-(details?272:0);
    canvasScale=Math.max(.15f,Math.min(available/800,(bodyBottom-bodyTop)/600));
    canvasX=24+(available-800*canvasScale)/2;canvasY=bodyTop+(bodyBottom-bodyTop-600*canvasScale)/2;
  }
  float px(){return (mouseX-canvasX)/canvasScale;}
  float py(){return (mouseY-canvasY)/canvasScale;}
  String french(String name){
    switch(name.toLowerCase(java.util.Locale.ROOT)){
      case "triangle":return "Triangle";case "carre":case "rectangle":return "Carré";
      case "circle":case "cercle":return "Cercle";case "losange":case "diamond":return "Losange";
      case "deplacer":return "Déplacement";default:return name;
    }
  }
  void button(String id,String label,float x,float y,float w,float h,boolean selected){
    controls.add(new Control(id,x,y,w,h));fill(selected?color(30,93,154):color(223,231,239));rect(x,y,w,h,7);
    fill(selected?255:color(26,44,65));textSize(14);textAlign(CENTER,CENTER);text(label,x+5,y+2,w-10,h-4);textAlign(LEFT,BASELINE);
  }
  String mainPrompt(){
    if(closingGuide)return "Retour à l’accueil : le tableau d’exercice est remis à zéro.";
    if(welcome)return welcomeMessage.isEmpty()?"Découvre les formes et les couleurs, ou commence directement.":welcomeMessage;
    if(help)return "Consulte les exemples, puis clique sur « Retour au tableau ».";
    if(millis()<inputWarningUntil)return "Clique à l’intérieur du tableau blanc pour choisir un emplacement.";
    if(!voiceError.isEmpty())return "Micro indisponible. Choisis un périphérique dans Détails techniques.";
    if(guide.active())return guide.prompt();
    if(naming)return "Saisis le nom du geste, puis appuie sur Entrée.";
    if(typingSimulation)return "Saisis une parole simulée, puis appuie sur Entrée.";
    if(fusionAction.equals("MOVE")||fusionAction.equals("DELETE"))return instruction;
    if(!strokes.isEmpty()&&!validated)return "Termine ton tracé, puis appuie sur Entrée pour le reconnaître.";
    if(!notice.isEmpty()&&millis()<noticeUntil)return notice;
    if(drawing)return "Dessiner : trace la forme, puis appuie sur Entrée. « Pointer » revient aux clics.";
    if(fusionState.equals("IDLE"))return microWanted?"Dis ce que tu veux créer, déplacer ou effacer, puis clique sur le tableau.":"Active le micro pour parler. Aide présente les commandes et les gestes.";
    return instruction;
  }
  @Override public void draw(){
    layout();controls.clear();BusEvent event;
    while((event=inbox.poll())!=null){
      if(event.source.equals("Fusion")){
        if(event.text.startsWith("Fusion Event=CANCELLED")){
          guide.cancelled(field(event.text,"Pending").equals("1"));println("GUIDE STEP "+guide.step);
        }else if(event.text.startsWith("Fusion State")){
          instruction=decode(field(event.text,"Prompt"));gotFusionState=true;
          fusionAction=field(event.text,"Action");fusionState=field(event.text,"State");
          if(closingGuide&&fusionState.equals("IDLE")&&fusionAction.equals("_"))guideResetAck=true;
          if(fusionAction.equals("MOVE")||fusionAction.equals("DELETE"))drawing=false;
          DiscoveryGuide.Step before=guide.step;
          guide.fusion(fusionAction,field(event.text,"Shape"),field(event.text,"Color"),decode(field(event.text,"Source")),
            field(event.text,"ShapeSource"),field(event.text,"ColorMode"),field(event.text,"ColorPoint").equals("1"),field(event.text,"ColorResolved").equals("1"));
          if(before!=guide.step)println("GUIDE STEP "+guide.step);
        }else{
          execute(event.text);
          String request=field(event.text,"Request"),result=results.get(request);
          if(result!=null&&result.contains("Status=OK")){
            String type=field(result,"Type"),colour=field(result,"Color"),id=field(result,"Object");
            DiscoveryGuide.Step before=guide.step;
            guide.result(event.text.split(" ")[1],id,type,colour,true);
            if(before!=guide.step){println("GUIDE STEP "+guide.step);if(guide.step==DiscoveryGuide.Step.DONE)guideDoneAt=millis();}
            notice=french(type)+(event.text.startsWith("Fusion Delete")?" effacé":event.text.startsWith("Fusion Move")?" déplacé":" créé");noticeUntil=millis()+4000;
            if(event.text.startsWith("Fusion Move")){targetX=Integer.parseInt(field(event.text,"X"));targetY=Integer.parseInt(field(event.text,"Y"));targetUntil=millis()+1800;}
          }
          println("VISIBLE "+event.text+" Objects="+formes.size()+" Guide="+guide.step);
        }
      }else if(event.source.equals("SpeechAgent")){
        if(event.text.startsWith("SpeechAgent State")){
          gotVoiceState=true;microReady=field(event.text,"Ready").equals("1");microWanted=field(event.text,"Wanted").equals("1");
          microActive=field(event.text,"Listening").equals("1");microPaused=field(event.text,"Suspended").equals("1");
          audioDevice=decode(field(event.text,"Device"));voiceError=decode(field(event.text,"Error"));
          try{deviceIndex=Integer.parseInt(field(event.text,"DeviceIndex"));deviceCount=Integer.parseInt(field(event.text,"DeviceCount"));}catch(Exception ignored){}
          guide.microphone(microActive);
        }else if(event.text.startsWith("SpeechAgent Transcript")){
          heard=decode(field(event.text,"Text"));
          if(field(event.text,"Status").equals("REJECT")&&!heard.isBlank()){
            guide.rejected();notice="Je n’ai pas compris. Reformule avec une action, une forme ou une couleur connue.";noticeUntil=millis()+5000;
          }
        }
      }
    }
    if(guide.step==DiscoveryGuide.Step.DONE&&guideDoneAt>=0&&millis()-guideDoneAt>=5000)exitGuide(true);
    if(closingGuide&&guideResetAck&&millis()-guideExitAt>=150)restoreGuideBoard();
    if(millis()-lastStatus>1500){if(!simulated&&!gotVoiceState)emit("SpeechLab Status");if(!gotFusionState)emit("Palette Status");lastStatus=millis();}
    background(239,243,247);textAlign(LEFT,TOP);fill(27,45,65);textSize(25);text("La palette",24,10,width-48,38);textAlign(LEFT,BASELINE);
    textSize(18);fill(33,66,100);text(mainPrompt(),24,52,width-48,58);
    if(guide.active()&&!help&&!welcome){
      fill(72,88,105);textSize(13);text(guide.chapter(),24,136);
      if(guide.canContinue())button("guide-next",guide.step==DiscoveryGuide.Step.INTRO?"Commencer les exercices":"Continuer",width-236,113,212,36,true);
    }
    if(welcome)drawWelcome();else if(help)drawHelp();else if(guide.step==DiscoveryGuide.Step.INTRO)drawGuideIntro();else drawBoard();
    drawBar();
    if(guide.active()&&guideVoice&&((!welcome&&!help)||guide.step==DiscoveryGuide.Step.DONE)&&bus!=null&&!bus.getIvyClientsByName("TTSAgent").isEmpty()){
      String key=guide.step+":"+guide.prompt();
      if(spoken.add(key)){
        String wire=java.text.Normalizer.normalize(guide.prompt(),java.text.Normalizer.Form.NFD).replaceAll("\\p{M}","").replace("’","'");
        emit("ppilot5 Say="+wire);println("GUIDE VOICE "+key);
      }
    }
    previews();
  }
  void drawBoard(){
    fill(255);rect(canvasX,canvasY,800*canvasScale,600*canvasScale,5);
    if(millis()<inputWarningUntil){noFill();stroke(210,119,15);strokeWeight(2);rect(canvasX,canvasY,800*canvasScale,600*canvasScale,5);noStroke();}
    clip(canvasX,canvasY,800*canvasScale,600*canvasScale);pushMatrix();translate(canvasX,canvasY);scale(canvasScale);
    noStroke();for(Forme shape:formes)shape.update();
    if(!guide.target().isEmpty()){Forme target=findObject(guide.target());if(target!=null){
      noFill();stroke(215,139,20);strokeWeight(3);
      if(target.type.equals("RECTANGLE"))rect(target.getLocation().x-6,target.getLocation().y-6,72,72,6);
      else ellipse(target.getLocation().x,target.getLocation().y+60,108,148);
    }}
    strokeWeight(2);stroke(43,108,180);for(List<float[]> s:strokes)drawStroke(s);if(drag)drawStroke(current);
    if(millis()<targetUntil){stroke(24,62,99);strokeWeight(2);line(targetX-7,targetY,targetX+7,targetY);line(targetX,targetY-7,targetX,targetY+7);}
    noStroke();popMatrix();noClip();
    if(details)drawDetails();
    if(naming||typingSimulation){fill(255,244,218);rect(canvasX+8,canvasY+8,800*canvasScale-16,46,5);fill(35);textSize(15);text((naming?"Nom : ":"Simulation : ")+(naming?learningName:simulatedWords),canvasX+18,canvasY+36);}
  }
  void drawBar(){
    float top=height-94;fill(255);rect(0,top-12,width,106);
    float x=24;button("micro",simulated?"Parole simulée":microWanted?"Couper le micro":"Activer le micro",x,top,178,42,microActive);x+=188;
    button("pointer","Pointer",x,top,108,42,!drawing&&!help&&!welcome);x+=118;
    button("draw","Dessiner",x,top,110,42,drawing&&!help&&!welcome);x+=120;
    button("help",help?"Tableau":"Aide",x,top,100,42,help);x+=110;
    if(guide.active())button("guide-quit","Quitter le guide",x,top,160,42,false);
    else button("details",details?"Fermer les détails":"Détails techniques",x,top,160,42,details);
    fill(microActive?color(25,118,78):microPaused?color(151,101,20):color(76,92,109));textSize(13);
    String status=simulated?"Simulation sans micro":microPaused?"Micro : pause vocale":microActive?"Micro : écoute active":microReady?"Micro : coupé":"Micro : chargement…";
    text(status+"   •   "+(help?"Aide ouverte":welcome?"Accueil":guide.active()?(drawing?"Souris : tracé":"Souris : pointage"):drawing?"Souris : tracer une forme":"Souris : cliquer / désigner"),24,height-20);
    if(guide.active()){
      button("guide-voice",guideVoice?"Guide vocal : activé":"Guide vocal : coupé",390,height-37,192,27,guideVoice);
    }
  }
  void silhouette(int index,float x,float y,float size){
    fill(63,110,165);noStroke();
    if(index==0)rect(x-size*.46f,y-size*.34f,size*.92f,size*.68f,3);
    if(index==1)ellipse(x,y,size*.8f,size*.8f);
    if(index==2)triangle(x,y-size*.45f,x+size*.46f,y+size*.38f,x-size*.46f,y+size*.38f);
    if(index==3)quad(x,y-size*.48f,x+size*.34f,y,x,y+size*.48f,x-size*.34f,y);
  }
  void capabilities(float y){
    String[] labels={"Carré / rectangle","Cercle","Triangle","Losange"};
    float cell=(width-64)/4;
    for(int i=0;i<4;i++){float x=32+cell*(i+.5f);silhouette(i,x,y+35,56);fill(35);textSize(14);textAlign(CENTER,BASELINE);text(labels[i],x,y+86);}
    textAlign(LEFT,BASELINE);String[] colours={"Rouge","Vert","Bleu"};int[] values={color(220,45,45),color(40,170,75),color(40,100,220)};
    float start=(width-405)/2f;
    for(int i=0;i<3;i++){fill(values[i]);ellipse(start+i*145,y+124,24,24);fill(35);textSize(15);text(colours[i],start+20+i*145,y+130);}
  }
  void drawWelcome(){
    fill(255);rect(24,118,width-48,bodyBottom-118,9);fill(36,58,80);textSize(19);text("Quatre formes, trois couleurs",44,150);
    capabilities(165);float y=Math.min(bodyBottom-68,345);
    button("discover","Découvrir la palette",width/2f-258,y,248,44,true);
    button("direct","Commencer directement",width/2f+10,y,248,44,false);
    fill(80);textSize(14);textAlign(CENTER,BASELINE);text("La découverte peut être quittée à tout moment et relancée depuis Aide.",width/2f,y+75);textAlign(LEFT,BASELINE);
  }
  void drawGuideIntro(){
    fill(255);rect(24,166,width-48,bodyBottom-166,9);capabilities(172);
    fill(45);textSize(14);
    text("Voix + clic pour créer. Voix + dessin pour choisir la forme.\nDeux pointages pour déplacer. Un pointage pour copier une couleur ou effacer.\n« Annuler » abandonne une commande. Entrée termine un geste ; Échap efface le tracé.\nLes commandes complètes s’exécutent seules : pas besoin de dire « Valider ».\nLe tableau d’exercice sera remis à zéro à la fin ; tes objets seront conservés.",44,320,width-88,160);
  }
  void drawHelp(){
    fill(255);rect(24,118,width-48,bodyBottom-118,9);fill(36,58,80);textSize(19);text("Ce que tu peux faire",44,149);
    button("tableau","Retour au tableau",width-236,128,192,30,true);capabilities(154);
    float y=294;String[] rows={"Créer : « Crée un losange vert », puis clique pour le placer.","Dessiner : « Créer bleu », puis Dessiner → triangle → Entrée.","Déplacer : « Déplace cet objet ici », puis clique la source et la destination.","Effacer : « Efface le carré bleu », puis clique sur ce carré."};
    textSize(14);fill(40);for(String row:rows){text(row,44,y,width-88,32);y+=36;}
    button("discover","Relancer la découverte",44,bodyBottom-46,225,34,true);
    fill(80);textSize(12);text("« Annuler » interrompt une commande. « De cette couleur » copie la couleur d’un objet pointé.",290,bodyBottom-45,width-340,36);
  }
  void drawDetails(){
    float x=width-272;fill(224,233,242);rect(x,116,248,bodyBottom-116,8);fill(35);textSize(14);
    String text="Détails techniques\nReconnaisseur : "+(mode=='R'||mode=='L'?"$1":"$N")+" • mode "+mode+"\nTraits : "+strokes.size()+" / 4\nRésultat : "+gestureResult+"\nPériphérique : "+audioDevice+"\n\nR / N : reconnaître\nL / M : apprendre\nE : sauvegarder • I : recharger\nÉchap : fermer ce panneau\n\nTranscription : "+heard;
    text(text,x+14,138,220,bodyBottom-273);
    button("tableau","Retour au tableau",x+10,bodyBottom-120,228,30,true);
    button("device","Changer de périphérique",x+10,bodyBottom-81,228,30,false);
    button("logs","Ouvrir les journaux",x+10,bodyBottom-42,228,30,false);
  }
  void action(String id){
    if(closingGuide)return;
    pressedInside=drag=false;println("USER CONTROL "+id);
    switch(id){
      case "micro":if(simulated){typingSimulation=true;simulatedWords="";}else emit("SpeechLab Microphone="+(microWanted?"OFF":"ON"));break;
      case "pointer":returnToBoard();drawing=false;strokes.clear();validated=false;notice="Pointer : clique pour désigner un objet ou un emplacement.";noticeUntil=millis()+4000;break;
      case "draw":returnToBoard();if(guide.active()&&!guide.drawingAllowed()){guide.retry="D’abord : "+guide.basePrompt();break;}drawing=true;notice="";break;
      case "help":if(help)returnToBoard();else{help=true;welcome=details=false;}break;
      case "details":if(details)returnToBoard();else{details=true;welcome=help=false;}break;
      case "discover":startGuide();break;
      case "tableau":case "direct":returnToBoard();break;
      case "guide-next":if(guide.canContinue()){guide.next();strokes.clear();validated=drawing=false;emit("Palette Guide=ON");println("GUIDE STEP "+guide.step);}break;
      case "guide-quit":exitGuide(false);break;
      case "guide-voice":guideVoice=!guideVoice;if(guideVoice)spoken.remove(guide.step+":"+guide.prompt());break;
      case "device":if(!microWanted)emit("SpeechLab Device="+((deviceIndex+1)%Math.max(1,deviceCount)));break;
      case "logs":try{java.awt.Desktop.getDesktop().open(new java.io.File(System.getProperty("ihm.logs")));}catch(Exception e){println(e);}break;
    }
  }
  void startGuide(){
    if(beforeGuide!=null)returnToBoard();
    else{beforeGuide=new ArrayList<>(formes);beforeGuideMicro=microWanted;beforeGuideMode=mode;}
    formes.clear();completedGuide=false;
    returnToBoard();welcomeMessage="";guide.start(microActive);spoken.clear();strokes.clear();current.clear();
    drawing=validated=naming=false;mode='N';guideDoneAt=-1;inputWarningUntil=targetUntil=0;emit("Palette Guide=ON");println("GUIDE START SavedObjects="+beforeGuide.size());
  }
  void exitGuide(boolean completed){
    if(beforeGuide==null||closingGuide)return;
    closingGuide=true;completedGuide=completed;guideResetAck=false;guideExitAt=millis();guide.quit();
    pressedInside=drag=false;if(!completed)emit("ppilot5 Command=Stop");emit("Palette Guide=OFF");
  }
  void restoreGuideBoard(){
    if(beforeGuide==null)return;
    formes.clear();formes.addAll(beforeGuide);beforeGuide=null;strokes.clear();current.clear();
    drawing=validated=naming=typingSimulation=false;mode=beforeGuideMode;closingGuide=false;
    welcome=true;help=details=false;notice="";fusionAction="_";fusionState="IDLE";guideDoneAt=-1;inputWarningUntil=targetUntil=0;
    welcomeMessage=completedGuide?"Guide terminé. Vous êtes prêt ! Choisis « Commencer directement ».":"Guide quitté. Ton tableau est conservé. Tu peux reprendre ou commencer directement.";
    if(!simulated&&microWanted!=beforeGuideMicro)emit("SpeechLab Microphone="+(beforeGuideMicro?"ON":"OFF"));
    println("GUIDE RESET Completed="+completedGuide+" Objects="+formes.size());
  }
  void returnToBoard(){welcome=help=details=false;}
  void placePoint(int x,int y){
    if(closingGuide)return;
    if(!inside(x,y)){warnOutside();return;}
    if(guide.active()&&!guide.pointAllowed()){
      if(!guide.canContinue()&&guide.step!=DiscoveryGuide.Step.DONE)guide.retry="D’abord : "+guide.basePrompt();
      return;
    }
    if(!guide.target().isEmpty()){Forme target=findObject(guide.target());
      if(target==null||!target.isClicked(new java.awt.Point(x,y))){guide.retry=guide.basePrompt();println("GUIDE WRONG_TARGET");return;}
    }
    pointAt(x,y);
  }
  void warnOutside(){inputWarningUntil=millis()+3500;println("USER OUTSIDE_CANVAS PointIgnored=1");}
  void previews(){
    String dir=System.getProperty("ihm.preview.dir");if(dir==null)return;
    if(frameCount==10)get().save(dir+"/welcome.png");
    if(frameCount==11)surface.setSize(820,640);
    if(frameCount==22)get().save(dir+"/small-welcome.png");
    if(frameCount==23){welcome=false;help=true;}
    if(frameCount==34)get().save(dir+"/small-help.png");
    if(frameCount==35){help=false;details=true;}
    if(frameCount==46)get().save(dir+"/small-details.png");
    if(frameCount==47){details=false;welcome=true;surface.setSize(1100,830);}
  }

  void drawStroke(List<float[]> points){for(int i=1;i<points.size();i++)line(points.get(i-1)[0],points.get(i-1)[1],points.get(i)[0],points.get(i)[1]);}
  boolean inside(float x,float y){return x>=0&&y>=0&&x<CANVAS_WIDTH&&y<CANVAS_HEIGHT;}
  @Override public void mousePressed(){
    if(closingGuide)return;
    layout();
    for(Control c:controls)if(c.contains(mouseX,mouseY)){action(c.id);return;}
    if(welcome||help||guide.step==DiscoveryGuide.Step.INTRO)return;
    startX=px();startY=py();pressedInside=inside(startX,startY)&&!naming;
    if(!pressedInside){if(!naming)warnOutside();return;}
    inputWarningUntil=0;
    notice="";current=new ArrayList<>();current.add(new float[]{startX,startY});pathLength=maxDrift=0;drag=false;
    println("USER PRESS X="+startX+" Y="+startY);
  }
  @Override public void mouseDragged(){
    if(!pressedInside)return;
    float x=px(),y=py();
    if(!inside(x,y)){pressedInside=false;current.clear();drag=false;warnOutside();println("USER INPUT_CANCEL outside canvas");return;}
    float[] last=current.get(current.size()-1);
    pathLength+=dist(last[0],last[1],x,y);maxDrift=Math.max(maxDrift,dist(startX,startY,x,y));
    current.add(new float[]{x,y});
    if(drawing&&!drag&&pathLength>=8){drag=true;if(validated){strokes.clear();validated=false;}}
  }
  @Override public void mouseReleased(){
    if(!pressedInside)return;pressedInside=false;
    if(px()!=current.get(current.size()-1)[0]||py()!=current.get(current.size()-1)[1]){
      // Inclure le point de relachement, meme pour un mouvement tres rapide.
      float x=px(),y=py();float[] p=current.get(current.size()-1);
      if(!inside(x,y)){current.clear();drag=false;warnOutside();return;}
      pathLength+=dist(p[0],p[1],x,y);maxDrift=Math.max(maxDrift,dist(startX,startY,x,y));current.add(new float[]{x,y});
      if(drawing&&pathLength>=5&&!drag){drag=true;if(validated){strokes.clear();validated=false;}}
    }
    if(drag){
      if(strokes.size()<4){strokes.add(current);gestureResult="Geste acquis";println("USER STROKE Index="+strokes.size()+" Points="+current.size()+" Length="+pathLength);}
      else gestureResult="Quatre traits maximum. Échap pour recommencer.";
      if(mode=='R'||mode=='L')finishGesture();
    }else if(!drawing&&pathLength<5&&maxDrift<4){
      int x=Math.min(CANVAS_WIDTH-1,Math.max(0,Math.round(px()))),y=Math.min(CANVAS_HEIGHT-1,Math.max(0,Math.round(py())));
      println("USER POINT X="+x+" Y="+y);placePoint(x,y);
    }else println("USER PARASITE_IGNORED Length="+pathLength);
    current=new ArrayList<>();drag=false;
  }
  void finishGesture(){
    if(strokes.isEmpty()||validated)return;
    if(guide.active()&&!guide.drawingAllowed()){guide.retry="D’abord : "+guide.basePrompt();return;}
    if(mode=='L'||mode=='M'){naming=true;learningName="";return;}
    println("USER GESTURE_VALIDATE Mode="+mode+" Strokes="+strokes.size());
    try{gestureResult=gestures.recognize(strokes,mode=='N');validated=true;drawing=false;gestureAt=millis();
      String name=gestureResult.split(" \\|")[0];guide.gesture(name);notice=name.equals("NONE")?"Geste non reconnu. Essaie un tracé plus net.":french(name)+" reconnu";noticeUntil=millis()+3500;
    }
    catch(Exception error){gestureResult="Geste invalide : "+error.getMessage();println(gestureResult);}
  }
  @Override public void keyPressed(){
    if(key==ESC&&!naming&&!typingSimulation&&(help||details)){key=0;returnToBoard();return;}
    if(key==ESC){key=0;strokes.clear();current.clear();pressedInside=drag=validated=naming=typingSimulation=drawing=false;gestureResult="Geste annulé";return;}
    if(typingSimulation){
      if(key==ENTER||key==RETURN){if(!simulatedWords.isBlank()){simulator.say(simulatedWords.toUpperCase(java.util.Locale.ROOT));heard=simulatedWords;println("USER SIMULATED_SPEECH "+simulatedWords);}typingSimulation=false;}
      else if(key==BACKSPACE){if(!simulatedWords.isEmpty())simulatedWords=simulatedWords.substring(0,simulatedWords.length()-1);}
      else if(key!=CODED&&!Character.isISOControl(key)&&simulatedWords.length()<120)simulatedWords+=key;
      return;
    }
    if(simulated&&key==CODED&&keyCode==java.awt.event.KeyEvent.VK_F2){typingSimulation=true;simulatedWords="";return;}
    if(naming){
      if(key==ENTER||key==RETURN){
        try{if(gestures.learn(learningName,strokes,mode=='M')){gestureResult="Appris : "+learningName+" ; E pour sauvegarder";naming=false;validated=true;}else gestureResult="Nom invalide";}
        catch(Exception error){gestureResult="Apprentissage refusé : "+error.getMessage();}
      }else if(key==BACKSPACE){if(!learningName.isEmpty())learningName=learningName.substring(0,learningName.length()-1);}
      else if(key!=CODED&&!Character.isISOControl(key)&&learningName.length()<40)learningName+=key;
      return;
    }
    if(key==ENTER||key==RETURN){finishGesture();return;}
    char k=Character.toUpperCase(key);
    if(details&&!guide.active()&&"RNLM".indexOf(k)>=0){mode=k;strokes.clear();validated=false;drawing=true;gestureResult="";}
    if(details&&k=='E'){gestures.save(mode=='N'||mode=='M');gestureResult="Sauvegarde demandée (voir journal)";}
    if(details&&k=='I'){gestures.reload();gestureResult="Modèles rechargés";}
    if(key==CODED&&keyCode==java.awt.event.KeyEvent.VK_F1){
      try{java.awt.Desktop.getDesktop().open(new java.io.File(System.getProperty("ihm.logs")));}catch(Exception error){println(error);}
    }
  }
  @Override public void dispose(){
    if(gestures!=null)gestures.close();super.dispose();
    if(simulator!=null)simulator.dispose();
  }
  public static void main(String[] args){PApplet.runSketch(new String[]{"--sketch-path="+args[0],"UnifiedApp"},new UnifiedApp());}
}
