// Un clic est une information horodatee. used interdit son emploi dans deux roles.
class Hit {
  String id, type, colorName;
  Hit(String objectId,String shape,String name) { id=objectId;type=shape;colorName=name; }
}
class Pointing {
  int x,y; long time; boolean used=false;
  ArrayList<Hit> hits=new ArrayList<Hit>();
  Pointing(int px,int py,long at) { x=px;y=py;time=at; }
}
class Designation {
  String role,modality=""; boolean requested=false; long time=-1,order=0;
  Pointing point=null;
  Designation(String name) { role=name; }
  void request(long at,long position) { requested=true;time=at;order=position;point=null; }
  void clear() { requested=false;time=-1;point=null;modality=""; }
  String waiting() {
    return time<0?"redire "+role+" puis cliquer":"clic "+role;
  }
}
