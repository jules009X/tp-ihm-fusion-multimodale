// Exception explicite pour Whisper : qualite acceptee, confiance non calibree.
// Aucun changement du seuil historique pour Apple Speech ou VocalSimulator.
boolean acceptedVoice(BusEvent e) {
  if(field(e.text,"Confidence").equals("NA")) {
    if(!e.source.equals("SpeechAgent")||!field(e.text,"Engine").equals("FasterWhisper")
      ||!field(e.text,"Policy").equals("FW_LOCAL_V1")||!field(e.text,"Quality").equals("PASS"))return false;
    float logp=number(field(e.text,"LogProb")),silence=number(field(e.text,"NoSpeech")),compression=number(field(e.text,"Compression"));
    return Float.isFinite(logp)&&Float.isFinite(silence)&&Float.isFinite(compression)
      &&logp>=-1&&logp<=0&&silence>=0&&silence<=.6&&compression>=0&&compression<=2.4;
  }
  float score=number(field(e.text,"Confidence"));
  return Float.isFinite(score)&&score>=.70&&score<=1;
}
