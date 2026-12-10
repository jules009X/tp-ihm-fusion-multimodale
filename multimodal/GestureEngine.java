import fr.dgac.ivy.Ivy;
import java.io.File;
import java.util.ArrayList;
import java.util.List;

// Reutilise les classes compilees du sketch du professeur, sans les reecrire.
// Aucun appel a setup()/runSketch() : ce moteur n'ouvre aucune fenetre.
class GestureEngine extends OneDollarIvyMultimodal {
  private String directory;
  GestureEngine(String directory)throws Exception {
    this(directory,true);
  }
  GestureEngine(String directory,boolean connect)throws Exception {
    this.directory=directory;
    recognizer=new Recognizer();recognizer.Import();
    nRecognizer=new NDollarRecognizer();nStorage=new MultistrokeStorage(nRecognizer);
    nStorage.Import();addStrokeExamples();
    if(connect){bus=new Ivy("OneDollarIvy","OneDollarIvy is ready",null);
      bus.start(IVY_ADDRESS);ivyStarted=true;}
  }
  @Override public String sketchPath(){return directory==null?super.sketchPath():directory;}
  @Override public String sketchPath(String file){return directory==null?super.sketchPath(file):new File(directory,file).getAbsolutePath();}
  @Override public String dataPath(String file){return directory==null?super.dataPath(file):new File(new File(directory,"data"),file).getAbsolutePath();}
  @Override public processing.data.JSONObject loadJSONObject(String file){return processing.core.PApplet.loadJSONObject(new File(file));}
  @Override public boolean saveJSONObject(processing.data.JSONObject json,String file){return json.save(new File(file),null);}
  ArrayList<Point[]> convert(List<? extends List<float[]>> input){
    ArrayList<Point[]> output=new ArrayList<>();
    for(List<float[]> stroke:input){
      Point[] points=new Point[stroke.size()];
      for(int i=0;i<points.length;i++)points[i]=new Point(stroke.get(i)[0],stroke.get(i)[1]);
      output.add(points);
    }
    return output;
  }
  String recognize(List<? extends List<float[]>> input,boolean multi){
    ArrayList<Point[]> strokes=convert(input);
    if(strokes.isEmpty())return "Aucun trait valide";
    Result result=multi?nRecognizer.Recognize(strokes):recognizer.Recognize(strokes.get(0));
    if(!"NONE".equals(result.Name))sendRecognition(multi?"NDollarIvy":"OneDollarIvy",result,multi?strokes.size():0);
    return result.Name+" | "+String.format(java.util.Locale.US,"%.2f",result.Score);
  }
  boolean learn(String name,List<? extends List<float[]>> input,boolean multi){
    if(name.trim().isEmpty())return false;
    ArrayList<Point[]> strokes=convert(input);
    if(strokes.isEmpty())return false;
    if(multi){return nRecognizer.AddCustomTemplate(name,nRecognizer.PrepareModel(name,strokes,true));}
    return recognizer.AddTemplate(name,strokes.get(0))>0;
  }
  void save(boolean multi){if(multi)nStorage.Export();else recognizer.Export();}
  void reload(){recognizer.Import();if(nStorage.Import())addStrokeExamples();}
  void close(){if(bus!=null)bus.stop();}
}
