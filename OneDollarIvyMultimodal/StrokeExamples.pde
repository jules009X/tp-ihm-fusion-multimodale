/* References geometriques supplementaires : plusieurs articulations, memes noms.
 * Ce fichier enrichit seulement les modeles. Normalisation/comparaison restent celles du $N.
 * Les exemples sont reconstruits apres import et ne modifient pas le JSON personnel.
 */
Point[] examplePath(float[][] vertices) {
  ArrayList<Point> points=new ArrayList<Point>();
  for(int j=0;j<vertices.length-1;j++)for(int i=0;i<24;i++) {
    float t=i/24.0;
    points.add(new Point(lerp(vertices[j][0],vertices[j+1][0],t),lerp(vertices[j][1],vertices[j+1][1],t)));
  }
  points.add(new Point(vertices[vertices.length-1][0],vertices[vertices.length-1][1]));
  return points.toArray(new Point[0]);
}
ArrayList<Point[]> splitExample(Point[] points,int count) {
  ArrayList<Point[]> strokes=new ArrayList<Point[]>();
  for(int i=0;i<count;i++)strokes.add(java.util.Arrays.copyOfRange(points,(points.length-1)*i/count,(points.length-1)*(i+1)/count+1));
  return strokes;
}
NDollarRecognizer.Multistroke findExampleModel(String name) {
  for(NDollarRecognizer.Multistroke m:nRecognizer.Models)if(m.Name.equals(name))return m;
  return null;
}
void appendExample(NDollarRecognizer.Multistroke model,ArrayList<Point[]> strokes) {
  model.Variants.addAll(nRecognizer.PrepareModel(model.Name,strokes,false).Variants);
}
void addStrokeExamples() {
  for(String name:new String[]{"cercle","circle","carre","triangle","losange","deplacer"}) {
    NDollarRecognizer.Multistroke model=findExampleModel(name);
    if(model==null||model.ExtraExamples)continue;
    if(name.equals("cercle")||name.equals("circle")) {
      Point[] circle=new Point[97];
      for(int i=0;i<circle.length;i++) { double a=2*Math.PI*i/96;circle[i]=new Point(190+(float)Math.cos(a)*80,145+(float)Math.sin(a)*80); }
      for(int count=2;count<=4;count++)appendExample(model,splitExample(circle,count));
    }
    if(name.equals("carre"))appendExample(model,splitExample(examplePath(new float[][]{{100,60},{280,60},{280,240},{100,240},{100,60}}),3));
    if(name.equals("triangle"))appendExample(model,splitExample(examplePath(new float[][]{{200,60},{300,240},{100,240},{200,60}}),2));
    if(name.equals("losange"))appendExample(model,splitExample(examplePath(new float[][]{{180,60},{260,145},{180,230},{100,145},{180,60}}),3));
    if(name.equals("deplacer")) {
      ArrayList<Point[]> arrow=new ArrayList<Point[]>();
      arrow.add(examplePath(new float[][]{{90,145},{300,145}}));
      arrow.add(examplePath(new float[][]{{235,90},{300,145}}));
      arrow.add(examplePath(new float[][]{{300,145},{235,200}}));appendExample(model,arrow);
    }
    model.ExtraExamples=true;
  }
  // Deux faux positifs mesures apres retrait du filtre : Z et etoile.
  // Une classe de rejet participe aux memes comparaisons, sans abaisser le seuil.
  NDollarRecognizer.Multistroke rejected=findExampleModel("NONE");
  if(rejected==null) {
    rejected=nRecognizer.PrepareModel("NONE",splitExample(examplePath(new float[][]{{100,80},{270,80},{100,220},{270,220}}),1),false);
    nRecognizer.Models.add(rejected);
  }
  if(!rejected.ExtraExamples) {
    appendExample(rejected,splitExample(examplePath(new float[][]{{180,50},{210,130},{290,130},{220,180},{250,260},{180,210},{110,260},{140,180},{70,130},{150,130},{180,50}}),1));
    rejected.ExtraExamples=true;
  }
  println("$N : articulations supplementaires chargees ; nombres de traits 1 a 4 autorises.");
}
