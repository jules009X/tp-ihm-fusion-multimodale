// Retours vocaux uniquement : ne change ni la FSM ni les regles temporelles.
String lastVoiceKey="";
long lastVoiceTime=-10000;
void speakFeedback(String key,String text) {
  long now=millis();
  if(key.equals(lastVoiceKey)&&now-lastVoiceTime<6000)return;
  lastVoiceKey=key;lastVoiceTime=now;
  // Ivy Java 1.2.18 utilise des indices octets/caracteres incompatibles avec UTF-8.
  // Texte ASCII sur le bus ; TTSAgent restitue les accents des retours connus.
  String wire=java.text.Normalizer.normalize(text,java.text.Normalizer.Form.NFD).replaceAll("\\p{M}","");
  emit("ppilot5 Say="+wire);
}
void speakMissingFeedback(boolean explicitValidation) {
  if(discoveryActive)return; // la fenetre prononce l'unique consigne du guide
  if(command.sourceProblem.contains("ambigue")||command.colorProblem.contains("ambigue")) {
    speakFeedback("ambiguity","Plusieurs objets correspondent. Précisez la couleur ou la forme.");return;
  }
  if(command.action.equals("MOVE")&&!command.source.requested) {
    speakFeedback("source","Quel objet souhaitez-vous déplacer ?");return;
  }
  for(Designation d:designations())if(d.requested&&d.point==null) {
    if(d==command.source)speakFeedback("source:"+command.action,command.action.equals("DELETE")?"Cliquez sur l'objet à effacer.":"Quel objet souhaitez-vous déplacer ?");
    else if(d==command.colorReference)speakFeedback("colorReference","Indiquez l'objet dont vous souhaitez copier la couleur.");
    else speakFeedback("destination","Indiquez la destination.");
    return;
  }
  if(explicitValidation)speakFeedback("incomplete","Commande incomplète.");
}
