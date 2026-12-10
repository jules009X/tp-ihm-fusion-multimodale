import fr.dgac.ivy.*;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.regex.*;

final String IVY_ADDRESS = "239.255.0.1:2010";
Ivy bus;
String feedback = "Initialisation";
ConcurrentLinkedQueue<BusEvent> inbox = new ConcurrentLinkedQueue<BusEvent>();
class BusEvent {
  String source, sender, text; long time;
  BusEvent(IvyClient client, String message) {
    source=client.getApplicationName(); sender=client.toString(); text=message; time=millis();
  }
  BusEvent(String source,String message,long at){this.source=source;sender=source;text=message;time=at;}
}
void startIvy(String name, String subscription) {
  try {
    bus=new Ivy(name,name+" ready",new IvyApplicationAdapter() {
      public void connect(IvyClient c) { println("CONNECTE "+c.getApplicationName()); }
      public void disconnect(IvyClient c) { println("DECONNECTE "+c.getApplicationName()); }
    });
    bus.bindMsg(subscription,(client,values)->inbox.add(new BusEvent(client,values[0])));
    bus.start(IVY_ADDRESS); feedback="Ivy : "+IVY_ADDRESS;
  } catch(Exception e) { feedback="Erreur Ivy : "+e; println(feedback); }
}
void emit(String message) {
  try { println("ENVOI ["+bus.sendMsg(message)+"] "+message); }
  catch(Exception e) { feedback="Erreur envoi : "+e; println(feedback); }
}
String field(String text,String name) {
  Matcher m=Pattern.compile("(?:^|\\s)"+name+"=(?:'([^']*)'|\"([^\"]*)\"|(\\S+))").matcher(text);
  if(!m.find()) return "";
  return m.group(1)!=null?m.group(1):m.group(2)!=null?m.group(2):m.group(3);
}
float number(String value) { return Float.parseFloat(value.replace(',','.')); }
void report(String message) { feedback=message; println(message); }
void dispose() { if(bus!=null) bus.stop(); }
