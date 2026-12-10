import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.util.regex.*;

// Adaptateurs natifs : say (Mac), SAPI (Windows), espeak-ng (Linux).
class SpeechOutput {
  final boolean windows,linux;
  final String linuxExecutable;
  final String voice;
  final String script=System.getProperty("ihm.tts.script","TTSAgent/sapi.ps1");
  SpeechOutput() throws Exception {
    this(System.getProperty("os.name"),System.getProperty("ihm.tts.espeak","espeak-ng"));
  }
  // Parametres explicites pour tester l'adaptateur sans modifier l'OS de Java.
  SpeechOutput(String operatingSystem,String executable) throws Exception {
    String system=operatingSystem.toLowerCase(Locale.ROOT);
    windows=system.startsWith("windows");linux=system.contains("linux");linuxExecutable=executable;
    ProcessBuilder query;
    if(windows)query=powershell("-List");
    else if(linux)query=new ProcessBuilder(linuxExecutable,"--voices=fr");
    else if(system.contains("mac"))
      query=new ProcessBuilder("/usr/bin/say","-v","?");
    else throw new IOException("Systeme non pris en charge pour la synthese vocale : "+operatingSystem);
    Process p;
    try{p=query.redirectError(ProcessBuilder.Redirect.INHERIT).start();}
    catch(IOException error){if(linux)throw new IOException("Synthese Linux indisponible : installer espeak-ng (avec ses voix francaises).",error);throw error;}
    java.util.concurrent.CompletableFuture<byte[]> data=java.util.concurrent.CompletableFuture.supplyAsync(()->{
      try{return p.getInputStream().readAllBytes();}catch(IOException e){throw new java.io.UncheckedIOException(e);}
    });
    if(!p.waitFor(10,java.util.concurrent.TimeUnit.SECONDS)){p.destroyForcibly();throw new IOException("Recherche des voix expiree");}
    String output=new String(data.get(1,java.util.concurrent.TimeUnit.SECONDS),StandardCharsets.UTF_8);
    List<String> voices=new ArrayList<>();
    for(String line:output.split("\\R")){
      if(windows){if(!line.isBlank())voices.add(line.trim());}
      else if(linux){
        String[] fields=line.trim().split("\\s+");
        if(fields.length>=2&&fields[0].matches("\\d+")&&fields[1].matches("fr(?:-.*)?"))voices.add("fr");
      }
      else {Matcher m=Pattern.compile("^(.+?)\\s+fr_[A-Z]{2}\\s").matcher(line);if(m.find())voices.add(m.group(1).trim());}
    }
    if(p.exitValue()!=0||voices.isEmpty())throw new IOException(linux?"Aucune voix francaise espeak-ng disponible. Verifier espeak-ng --voices=fr et les donnees espeak-ng-data.":"Aucune voix francaise disponible. Installer une voix francaise dans les reglages du systeme.");
    voice=voices.contains("Thomas")?"Thomas":voices.get(0);
    System.out.println("Synthese "+(linux?"espeak-ng":windows?"SAPI":"say")+" : "+voice);
  }
  ProcessBuilder powershell(String... args)throws IOException {
    // Code fixe du fichier local ; voix et texte passent uniquement comme donnees.
    // -Command fonctionne aussi avec la politique Windows Restricted, sans la modifier.
    String code=Files.readString(Paths.get(script),StandardCharsets.UTF_8);
    String encoded=Base64.getEncoder().encodeToString(code.getBytes(StandardCharsets.UTF_16LE));
    ProcessBuilder builder=new ProcessBuilder("powershell.exe","-NoProfile","-NonInteractive","-EncodedCommand",encoded);
    builder.environment().put("IHM_TTS_LIST",args[0].equals("-List")?"1":"0");
    if(args.length==2)builder.environment().put("IHM_TTS_VOICE",args[1]);
    return builder;
  }
  Process start(String text)throws Exception {
    ProcessBuilder builder=linux?new ProcessBuilder(linuxExecutable,"-v",voice,"-b","1","--stdin"):
      windows?powershell("-Voice",voice):new ProcessBuilder("/usr/bin/say","-v",voice);
    Process p=builder.redirectOutput(ProcessBuilder.Redirect.INHERIT).redirectError(ProcessBuilder.Redirect.INHERIT).start();
    try(OutputStream stdin=p.getOutputStream()){stdin.write((text+"\n").getBytes(StandardCharsets.UTF_8));}
    catch(IOException error){p.destroyForcibly();throw error;}
    return p;
  }
}
