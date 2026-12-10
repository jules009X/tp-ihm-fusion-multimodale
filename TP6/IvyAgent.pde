import fr.dgac.ivy.*;
import java.util.concurrent.ConcurrentLinkedQueue;
class Evenement {
  String agent,texte;
  Evenement(String a,String t){agent=a;texte=t;}
}
Ivy bus;
final String adresseBus=System.getProperty("tp6.bus","239.255.0.2:2010");
ConcurrentLinkedQueue<Evenement> boite=new ConcurrentLinkedQueue<Evenement>();
void ouvrirBus()throws Exception {
  bus=new Ivy("FissionTP6","FissionTP6 is ready",null);bus.start(adresseBus);
  bus.bindMsg("^((?:ppilot5 Answer=|Braille_display Characters_displayed=).*)$",new IvyMessageListener(){
    public void receive(IvyClient client,String[] args){boite.offer(new Evenement(client.getApplicationName(),args[0]));}
  });
}
void envoyer(String texte){
  println("ENVOI "+texte);
  try{if(bus!=null)bus.sendMsg(texte);}catch(IvyException e){println("Erreur Ivy : "+e);}
}
