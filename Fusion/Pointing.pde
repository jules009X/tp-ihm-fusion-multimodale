// Les trois roles partagent une seule reserve de clics, consommes une seule fois.
void requestDesignation(Designation d,long time) { d.request(time,++designationSequence);d.modality="VOICE"; }
void ensureSource() {
  if(command.action.equals("MOVE")&&!command.shape.isEmpty()
    &&(!command.source.requested||(command.source.point==null&&command.source.time<0))) {
    requestDesignation(command.source,command.shapeTime);command.source.modality=command.shapeSource;
  }
}
ArrayList<Designation> designations() {
  ArrayList<Designation> list=new ArrayList<Designation>();
  list.add(command.source);list.add(command.colorReference);list.add(command.destination);
  java.util.Collections.sort(list,(a,b)->Long.compare(a.order,b.order));return list;
}
void associatePoints(long now) {
  // Pour deplacer, une repetition de selection n'est pas une destination.
  // La source doit contenir l'objet demande ; le dernier vrai point de depot gagne.
  if(command.action.equals("MOVE")&&!command.colorReference.requested){
    associateMovePoints(now);resolveReferences();return;
  }
  // Une phrase complete de creation peut etre suivie d'un clic de placement,
  // sans imposer le mot « ici ». La copie de couleur garde ses roles explicites.
  if(command.action.equals("CREATE")&&!command.shape.isEmpty()&&command.shapeSource.equals("VOICE")
    &&!command.destination.requested&&!command.source.requested&&!command.colorReference.requested){
    for(Pointing p:pointings)if(!p.used&&Math.abs(p.time-now)<=associationDelay()){
      requestDesignation(command.destination,now);command.destination.modality="POINT";break;
    }
  }
  for(Designation d:designations()) {
    if(!d.requested||d.point!=null||d.time<0)continue;
    for(Pointing p:pointings) {
      if(!p.used&&Math.abs(p.time-d.time)<=associationDelay()) {
        d.point=p;p.used=true;command.lastActivity=now;break;
      }
    }
  }
  resolveReferences();
}
boolean moveHit(Pointing p){
  for(Hit h:p.hits){
    if(!command.shape.isEmpty()&&!h.type.equals(command.shape))continue;
    if(command.colorMode.equals("LITERAL")&&!h.colorName.equals(command.colorName))continue;
    return true;
  }
  return false;
}
void associateMovePoints(long now){
  Designation source=command.source,destination=command.destination;
  if(source.requested&&source.time>=0&&source.point==null){
    for(Pointing p:pointings)if(!p.used&&Math.abs(p.time-source.time)<=associationDelay()&&moveHit(p)){
      source.point=p;p.used=true;command.lastActivity=now;
      if(destination.requested&&destination.point==null&&destination.time>=0)destination.time=Math.max(destination.time,now);
      break;
    }
  }
  if(source.point==null||!destination.requested||destination.time<0)return;
  Pointing latest=null;
  for(Pointing p:pointings){
    if(p.used||p.time<=source.point.time||Math.abs(p.time-destination.time)>associationDelay())continue;
    if(destination.point!=null&&p.time<=destination.point.time)continue;
    boolean sameSelection=Math.abs(p.x-source.point.x)<=4&&Math.abs(p.y-source.point.y)<=4&&moveHit(p);
    if(sameSelection&&(p.time<destination.time||p.time-source.point.time<=400))continue;
    if(latest==null||p.time>latest.time)latest=p;
  }
  if(latest!=null){destination.point=latest;latest.used=true;command.lastActivity=now;}
}
void resolveReferences() {
  command.colorResolved=!command.colorMode.equals("REFERENCE");
  command.colorProblem="";
  if(command.colorMode.equals("REFERENCE")&&command.colorReference.point!=null) {
    ArrayList<Hit> hits=command.colorReference.point.hits;
    if(hits.size()==1) { command.colorName=hits.get(0).colorName;command.colorResolved=true; }
    else command.colorProblem=hits.isEmpty()?"aucun objet couleur : redire cette couleur et recliquer"
      :"couleur ambigue : redire cette couleur et cliquer un objet isole, ou dire rouge/vert/bleu";
  }
  command.selected=null;command.sourceProblem="";
  if(command.source.point!=null) {
    ArrayList<Hit> candidates=new ArrayList<Hit>();
    for(Hit h:command.source.point.hits) {
      if(!command.shape.isEmpty()&&!h.type.equals(command.shape))continue;
      if(!command.colorMode.equals("DEFAULT")&&command.colorResolved&&!h.colorName.equals(command.colorName))continue;
      candidates.add(h);
    }
    if(candidates.size()==1)command.selected=candidates.get(0);
    else command.sourceProblem=candidates.isEmpty()?"aucun objet source : preciser ou redire cet objet et recliquer"
      :"source ambigue ("+candidates.size()+") : preciser forme ou couleur";
  }
  if(command.destination.point!=null) {command.x=command.destination.point.x;command.y=command.destination.point.y;}
}
void receivePoint(BusEvent e) {
  int x=Integer.parseInt(field(e.text,"X")),y=Integer.parseInt(field(e.text,"Y"));
  if(x<0||y<0||x>=800||y>=600){report("Point hors palette ignore");return;}
  Pointing p=new Pointing(x,y,e.time);String hits=field(e.text,"Hits");
  if(!hits.equals("_")&&!hits.isEmpty())for(String entry:hits.split(",")) {
    String[] values=entry.split(":");
    if(values.length!=3||!values[0].matches("[A-Za-z0-9_-]+")||shape(values[1]).isEmpty()
      ||!java.util.Arrays.asList("RED","GREEN","BLUE").contains(values[2]))throw new IllegalArgumentException("Hits invalide");
    p.hits.add(new Hit(values[0],values[1],values[2]));
  }
  if(command.action.equals("DELETE")&&command.source.point!=null&&command.selected==null)
    requestDesignation(command.source,e.time); // un clic manque peut etre repris sans redire toute la phrase
  if(discoveryActive&&command.colorReference.point!=null&&!command.colorResolved)
    command.colorReference.request(e.time,command.colorReference.order); // reprendre le meme role avant la destination
  pointings.add(p);associatePoints(e.time);
  if(state!=FSM.IDLE) {recalculate();report(command.missing());speakMissingFeedback(false);}
}
