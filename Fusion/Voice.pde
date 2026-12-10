String concepts(String input) {
  String s=java.text.Normalizer.normalize(input,java.text.Normalizer.Form.NFD).replaceAll("\\p{M}","")
    .toLowerCase(java.util.Locale.ROOT).trim();
  s=s.replace("de cette couleur","this_color").replace("cet objet","this_object").replace("cette forme","this_object")
    .replace("cetobjet","this_object").replace("creer un","create").replace("deplacer ce","move");
  StringBuilder out=new StringBuilder();
  for(String word:s.split("[\\s;,]+")) {
    if(word.equals("creer")) word="create";
    if(word.equals("deplacer")) word="move";
    if(word.equals("effacer")||word.equals("supprimer")) word="delete";
    if(word.equals("cercle")) word="circle";
    if(word.equals("carre")) word="rectangle";
    if(word.equals("losange")) word="diamond";
    if(word.equals("rouge")) word="red";
    if(word.equals("vert")) word="green";
    if(word.equals("bleu")) word="blue";
    if(word.equals("ici")) word="here";
    if(word.equals("valider")) word="validate";
    if(word.equals("annuler")) word="cancel";
    word=word.toUpperCase(java.util.Locale.ROOT);
    if(!java.util.Arrays.asList("CREATE","MOVE","DELETE","CIRCLE","RECTANGLE","TRIANGLE","DIAMOND","RED","GREEN","BLUE","HERE","THIS_OBJECT","THIS_COLOR","VALIDATE","CANCEL").contains(word))
      throw new IllegalArgumentException("Concept inconnu : "+word);
    if(out.length()>0) out.append(' '); out.append(word);
  }
  return out.toString();
}
void voice(BusEvent e) {
  if(!acceptedVoice(e)) return;
  String alt=field(e.text,"Num_A"),np=field(e.text,"NP");
  if(!alt.isEmpty()&&Integer.parseInt(alt)!=0) return;
  String words=concepts(field(e.text,"Parsed"));
  if(!np.isEmpty()&&Integer.parseInt(np)>0&&!heard.add(e.sender+":"+np)) return;
  clarification="";
  java.util.List<String> tokens=java.util.Arrays.asList(words.split(" "));
  if(tokens.contains("CANCEL")) {boolean pending=state!=FSM.IDLE;clearCommand("Commande annulee",e.time);emit("Fusion Event=CANCELLED Pending="+(pending?1:0));return;}
  boolean changed=false;
  for(String token:tokens) {
    if(token.equals("CREATE")||token.equals("MOVE")||token.equals("DELETE")){startAction(token,"VOICE",e.time);changed=true;}
    if(!shape(token).isEmpty()){
      command.shape=token;command.shapeSource="VOICE";command.shapeTime=e.time;ensureSource();changed=true;
    }
    if(token.equals("RED")||token.equals("GREEN")||token.equals("BLUE")){
      command.colorName=token;command.colorMode="LITERAL";command.colorReference.clear();changed=true;
    }
    if(token.equals("THIS_COLOR")){
      command.colorMode="REFERENCE";requestDesignation(command.colorReference,e.time);changed=true;
    }
    if(token.equals("THIS_OBJECT")){requestDesignation(command.source,e.time);changed=true;}
    if(token.equals("HERE")){requestDesignation(command.action.equals("DELETE")?command.source:command.destination,e.time);changed=true;}
  }
  if(changed){command.lastActivity=e.time;associatePoints(e.time);recalculate();report("Parole : "+words+" ; "+command.missing());speakMissingFeedback(false);}
  if(tokens.contains("VALIDATE"))executeCommand(e.time);
}
