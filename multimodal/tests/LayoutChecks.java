import processing.awt.PGraphicsJava2D;
public class LayoutChecks {
 static class View extends UnifiedApp {
  @Override public void emit(String message){} // verification visuelle sans bus ni fenetre
  @Override void previews(){}
 }
 public static void main(String[] args){
  for(String state:new String[]{"welcome","help","details","intro","guide","copie","suppression","fin"}){
   View app=new View();app.width=820;app.height=640;
   PGraphicsJava2D graphics=new PGraphicsJava2D();graphics.setParent(app);graphics.setPrimary(false);graphics.setSize(820,640);app.g=graphics;
   graphics.beginDraw();app.textFont(app.createFont("SansSerif",16));
   app.welcome=state.equals("welcome");app.help=state.equals("help");app.details=state.equals("details");
   if(state.equals("intro"))app.guide.start(false);
   if(state.equals("guide")||state.equals("copie")||state.equals("suppression")){
    app.guide.start(true);app.guide.step=state.equals("guide")?DiscoveryGuide.Step.SOURCE:state.equals("copie")?DiscoveryGuide.Step.COPY_REFERENCE:DiscoveryGuide.Step.DELETE_POINT;
    app.guide.object="preview";app.guide.square="square";
    Palette.Forme shape=app.makeShape("DIAMOND","GREEN",new java.awt.Point(620,140));shape.id="preview";app.formes.add(shape);
    Palette.Forme square=app.makeShape("RECTANGLE","RED",new java.awt.Point(120,180));square.id="square";app.formes.add(square);
   }
   if(state.equals("fin")){app.guide.start(true);app.guide.step=DiscoveryGuide.Step.DONE;}
   app.draw();graphics.endDraw();graphics.save(args[0]+"/"+state+"-checked.png");graphics.dispose();
   System.out.println("RENDERED "+state+" 820x640");
  }
 }
}
