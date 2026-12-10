/* Moteur de fusion : toutes les modifications ont lieu dans draw(), apres reception Ivy. */
final long READY_DELAY_MS=250,ASSOCIATION_MS=5000,INCOMPLETE_MS=30000,ACK_MS=5000;
boolean discoveryActive=false;
long associationDelay(){return discoveryActive?120000:ASSOCIATION_MS;}
FSM state=FSM.IDLE;
FusionCommand command;
String session=java.util.UUID.randomUUID().toString();
int sequence=0;
long sentAt=0,designationSequence=0;
ArrayList<Pointing> pointings=new ArrayList<Pointing>();
java.util.HashSet<String> heard=new java.util.HashSet<String>();
void setup() {
  size(460,250);surface.setTitle("Fusion multimodale");surface.setLocation(10,340);
  command=new FusionCommand(millis());
  startIvy("Fusion","^((?:sra5 (?:Parsed|Text|Event)=|(?:OneDollarIvy|NDollarIvy) Template=|Palette (?:Point|Result|Status|Guide)).*)$");
  if(Boolean.getBoolean("ihm.hidden"))surface.setVisible(false);
}
void draw() {
  BusEvent e;while((e=inbox.poll())!=null){tick(e.time);receive(e);}
  tick(millis());background(245);fill(20);
  text("Fusion : "+state,15,23);
  text("Commande : "+command.action+" | forme : "+command.shape,15,44);
  text("Couleur : "+command.colorName+" ("+command.colorMode+") | modalites : "+command.modalityCount(),15,65);
  String selected="aucun";
  if(command.selected!=null) {Hit h=command.selected;selected="#"+h.id.substring(h.id.lastIndexOf('_')+1)+" "+h.type+" "+h.colorName;}
  text("Objet source : "+selected+" | destination : "+command.x+", "+command.y,15,86);
  text("Attente : "+(state==FSM.IDLE?"nouvelle commande":state==FSM.WAIT_RESULT?"resultat palette":command.missing()),15,105,425,65);
  text(feedback,15,179,425,60);
  publishPresentation();
}
void clearCommand(String reason,long now) {
  command=new FusionCommand(now);state=FSM.IDLE;pointings.clear();report(reason);
  if(!discoveryActive&&reason.equals("Commande annulee"))speakFeedback("cancel","Commande annulée.");
  if(!discoveryActive&&reason.equals("Commande incomplete expiree"))speakFeedback("expired","Commande incomplète, délai expiré.");
  if(reason.startsWith("Pas de resultat palette"))speakFeedback("paletteTimeout","La palette ne répond pas. Vérifiez le résultat à l'écran.");
}
void recalculate(){state=command.ready()?FSM.READY:FSM.COLLECTING;}
void startAction(String action,String modality,long now) {
  if(!command.action.isEmpty()&&!command.action.equals(action))clearCommand("Changement d'action : nouvelle commande",now);
  command.action=action;command.actionSource=modality;ensureSource();
  if(action.equals("MOVE")){
    if(!command.source.requested)requestDesignation(command.source,now);
    if(!command.destination.requested)requestDesignation(command.destination,now);
  }
  if(action.equals("DELETE")&&!command.source.requested)requestDesignation(command.source,now);
}
void tick(long now) {
  pointings.removeIf(p->p.used||now-p.time>associationDelay());
  if(state==FSM.WAIT_RESULT) {
    if(now-sentAt>=ACK_MS)clearCommand("Pas de resultat palette : execution inconnue, pas de reessai",now);
    return;
  }
  for(Designation d:designations())if(d.requested&&d.point==null&&d.time>=0&&now-d.time>associationDelay()){
    d.time=-1;report("Designation expiree : redire "+d.role+" puis cliquer");
  }
  if(state==FSM.READY&&now-command.lastActivity>=READY_DELAY_MS)executeCommand(now);
  else if(state==FSM.COLLECTING&&now-command.lastActivity>=(discoveryActive?120000:INCOMPLETE_MS))clearCommand("Commande incomplete expiree",now);
}
void executeCommand(long now) {
  if(state==FSM.IDLE)return; // Valider apres un succes ne remplace pas le feedback.
  if(!command.ready()){report("Incomplete : "+command.missing());speakMissingFeedback(true);return;}
  command.requestId=session+"_"+(++sequence);state=FSM.WAIT_RESULT;sentAt=now;
  String message="Fusion "+(command.action.equals("DELETE")?"Delete":command.action.equals("MOVE")?"Move":"Create")+" Request="+command.requestId;
  if(command.action.equals("MOVE")||command.action.equals("DELETE"))message+=" Object="+command.selected.id;
  else message+=" Type="+command.shape+" Color="+command.colorName;
  emit(command.action.equals("DELETE")?message:message+" X="+command.x+" Y="+command.y);
}
void receive(BusEvent e) {
  println("RECU "+e.source+" : "+e.text);
  try {
    if(e.source.equals("Palette")&&e.text.startsWith("Palette Guide=")){
      discoveryActive=field(e.text,"Guide").equals("ON");
      if(!field(e.text,"KeepCommand").equals("1"))clearCommand("Parcours de decouverte",e.time);
      clarification="";lastPresentation="";return;
    }
    if(e.source.equals("Palette")&&e.text.equals("Palette Status")){lastPresentation="";return;}
    if(e.source.equals("SpeechAgent")&&e.text.equals("sra5 Event=Speech_Rejected Kind=AMBIGUOUS")){
      clearCommand("Phrase ambigue",e.time);clarification="Phrase ambigue : redis une commande avec une seule forme.";
      if(!discoveryActive)speakFeedback("clarify","Quelle forme voulez-vous créer ? Répétez une commande précise.");return;
    }
    if(e.text.startsWith("Palette Result ")&&e.source.equals("Palette")){
      if(state==FSM.WAIT_RESULT&&field(e.text,"Request").equals(command.requestId)){
        String action=command.action;
        if(!discoveryActive)speakFeedback("result:"+command.requestId,field(e.text,"Status").equals("OK")?
          (action.equals("DELETE")?"Objet effacé.":action.equals("MOVE")?"Objet déplacé.":"Objet créé."):"La commande a échoué dans la palette.");
        clearCommand(field(e.text,"Status").equals("OK")?(action.equals("DELETE")?"Objet efface":action.equals("MOVE")?"Objet deplace":"Objet cree")+" sur la palette":"Erreur palette : "+field(e.text,"Reason"),e.time);
      }
      return;
    }
    if(state==FSM.WAIT_RESULT)return;
    if(e.text.startsWith("sra5 Parsed=")){voice(e);return;}
    if(e.source.equals("OneDollarIvy")&&(e.text.startsWith("OneDollarIvy Template=")||e.text.startsWith("NDollarIvy Template="))){gesture(e);return;}
    if(e.source.equals("Palette")&&e.text.startsWith("Palette Point "))receivePoint(e);
  }catch(Exception error){report("Message ignore : "+error.getMessage());}
}
String shape(String token) {
  if(token.equals("CIRCLE")||token.equals("RECTANGLE")||token.equals("TRIANGLE")||token.equals("DIAMOND"))return token;
  return "";
}
void gesture(BusEvent e)throws Exception {
  float score=number(field(e.text,"Confidence"));if(!Float.isFinite(score)||score<=.70||score>1)return;
  String name=java.net.URLDecoder.decode(field(e.text,"Template"),"UTF-8").toLowerCase(java.util.Locale.ROOT);
  String concept="";int expected=0;
  if(name.equals("circle")||name.equals("cercle")){concept="CIRCLE";expected=1;}
  if(name.equals("triangle")){concept="TRIANGLE";expected=3;}
  if(name.equals("carre")){concept="RECTANGLE";expected=4;}
  if(name.equals("losange")){concept="DIAMOND";expected=4;}
  if(name.equals("deplacer")){concept="MOVE";expected=2;}
  if(concept.isEmpty())return;
  if(e.text.startsWith("NDollarIvy")){int strokes=Integer.parseInt(field(e.text,"Strokes"));if(strokes<1||strokes>4)return;}
  else if(expected!=1)return;
  if(concept.equals("MOVE"))startAction("MOVE","GESTURE",e.time);
  else {command.shape=concept;command.shapeSource="GESTURE";command.shapeTime=e.time;ensureSource();}
  command.lastActivity=e.time;associatePoints(e.time);recalculate();report("Geste : "+concept+" ; "+command.missing());speakMissingFeedback(false);
}
