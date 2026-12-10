import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.concurrent.TimeUnit;
public class SpeechOutputChecks {
  static void check(String label,boolean good){if(!good)throw new AssertionError(label);System.out.println("PASS "+label);}
  public static void main(String[] args)throws Exception{
    SpeechOutput linux=new SpeechOutput("Linux",args[0]);
    check("voix francaise Linux",linux.linux&&!linux.windows&&linux.voice.equals("fr"));
    String text="Objet créé. Couleur copiée. --help ; $(texte littéral)";
    Process p=linux.start(text);check("processus termine",p.waitFor(3,TimeUnit.SECONDS)&&p.exitValue()==0);
    String capture=Files.readString(Path.of(args[0]+".capture"),StandardCharsets.UTF_8);
    check("arguments fixes et texte UTF-8 sur stdin",capture.equals("-v\nfr\n-b\n1\n--stdin\nTEXT:\n"+text+"\n"));
    try{new SpeechOutput("Linux",args[1]);throw new AssertionError("voix absente acceptee");}
    catch(java.io.IOException e){check("erreur voix absente explicite",e.getMessage().contains("Aucune voix francaise"));}
    try{new SpeechOutput("Linux",args[0]+"-absent");throw new AssertionError("programme absent accepte");}
    catch(java.io.IOException e){check("erreur programme absent explicite",e.getMessage().contains("installer espeak-ng"));}
    SpeechOutput slow=new SpeechOutput("Linux",args[2]);Process speaking=slow.start("Test d’arret");
    speaking.destroy();check("arret du processus de synthese",speaking.waitFor(3,TimeUnit.SECONDS));
    if(System.getProperty("os.name").toLowerCase().contains("mac")){
      SpeechOutput mac=new SpeechOutput();check("voix Mac toujours trouvee",!mac.linux&&!mac.windows&&!mac.voice.isEmpty());
    }
    System.out.println("PLATFORM TTS ALL PASS (commande Linux simulee, aucune audition Linux revendiquee)");
  }
}
