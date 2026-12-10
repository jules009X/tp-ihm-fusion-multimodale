// Commande progressive ; source, couleur de reference et destination sont distinctes.
class FusionCommand {
  String action="",shape="",colorName="BLUE",shapeSource="",actionSource="";
  String colorMode="DEFAULT",requestId=""; // DEFAULT, LITERAL ou REFERENCE
  long shapeTime=-1,lastActivity;
  int x=400,y=300;
  Designation source=new Designation("cet objet"),colorReference=new Designation("cette couleur"),destination=new Designation("ici");
  Hit selected=null;
  boolean colorResolved=true;
  String sourceProblem="",colorProblem="";
  FusionCommand(long now) { lastActivity=now; }
  int modalityCount() {
    java.util.HashSet<String> modalities=new java.util.HashSet<String>();
    if(!actionSource.isEmpty())modalities.add(actionSource);
    if(!shapeSource.isEmpty())modalities.add(shapeSource);
    if(!colorMode.equals("DEFAULT"))modalities.add("VOICE");
    if(source.requested&&!source.modality.isEmpty())modalities.add(source.modality);
    if(destination.requested)modalities.add(destination.modality);
    if(source.point!=null||colorReference.point!=null||destination.point!=null)modalities.add("POINT");
    return modalities.size();
  }
  boolean ready() {
    if(!colorResolved||modalityCount()<2)return false;
    if(destination.requested&&destination.point==null)return false;
    if(action.equals("CREATE"))return !shape.isEmpty()&&!source.requested;
    if(action.equals("MOVE"))return source.requested&&selected!=null&&destination.requested&&destination.point!=null;
    if(action.equals("DELETE"))return source.requested&&selected!=null;
    return false;
  }
  String missing() {
    ArrayList<String> info=new ArrayList<String>();
    if(action.isEmpty())info.add("action CREATE, MOVE ou DELETE");
    if(action.equals("CREATE")&&shape.isEmpty())info.add("forme");
    if(action.equals("CREATE")&&source.requested)info.add("cet objet exige MOVE");
    if(action.equals("MOVE")) {
      if(!source.requested)info.add("cet objet ou forme + clic source");
      else if(selected==null)info.add(source.point==null?source.waiting():sourceProblem);
      if(!destination.requested)info.add("ici + clic destination");
    }
    if(action.equals("DELETE")&&selected==null)info.add(source.point==null?source.waiting():sourceProblem);
    if(!colorResolved)info.add(colorReference.point==null?colorReference.waiting():colorProblem);
    if(destination.requested&&destination.point==null)info.add(destination.waiting());
    if(modalityCount()<2)info.add("une seconde modalite semantique");
    return info.isEmpty()?"rien : execution automatique":String.join(" ; ",info);
  }
}
