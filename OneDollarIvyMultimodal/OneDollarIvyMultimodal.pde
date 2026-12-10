/*
 *  OneDollarIvy -> Demonstration with ivy middleware
 * v. 1.31
 *   can import/export templates
 * 
 * (c) Ph. Truillet, October 2020
 * Last Revision: 13/07/2022
 * 
 * $1 Dollar Recognizer - http://depts.washington.edu/aimgroup/proj/dollar/
*/


import fr.dgac.ivy.*;
import javax.swing.JOptionPane;

// Attributes
Ivy bus;
final String IVY_ADDRESS = "239.255.0.1:2010";
boolean ivyStarted = false;
FSM mae;

color ORANGE = color(255,127,0);

float Infinity = 1e9;

// Recognizer class constants
int NumTemplates = 16;
int NumPoints = 64;
float SquareSize = 250.0;
float HalfDiagonal = 0.5 * sqrt(250.0 * 250.0 + 250.0 * 250.0);
float AngleRange = 45.0;
float AnglePrecision = 2.0;
float Phi = 0.5 * (-1.0 + sqrt(5.0)); // Golden Ratio

Recognizer recognizer;
NDollarRecognizer nRecognizer;
MultistrokeStorage nStorage;
FSM menuReturn = FSM.RECOGNITION;
int templatePage = 0;
final int TEMPLATE_PAGE_SIZE = 8;
Result nResult;
Recorder recorder;
Result result;
String s_result;

PFont font;
PImage sketch_icon;

void setup() {
  size(400, 250);
  surface.setTitle("Gesture Recognizer");
  surface.setLocation(50,50);
  sketch_icon = loadImage("onedollar.jpg");
  surface.setIcon(sketch_icon);
  
  result = null;
  s_result = "";
  
  println("Sketch : " + sketchPath());
  recognizer = new Recognizer();
  recognizer.Import();
  recorder = new Recorder();
  nRecognizer = new NDollarRecognizer();
  nStorage = new MultistrokeStorage(nRecognizer);
  nStorage.Import();
  addStrokeExamples();
  
  smooth();
  font = loadFont("TwCenMT-Regular-16.vlw");
  textFont(font);
  
  // Les modeles disponibles sont charges au demarrage.
  try {
    bus = new Ivy("OneDollarIvy", "OneDollarIvy is ready", new IvyApplicationAdapter() {
      public void connect(IvyClient client) {
        println("Ivy connecte : " + client.getApplicationName());
      }
      public void disconnect(IvyClient client) {
        println("Ivy deconnecte : " + client.getApplicationName());
      }
    });
    bus.start(IVY_ADDRESS);
    ivyStarted = true;
    println("Ivy demarre : " + IVY_ADDRESS);
  }
  catch (Exception e) {
    println("Erreur de demarrage Ivy : " + e + ". Reconnaissance locale disponible.");
  }
    mae = FSM.INITIAL;
}

void draw() {
  // MAE à ajouter
  switch (mae) {
    case INITIAL:
      background(255);
      fill(0);
      text("R : reconnaitre $1 | L : apprendre $1\nN : reconnaitre $N | M : apprendre $N\n\nE : sauvegarder | I : recharger\nEn N/M : $N. En R/L : $1.\nT : tous les modeles (fleches pour pages)\nEntree : valider | Echap : annuler en N/M\nH : aide | Espace : revenir\nAppuyer sur E pour conserver un apprentissage.",10,25);
      break;
      
    case RECOGNITION:
      background(255);
      textAlign(LEFT);
      fill(0);
      text(s_result, 10, 10);
            
      recorder.update();
      recorder.draw();
      
      if (recorder.hasPoints) {
        Point[] points = recorder.points;
        result = recognizer.Recognize(points);
        recorder.hasPoints = false;
      }

      if( result != null) {
        s_result = "Template: "+ result.Name + "\nScore: " + String.format("%.2f",result.Score);
        
        sendRecognition("OneDollarIvy", result, 0);
        result=null;
       }
      break;
      
    case MULTISTROKE:
      background(255);
      boolean wasRecording = recorder.recording;
      recorder.updateMultiple();
      if (!wasRecording && recorder.recording && recorder.strokes.size() == 0) nResult = null;
      recorder.drawMultiple();
      textAlign(LEFT);
      fill(0);
      text("Multitrace - traits : " + recorder.strokes.size(), 10, 18);
      text("Entree : valider | Echap : annuler", 10, 38);
      if (nResult != null) text("Geste : " + nResult.Name + " | Score : " + String.format("%.2f", nResult.Score), 10, 58);
      break;

    case MULTILEARNING:
      background(ORANGE);
      recorder.updateMultiple();
      recorder.drawMultiple();
      textAlign(LEFT);
      fill(0);
      text("Apprentissage $N - traits : " + recorder.strokes.size(), 10, 18);
      text("Entree : nommer | Echap : annuler", 10, 38);
      break;

    case LEARNING: // have to register points first
      background(ORANGE);
      recorder.update();
      recorder.draw();
      
      if (recorder.hasPoints) {
        Point[] points = recorder.points;
        String template = JOptionPane.showInputDialog("Give a name to your template: ");
        if (template != null && template.trim().length() > 0) {
          recognizer.AddTemplate(template, points);
        }
        else {
          println("Apprentissage annule : aucun nom fourni.");
        }
        recorder.hasPoints = false;
        mae = FSM.RECOGNITION;
      }
      break;
      
    case IMPORT:
      recognizer.Import();
      mae = FSM.RECOGNITION;
      break;
      
    case EXPORT: 
      recognizer.Export();
      mae = FSM.RECOGNITION;
      break;
      
    case TEMPLATES:
      drawTemplateList();
      break;

    case HELP:
      background(255);
      fill(0);
      text("R : reconnaitre $1 | L : apprendre $1\nN : reconnaitre $N | M : apprendre $N\n\nE : sauvegarder | I : recharger\nEn N/M : $N. En R/L : $1.\nT : tous les modeles (fleches pour pages)\nEntree : valider | Echap : annuler en N/M\nH : aide | Espace : revenir\nAppuyer sur E pour conserver un apprentissage.",10,25);
      break;
      
    default:
      break;
  }
}

void learnMultistroke() {
  recorder.endMultiStroke();
  NDollarRecognizer.Multistroke model;
  try {
    // Valider les traits et preparer les variantes avant de demander un nom.
    model = nRecognizer.PrepareModel("", recorder.strokes, true);
  }
  catch (IllegalArgumentException e) {
    println("Apprentissage $N refuse : " + e.getMessage());
    recorder.reset();
    return;
  }
  String name = JOptionPane.showInputDialog("Nom du geste multitrace :");
  nRecognizer.AddCustomTemplate(name, model);
  recorder.reset();
  nResult = null;
  mae = FSM.MULTISTROKE;
}

String[] allTemplateNames() {
  ArrayList<String> names = new ArrayList<String>();
  for (String name : recognizer.getTemplatesName()) names.add("$1 : " + name);
  for (NDollarRecognizer.Multistroke model : nRecognizer.Models) {
    names.add("$N : " + model.Name + " (" + model.NumStrokes + " traits, "
      + (model.Custom ? "perso" : "integre") + ")");
  }
  return names.toArray(new String[0]);
}

void drawTemplateList() {
  String[] names = allTemplateNames();
  int pages = max(1, (names.length + TEMPLATE_PAGE_SIZE-1) / TEMPLATE_PAGE_SIZE);
  templatePage = constrain(templatePage, 0, pages-1);
  background(255);
  textAlign(LEFT);
  fill(0);
  text("MODELES MONOTRACES $1 / MULTITRACES $N", 10, 18);
  int first = templatePage * TEMPLATE_PAGE_SIZE;
  for (int i=first; i<min(names.length, first+TEMPLATE_PAGE_SIZE); i++) {
    text(names[i], 10, 45 + (i-first)*20);
  }
  text("Page " + (templatePage+1) + "/" + pages + " - fleches haut/bas", 10, 220);
  text("Espace : revenir", 10, 240);
}

void keyPressed() {
  boolean multiMode = mae == FSM.MULTISTROKE || mae == FSM.MULTILEARNING;
  boolean menuMulti = (mae == FSM.TEMPLATES || mae == FSM.HELP)
    && (menuReturn == FSM.MULTISTROKE || menuReturn == FSM.MULTILEARNING);
  if (mae == FSM.TEMPLATES && key == CODED) {
    if (keyCode == DOWN || keyCode == RIGHT) templatePage++;
    if (keyCode == UP || keyCode == LEFT) templatePage--;
    return;
  }
  if ((mae == FSM.TEMPLATES || mae == FSM.HELP) && key == ' ') {
    mae = menuReturn;
    return;
  }
  if (multiMode || menuMulti) {
    if (key == 'e' || key == 'E') {
      nStorage.Export();
      return;
    }
    if (key == 'i' || key == 'I') {
      if (nStorage.Import()) { addStrokeExamples(); nResult = null; }
      return;
    }
  }
  if (multiMode) {
    if (key == ESC) {
      key = 0;
      recorder.reset();
      nResult = null;
      mae = FSM.MULTISTROKE;
      println("Geste multitrace annule.");
      return;
    }
    if (key == ENTER || key == RETURN) {
      if (mae == FSM.MULTILEARNING) learnMultistroke();
      else if (!recorder.multiValidated) {
        recorder.validateMultiple();
        nResult = nRecognizer.Recognize(recorder.strokes);
        println("$N : " + nResult.Name + " | Score : " + String.format("%.2f", nResult.Score));
        if (!"NONE".equals(nResult.Name) && nResult.Score > nRecognizer.MIN_SCORE
          && recorder.strokes.size() >= 1 && recorder.strokes.size() <= nRecognizer.MAX_STROKES) {
          sendRecognition("NDollarIvy", nResult, recorder.strokes.size());
        }
      }
      return;
    }
    if ("rRlLmMnNtThH".indexOf(key) >= 0) recorder.reset();
  }
  switch (key) {
    case 'm':
    case 'M':
      nResult = null;
      recorder.reset();
      mae = FSM.MULTILEARNING;
      break;

    case 'n':
    case 'N':
      nResult = null;
      recorder.reset();
      mae = FSM.MULTISTROKE;
      break;

    case 'r':
    case 'R':
      mae = FSM.RECOGNITION;
      break;

    case 'l':
    case 'L':
      mae = FSM.LEARNING;
      break;

    case 'e':
    case 'E':
      mae = FSM.EXPORT;
      break;

    case 'i':
    case 'I':
      mae = FSM.IMPORT;
      break;

    case 'h':
    case 'H':
      if (mae != FSM.HELP && mae != FSM.TEMPLATES) menuReturn = multiMode ? mae : FSM.RECOGNITION;
      mae = FSM.HELP;
      break;

    case 't':
    case 'T':
      if (mae != FSM.HELP && mae != FSM.TEMPLATES) menuReturn = multiMode ? mae : FSM.RECOGNITION;
      templatePage = 0;
      mae = FSM.TEMPLATES;
      break;
  }
}

// Les noms sont encodes pour que les espaces, retours ligne et '=' restent dans Template.
// Les noms simples (lettre_h, circle...) restent identiques.
void sendRecognition(String source, Result recognized, int strokes) {
  try {
    String name = java.net.URLEncoder.encode(recognized.Name, "UTF-8").replace("+", "%20");
    String message = source + " Template=" + name + " Confidence="
      + String.format(java.util.Locale.US, "%.2f", recognized.Score);
    if (strokes > 0) message += " Strokes=" + strokes;
    if (!ivyStarted) {
      println("Ivy indisponible : resultat conserve localement. " + message);
      return;
    }
    int receivers = bus.sendMsg(message);
    println("Ivy envoi (" + receivers + " destinataire(s)) : " + message);
  }
  catch (Exception e) {
    println("Erreur d'envoi Ivy : " + e + ". Resultat conserve localement.");
  }
}
