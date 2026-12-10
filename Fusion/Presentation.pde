// Etat observable pour la fenetre unique ; aucune regle de fusion n'est dupliquee.
String lastPresentation="",clarification="";
String currentPrompt() {
  if(!clarification.isEmpty())return clarification;
  if(state==FSM.IDLE)return "Dis ce que tu veux creer, deplacer ou effacer, puis pointe sur le tableau.";
  if(state==FSM.WAIT_RESULT)return "Execution sur la palette...";
  if(command.sourceProblem.contains("ambigue")||command.colorProblem.contains("ambigue"))return "Plusieurs objets correspondent : precise la couleur ou la forme.";
  if(command.action.isEmpty())return command.shape.isEmpty()?"Je n'ai pas compris l'action. Dis Cree ou Deplace.":"Forme reconnue. Dis Cree pour la creer, ou Deplace pour deplacer un objet.";
  if(command.action.equals("CREATE")&&command.shape.isEmpty())return "Quelle forme veux-tu creer ?";
  if(command.action.equals("MOVE")&&!command.source.requested)return "Dis quel objet tu veux deplacer.";
  if(!command.sourceProblem.isEmpty())return command.action.equals("DELETE")?"Aucun objet correspondant. Clique sur le bon objet, ou precise sa forme et sa couleur.":"Aucun objet correspondant : redis cet objet, puis clique dedans.";
  if(!command.colorResolved&&command.colorReference.point!=null)return "Couleur introuvable : designe un objet isole ou dis rouge, vert ou bleu.";
  for(Designation d:designations())if(d.requested&&d.point==null){
    if(d.time<0){
      if(d==command.source)return "Redis cet objet, puis clique sur l'objet a deplacer.";
      if(d==command.colorReference)return "Redis de cette couleur, puis clique sur l'objet de reference.";
      return "Redis ici, puis clique sur sa destination.";
    }
    if(d==command.source)return command.action.equals("DELETE")?"Clique sur l'objet a effacer. Un seul objet sera efface.":"Clique sur l'objet a deplacer.";
    if(d==command.colorReference)return "Clique sur l'objet dont tu veux copier la couleur.";
    return "Clique sur sa destination.";
  }
  if(!command.colorResolved)return "Precise la couleur ou designe un objet isole.";
  if(command.modalityCount()<2)return command.action.equals("CREATE")&&!command.shape.isEmpty()?"Clique sur le tableau pour placer la forme.":"Complete avec un geste ou un pointage.";
  if(command.ready())return "Commande comprise : execution en cours.";
  return "Complete la commande : "+command.missing();
}
void publishPresentation(){
  String message="Fusion State="+state+" Prompt="+java.net.URLEncoder.encode(currentPrompt(),java.nio.charset.StandardCharsets.UTF_8)
    +" Action="+(command.action.isEmpty()?"_":command.action)+" Shape="+(command.shape.isEmpty()?"_":command.shape)
    +" Color="+command.colorName+" ShapeSource="+(command.shapeSource.isEmpty()?"_":command.shapeSource)
    +" ColorMode="+command.colorMode+" ColorPoint="+(command.colorReference.point==null?0:1)+" ColorResolved="+(command.colorResolved?1:0)
    +" Source="+(command.selected==null?"_":command.selected.id)+" SourcePoint="+(command.source.point==null?0:1)
    +" DestinationPoint="+(command.destination.point==null?0:1);
  if(!message.equals(lastPresentation)){emit(message);lastPresentation=message;}
}
