import java.util.*;
public class FusionChecks {
 static class Engine extends Fusion {
  List<String> messages=new ArrayList<>();int np=0;long clock=0;
  Engine(){command=new FusionCommand(0);}
  @Override public void emit(String m){messages.add(m);}
  void voice(String concepts){receive(new BusEvent("SpeechAgent","sra5 Parsed='"+concepts+"' Confidence=NA NP="+(++np)+" Num_A=0 Engine=FasterWhisper Policy=FW_LOCAL_V1 Quality=PASS LogProb=-0.3 NoSpeech=0.01 Compression=0.8",clock+=10));}
  void point(int x,int y,String hits){receive(new BusEvent("Palette","Palette Point X="+x+" Y="+y+" Hits="+hits,clock+=10));}
  void gesture(){receive(new BusEvent("OneDollarIvy","NDollarIvy Template=triangle Confidence=0.92 Strokes=1",clock+=10));}
  void finish(){tick(clock+300);}
  long sent(String type){return messages.stream().filter(s->s.startsWith("Fusion "+type+" ")).count();}
 }
 static void check(String label,boolean good){if(!good)throw new AssertionError(label);System.out.println("PASS "+label);}
 public static void main(String[] args){
  Engine f=new Engine();f.voice("CREATE DIAMOND GREEN");f.finish();check("phrase seule ne cree pas",f.sent("Create")==0);
  f.point(180,200,"_");f.finish();check("voix plus clic sans ici ni valider",f.sent("Create")==1&&f.messages.stream().anyMatch(s->s.contains("Type=DIAMOND Color=GREEN X=180 Y=200")));
  f.finish();f.point(180,200,"_");f.finish();check("pas de double creation",f.sent("Create")==1);
  f=new Engine();f.point(30,40,"_");f.voice("CREATE DIAMOND GREEN");f.finish();check("clic avant fin transcription",f.sent("Create")==1);
  f=new Engine();f.voice("MOVE THIS_OBJECT HERE");f.point(100,160,"objet_1:DIAMOND:GREEN");f.finish();check("source seule ne deplace pas",f.sent("Move")==0);
  f.point(500,350,"_");f.finish();check("deplacement naturel exact",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.contains("Object=objet_1 X=500 Y=350")));
  f=new Engine();f.gesture();f.voice("BLUE");f.finish();check("forme et couleur sans action ne creent pas",f.sent("Create")==0);
  f.voice("CREATE");f.finish();check("voix plus geste sans valider",f.sent("Create")==1);
  f=new Engine();f.voice("CREATE DIAMOND GREEN");f.voice("CANCEL");f.point(1,2,"_");f.finish();check("annulation conservee",f.sent("Create")==0);
  f=new Engine();f.voice("CREATE CIRCLE THIS_COLOR HERE");f.point(100,100,"couleur:DIAMOND:GREEN");f.finish();check("copie couleur attend destination",f.sent("Create")==0);
  f.point(300,400,"_");f.finish();check("copie couleur conservee",f.sent("Create")==1&&f.messages.stream().anyMatch(s->s.contains("Color=GREEN X=300 Y=400")));
  f=new Engine();f.voice("CREATE CIRCLE HERE THIS_COLOR");f.point(300,400,"_");f.point(100,100,"couleur:DIAMOND:GREEN");f.finish();check("ordre inverse localisation couleur",f.sent("Create")==1&&f.messages.stream().anyMatch(s->s.contains("Color=GREEN X=300 Y=400")));
  f=new Engine();f.voice("CREATE TRIANGLE BLUE HERE");f.receive(f.new BusEvent("SpeechAgent","sra5 Event=Speech_Rejected Kind=AMBIGUOUS",f.clock+=10));f.point(1,2,"_");f.finish();check("ambiguite demande precision sans creation",f.sent("Create")==0&&!f.clarification.isEmpty());
  f=new Engine();f.voice("DELETE RECTANGLE BLUE");f.finish();check("suppression attend pointage",f.sent("Delete")==0);
  f.point(5,6,"rouge:RECTANGLE:RED");f.finish();check("mauvaise couleur non effacee",f.sent("Delete")==0);
  f.point(8,9,"bleu:RECTANGLE:BLUE");f.finish();check("suppression apres reprise du clic",f.sent("Delete")==1&&f.messages.stream().anyMatch(s->s.startsWith("Fusion Delete ")&&s.endsWith("Object=bleu")));
  f.finish();check("une seule suppression",f.sent("Delete")==1);
  f=new Engine();f.voice("DELETE BLUE");f.point(5,6,"a:RECTANGLE:BLUE,b:CIRCLE:BLUE");f.finish();check("suppression ambigue bloquee",f.sent("Delete")==0);
  f.voice("RECTANGLE");f.finish();check("precision de forme cible un seul objet",f.sent("Delete")==1&&f.command.selected.id.equals("a"));
  f=new Engine();f.voice("DELETE THIS_OBJECT HERE");f.point(5,6,"a:DIAMOND:GREEN");f.finish();check("efface ici attend un seul clic",f.sent("Delete")==1);
  f=new Engine();f.voice("DELETE THIS_OBJECT");f.voice("CANCEL");f.point(5,6,"a:DIAMOND:GREEN");f.finish();check("suppression annulable avant pointage",f.sent("Delete")==0);
  f=new Engine();f.point(412,143,"carre:RECTANGLE:RED");f.point(412,143,"carre:RECTANGLE:RED");f.point(737,65,"_");f.point(737,65,"_");f.voice("MOVE RECTANGLE RED HERE");f.finish();
  check("reproduction journal : clics repetes puis voix, destination 737 65 conservee",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.startsWith("Fusion Move ")&&s.endsWith("X=737 Y=65")));
  f=new Engine();f.point(412,143,"carre:RECTANGLE:RED");f.point(412,143,"carre:RECTANGLE:RED");f.voice("MOVE RECTANGLE RED HERE");f.finish();check("double selection seule ne devient pas destination",f.sent("Move")==0);
  f.point(25,570,"_");f.finish();check("destination suivante acceptee apres selection repetee",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.endsWith("X=25 Y=570")));
  f=new Engine();f.voice("MOVE");f.point(200,150,"forme:CIRCLE:BLUE");f.point(700,100,"_");f.point(10,590,"_");f.finish();check("dernier clic avant execution remplace la destination",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.endsWith("X=10 Y=590")));
  f=new Engine();f.voice("MOVE THIS_OBJECT HERE");f.point(100,160,"forme:DIAMOND:GREEN");f.point(800,610,"_");f.finish();check("point hors limites ne deplace rien",f.sent("Move")==0);f.point(799,599,"_");f.finish();check("angle interieur accepte",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.endsWith("X=799 Y=599")));
  f=new Engine();f.voice("MOVE THIS_OBJECT HERE");f.clock=4000;f.point(100,160,"forme:DIAMOND:GREEN");f.tick(6000);f.clock=6500;f.point(400,200,"_");f.finish();check("temps de pointage destination compte depuis selection source",f.sent("Move")==1&&f.messages.stream().anyMatch(s->s.endsWith("X=400 Y=200")));
 }
}
