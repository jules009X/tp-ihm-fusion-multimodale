import fr.dgac.ivy.Ivy;
import fr.dgac.ivy.IvyClient;
import fr.dgac.ivy.IvyApplicationAdapter;
import java.io.*;
import java.nio.charset.StandardCharsets;

// Passerelle stdio : Swift conserve l'audio, ce processus reutilise Ivy Java.
public class IvyBridge {
  static synchronized void output(String message) { System.out.println(message);System.out.flush(); }
  public static void main(String[] args) throws Exception {
    System.setOut(new PrintStream(System.out,true,StandardCharsets.UTF_8));
    // En mode lanceur : deux FIFO locaux, sans acces reseau depuis le bundle audio.
    InputStream rawInput=System.in;
    if(args.length==2){
      rawInput=new FileInputStream(args[0]);
      System.setOut(new PrintStream(new FileOutputStream(args[1]),true,StandardCharsets.UTF_8));
    }
    Ivy bus=new Ivy("SpeechAgent","SpeechAgent ready",new IvyApplicationAdapter(){
      public void connect(IvyClient client){output("CONNECTED\t"+client.getApplicationName());}
      public void disconnect(IvyClient client){output("DISCONNECTED\t"+client.getApplicationName());}
    });
    bus.bindMsg("^(SpeechAgent (?:Suspend|Resume) Request=[A-Za-z0-9_-]+)$",
      (client,values)->output("MESSAGE\t"+client.getApplicationName()+"\t"+values[0]));
    bus.bindMsg("^(SpeechLab (?:Status|Microphone=(?:ON|OFF)|Device=[0-9]+))$",
      (client,values)->{if(client.getApplicationName().equals("Palette"))output("MESSAGE\tPalette\t"+values[0]);});
    Runtime.getRuntime().addShutdownHook(new Thread(bus::stop));
    bus.start("239.255.0.1:2010");output("READY\t239.255.0.1:2010");
    try(BufferedReader input=new BufferedReader(new InputStreamReader(rawInput,StandardCharsets.UTF_8))){
      String line;
      while((line=input.readLine())!=null){
        if(!line.startsWith("SEND\t"))continue;
        String message=line.substring(5);
        if(!message.startsWith("sra5 ")&&!message.startsWith("SpeechAgent "))continue;
        try{int count=bus.sendMsg(message);output("SENT\t"+count+"\t"+message);}
        catch(Exception e){output("ERROR\t"+e);}
      }
    }finally{bus.stop();}
    System.exit(0);
  }
}
