/* Braille Display - (c) 19/10/2021, code fourni par Philippe Truillet.
 * Adaptation : affichage dans la fenêtre TP6, adresse commune configurable,
 * suppression des diacritiques combinants et limite cohérente de 10 caractères.
 * Source originale conservée dans reference/.
 */
class BrailleDisplay {
  Ivy bus;
  volatile String message="";
  PFont police;
  BrailleDisplay()throws Exception {
    police=loadFont("Braille3D-48.vlw");
    bus=new Ivy("Braille_display","Braille_display is ready",null);bus.start(adresseBus);
    bus.bindMsg("^Braille_display Text=(.*)$",new IvyMessageListener(){
      public void receive(IvyClient client,String[] args){
        if(!client.getApplicationName().equals("FissionTP6"))return;
        message=java.text.Normalizer.normalize(args[0],java.text.Normalizer.Form.NFKD).replaceAll("\\p{M}","").toUpperCase(java.util.Locale.ROOT);
        if(message.length()>10)message=message.substring(0,10);
        try{bus.sendMsg("Braille_display Characters_displayed="+message.length());}catch(IvyException e){println(e);}
      }
    });
  }
  void afficher(float x,float y,float w){
    fill(240,245,249);rect(x,y,w,115,8);fill(20);textFont(police,36);text(message,x+12,y+54);
    textFont(normal,14);fill(55);text("Code : "+(message.isEmpty()?"aucun attribut":message),x+12,y+90);
  }
  void fermer(){if(bus!=null)bus.stop();}
}
