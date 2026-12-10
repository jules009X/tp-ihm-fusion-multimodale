import fr.dgac.ivy.Ivy;
import fr.dgac.ivy.IvyClient;
import java.util.concurrent.*;
import java.nio.charset.StandardCharsets;

// Synthese native dans un worker ; aucune attente audio dans Fusion.
public class TTSAgent {
  final SpeechOutput output;
  TTSAgent()throws Exception {output=new SpeechOutput();}
  final Ivy bus=new Ivy("TTSAgent","TTSAgent ready",null);
  final BlockingQueue<String> pending=new LinkedBlockingQueue<>();
  final ConcurrentHashMap<String,CompletableFuture<Void>> suspended=new ConcurrentHashMap<>();
  volatile Process speaking;volatile boolean running=true;volatile long generation=0;
  volatile String last="";long lastAt=0;
  String decodeWire(String text){
    // Ivy 1.2.18 confond offsets d'octets et de caracteres : reception 1 octet/caractere.
    try{return StandardCharsets.UTF_8.newDecoder().onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
      .decode(java.nio.ByteBuffer.wrap(text.getBytes(StandardCharsets.ISO_8859_1))).toString();}
    catch(java.nio.charset.CharacterCodingException e){return text;} // emetteur Latin-1
  }
  String spokenFrench(String text){
    return text.replaceAll("\\bcree\\b","créé").replaceAll("\\bdeplace\\b","déplacé")
      .replaceAll("\\befface\\b","effacé")
      .replaceAll("\\bdeplacer\\b","déplacer").replaceAll("\\bannulee\\b","annulée")
      .replaceAll("\\bincomplete\\b","incomplète").replaceAll("\\bdelai\\b","délai")
      .replaceAll("\\bexpire\\b","expiré").replaceAll("\\bechoue\\b","échoué")
      .replaceAll("\\brepond\\b","répond").replace("Precisez","Précisez").replace("Verifiez","Vérifiez").replace("ecran","écran");
  }
  synchronized void enqueue(String text){
    text=text.trim();long now=System.nanoTime();
    if(text.isEmpty()||text.length()>500)return;
    if(text.equals(last)&&now-lastAt<TimeUnit.SECONDS.toNanos(6))return;
    last=text;lastAt=now;pending.clear();pending.offer(text); // seul le retour le plus recent en attente
  }
  void emit(String text){try{System.out.println("ENVOI ["+bus.sendMsg(text)+"] "+text);}catch(Exception e){System.err.println("Erreur Ivy : "+e);}}
  void stop(){generation++;pending.clear();Process p=speaking;if(p!=null)p.destroy();}
  void speak(String text)throws Exception{
    String request=java.util.UUID.randomUUID().toString();long epoch=generation;
    boolean needsAck=!bus.getIvyClientsByName("SpeechAgent").isEmpty();
    CompletableFuture<Void> ack=new CompletableFuture<>();suspended.put(request,ack);
    boolean pauseRequested=false;
    try{
      if(needsAck){
        pauseRequested=true;emit("SpeechAgent Suspend Request="+request);
        try{ack.get(20,TimeUnit.SECONDS);}catch(TimeoutException e){emit("ppilot5 Answer=Error Reason=MicrophoneNotSuspended");return;}
      }
      if(epoch!=generation||!text.equals(last))return; // indication intermediaire devenue obsolete
      // Texte sur stdin : aucun shell et aucune interpretation des paroles comme options.
      Process p=output.start(text);speaking=p;
      if(epoch!=generation){p.destroy();return;}
      System.out.println("PAROLE : "+text);
      if(!p.waitFor(30,TimeUnit.SECONDS)){p.destroyForcibly();p.waitFor();emit("ppilot5 Answer=Error Reason=SayTimeout");}
      else if(epoch!=generation)emit("ppilot5 Answer=Stopped");
      else emit(p.exitValue()==0?"ppilot5 Answer=Finished":"ppilot5 Answer=Error Reason=SayFailed");
      Thread.sleep(350); // laisser finir la restitution avant de reouvrir le micro
    }finally{
      Process remaining=speaking;if(remaining!=null&&remaining.isAlive()){remaining.destroyForcibly();remaining.waitFor(2,TimeUnit.SECONDS);Thread.sleep(350);}
      speaking=null;suspended.remove(request);
      if(pauseRequested)emit("SpeechAgent Resume Request="+request);
    }
  }
  void run()throws Exception{
    bus.bindMsg("^ppilot5 Say=(.+)$",(client,values)->enqueue(spokenFrench(decodeWire(values[0]))));
    bus.bindMsg("^SpeechAgent Suspended Request=([A-Za-z0-9_-]+)$",(client,values)->{
      if(!client.getApplicationName().equals("SpeechAgent"))return;
      CompletableFuture<Void> ack=suspended.get(values[0]);if(ack!=null)ack.complete(null);
    });
    bus.bindMsg("^ppilot5 Command=(Stop|Quit)$",(client,values)->{stop();if(values[0].equals("Quit"))running=false;});
    Runtime.getRuntime().addShutdownHook(new Thread(()->{running=false;stop();bus.stop();}));
    bus.start("239.255.0.1:2010");System.out.println("TTSAgent : protocole ppilot5 Say, voix "+output.voice);
    while(running){String text=pending.poll(250,TimeUnit.MILLISECONDS);if(text!=null)try{speak(text);}catch(Exception e){System.err.println("Erreur synthese : "+e);emit("ppilot5 Answer=Error Reason=InternalError");}}
    bus.stop();
  }
  public static void main(String[] args)throws Exception{
    if(!java.nio.charset.Charset.defaultCharset().equals(StandardCharsets.ISO_8859_1))
      throw new IllegalStateException("Lancer TTSAgent avec -Dfile.encoding=ISO-8859-1 (compatibilite Ivy 1.2.18)");
    System.setOut(new java.io.PrintStream(System.out,true,StandardCharsets.UTF_8));
    System.setErr(new java.io.PrintStream(System.err,true,StandardCharsets.UTF_8));
    new TTSAgent().run();
  }
}
