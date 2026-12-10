// Guide des commandes courantes. Seuls les evenements reels valident les exercices.
class DiscoveryGuide {
  enum Step {OFF,INTRO,MIC,CREATE,PLACE,CREATED,MOVE,SOURCE,DESTINATION,MOVED,
    GESTURE_SPEAK,GESTURE_DRAW,GESTURE_CREATED,CANCEL_SPEAK,CANCEL,CANCELLED,
    SQUARE_SPEAK,SQUARE_PLACE,SQUARE_CREATED,COPY_SPEAK,COPY_REFERENCE,COPY_PLACE,COPIED,
    DELETE_SPEAK,DELETE_POINT,DONE}
  Step step=Step.OFF;
  String object="",square="",retry="";
  boolean listening=false,triangleRecognized=false;
  boolean active(){return step!=Step.OFF;}
  void start(boolean microphone){step=Step.INTRO;listening=microphone;object=square=retry="";triangleRecognized=false;}
  void quit(){step=Step.OFF;retry="";}
  boolean canContinue(){return step==Step.INTRO||step==Step.CREATED||step==Step.MOVED||step==Step.GESTURE_CREATED
    ||step==Step.CANCELLED||step==Step.SQUARE_CREATED||step==Step.COPIED;}
  void next(){
    switch(step){
      case INTRO:step=listening?Step.CREATE:Step.MIC;break;
      case CREATED:step=Step.MOVE;break;
      case MOVED:step=Step.GESTURE_SPEAK;break;
      case GESTURE_CREATED:step=Step.CANCEL_SPEAK;break;
      case CANCELLED:step=Step.SQUARE_SPEAK;break;
      case SQUARE_CREATED:step=Step.COPY_SPEAK;break;
      case COPIED:step=Step.DELETE_SPEAK;break;
      default:return;
    }
    retry="";
  }
  void microphone(boolean active){listening=active;if(step==Step.MIC&&active){step=Step.CREATE;retry="";}}
  boolean drawingAllowed(){return step==Step.GESTURE_DRAW;}
  boolean pointAllowed(){return step==Step.PLACE||step==Step.SOURCE||step==Step.DESTINATION||step==Step.SQUARE_PLACE
    ||step==Step.COPY_REFERENCE||step==Step.COPY_PLACE||step==Step.DELETE_POINT;}
  String target(){return step==Step.SOURCE||step==Step.COPY_REFERENCE?object:step==Step.DELETE_POINT?square:"";}
  void fusion(String action,String shape,String colour,String source,String shapeSource,String colorMode,boolean colorPoint,boolean colorResolved){
    boolean create=action.equals("CREATE"),greenDiamond=create&&shape.equals("DIAMOND")&&colour.equals("GREEN");
    switch(step){
      case CREATE:case PLACE:
        if(greenDiamond){step=Step.PLACE;retry="";}
        else if(step==Step.PLACE){step=Step.CREATE;retry="Reprenons. Dis : Crée un losange vert.";}break;
      case MOVE:case SOURCE:case DESTINATION:
        if(action.equals("MOVE")){step=source.equals(object)&&!object.isEmpty()?Step.DESTINATION:Step.SOURCE;retry="";}
        else if(step!=Step.MOVE){step=Step.MOVE;retry="Reprenons. Dis : Déplace cet objet ici.";}break;
      case GESTURE_SPEAK:
        if(create&&colour.equals("BLUE")&&shape.equals("_")){step=Step.GESTURE_DRAW;retry="";}break;
      case GESTURE_DRAW:
        if(create&&shape.equals("TRIANGLE")&&colour.equals("BLUE")&&shapeSource.equals("GESTURE"))triangleRecognized=true;
        if(!create){step=Step.GESTURE_SPEAK;retry="Reprenons. Dis : Créer bleu.";}break;
      case CANCEL_SPEAK:
        if(create&&shape.equals("RECTANGLE")&&colour.equals("RED")){step=Step.CANCEL;retry="";}break;
      case SQUARE_SPEAK:case SQUARE_PLACE:
        if(create&&shape.equals("RECTANGLE")&&colour.equals("RED")){step=Step.SQUARE_PLACE;retry="";}
        else if(step==Step.SQUARE_PLACE){step=Step.SQUARE_SPEAK;retry="Reprenons. Dis : Crée un carré rouge.";}break;
      case COPY_SPEAK:case COPY_REFERENCE:case COPY_PLACE:
        if(create&&shape.equals("CIRCLE")&&colorMode.equals("REFERENCE")){
          step=colorPoint&&colorResolved&&colour.equals("GREEN")?Step.COPY_PLACE:Step.COPY_REFERENCE;retry="";
          if(step==Step.COPY_REFERENCE&&colorPoint)retry="Plusieurs formes sous le pointeur. Clique sur une partie isolée du losange vert.";
        }else if(step!=Step.COPY_SPEAK){step=Step.COPY_SPEAK;retry="Reprenons. Dis : Crée un cercle de cette couleur ici.";}break;
      case DELETE_SPEAK:case DELETE_POINT:
        if(action.equals("DELETE")&&shape.equals("RECTANGLE")&&colour.equals("RED")){step=Step.DELETE_POINT;retry="";}
        else if(step==Step.DELETE_POINT){step=Step.DELETE_SPEAK;retry="Reprenons. Dis : Efface le carré rouge.";}break;
      default:break;
    }
  }
  void gesture(String name){if(drawingAllowed()){triangleRecognized=name.equalsIgnoreCase("triangle");if(!triangleRecognized)retry="Geste non reconnu comme triangle. Clique Dessiner et retrace un triangle, puis Entrée.";}}
  void cancelled(boolean pending){
    if(step!=Step.CANCEL)return;
    step=pending?Step.CANCELLED:Step.CANCEL_SPEAK;retry=pending?"":"La commande avait expiré. Dis : Crée un carré rouge.";
  }
  void result(String action,String id,String shape,String colour,boolean ok){
    if(!ok||!active())return;
    if(action.equals("Create")){
      if((step==Step.CREATE||step==Step.PLACE)&&shape.equals("DIAMOND")&&colour.equals("GREEN")){object=id;step=Step.CREATED;retry="";}
      if(step==Step.GESTURE_DRAW&&triangleRecognized&&shape.equals("TRIANGLE")&&colour.equals("BLUE")){step=Step.GESTURE_CREATED;retry="";}
      if((step==Step.SQUARE_SPEAK||step==Step.SQUARE_PLACE)&&shape.equals("RECTANGLE")&&colour.equals("RED")){square=id;step=Step.SQUARE_CREATED;retry="";}
      if(step==Step.COPY_PLACE&&shape.equals("CIRCLE")&&colour.equals("GREEN")){step=Step.COPIED;retry="";}
    }
    if(action.equals("Move")&&(step==Step.SOURCE||step==Step.DESTINATION)&&id.equals(object)){step=Step.MOVED;retry="";}
    if(action.equals("Delete")&&step==Step.DELETE_POINT&&id.equals(square)){step=Step.DONE;retry="";}
  }
  void rejected(){if(active()&&!canContinue()&&step!=Step.DONE)retry="Je n’ai pas compris. "+basePrompt();}
  String prompt(){return retry.isEmpty()?basePrompt():retry;}
  String basePrompt(){
    switch(step){
      case INTRO:return "Tu peux créer, dessiner, déplacer, copier une couleur, annuler et effacer.";
      case MIC:return "Active le micro pour commencer les exercices.";
      case CREATE:return "Dis : Crée un losange vert.";
      case PLACE:return "Clique sur le tableau pour placer ton losange.";
      case CREATED:return "Losange vert créé. Continuons avec le déplacement.";
      case MOVE:return "Dis : Déplace cet objet ici.";
      case SOURCE:return "Clique sur le losange vert mis en évidence.";
      case DESTINATION:return "Clique à l’endroit de ton choix dans le tableau pour déposer le losange.";
      case MOVED:return "Losange déplacé. Continuons avec un geste dessiné.";
      case GESTURE_SPEAK:return "Pour créer avec un geste, dis seulement : Créer bleu.";
      case GESTURE_DRAW:return "Clique Dessiner, trace un triangle, puis appuie sur Entrée.";
      case GESTURE_CREATED:return "Triangle bleu créé par la voix et le geste. Continuons avec l’annulation.";
      case CANCEL_SPEAK:return "Dis : Crée un carré rouge. Ne clique pas encore sur le tableau.";
      case CANCEL:return "La commande attend un clic. Pour l’abandonner, dis : Annuler.";
      case CANCELLED:return "Commande annulée : aucun carré créé. Continuons.";
      case SQUARE_SPEAK:return "Cette fois, dis : Crée un carré rouge.";
      case SQUARE_PLACE:return "Clique dans une zone libre pour placer le carré rouge.";
      case SQUARE_CREATED:return "Carré rouge créé. Voyons comment copier une couleur.";
      case COPY_SPEAK:return "Dis : Crée un cercle de cette couleur ici.";
      case COPY_REFERENCE:return "Clique sur une partie isolée du losange vert pour copier sa couleur.";
      case COPY_PLACE:return "Clique dans une zone libre pour placer le cercle de la même couleur.";
      case COPIED:return "Cercle vert créé : la couleur du losange a été copiée. Dernier exercice : effacer.";
      case DELETE_SPEAK:return "Dis : Efface le carré rouge.";
      case DELETE_POINT:return "Clique sur le carré rouge mis en évidence pour l’effacer.";
      case DONE:return "Guide terminé. Vous êtes prêt ! Retour automatique à l’accueil.";
      default:return "";
    }
  }
  String chapter(){
    switch(step){
      case INTRO:return "1 / 8 — Les possibilités de la palette";
      case MIC:case CREATE:case PLACE:case CREATED:return "2 / 8 — Créer avec la voix et un clic";
      case MOVE:case SOURCE:case DESTINATION:case MOVED:return "3 / 8 — Déplacer un objet";
      case GESTURE_SPEAK:case GESTURE_DRAW:case GESTURE_CREATED:return "4 / 8 — Créer avec un geste";
      case CANCEL_SPEAK:case CANCEL:case CANCELLED:return "5 / 8 — Annuler une commande";
      case SQUARE_SPEAK:case SQUARE_PLACE:case SQUARE_CREATED:return "6 / 8 — Choisir la forme et la couleur";
      case COPY_SPEAK:case COPY_REFERENCE:case COPY_PLACE:case COPIED:return "7 / 8 — Copier une couleur";
      default:return "8 / 8 — Effacer et terminer";
    }
  }
}
