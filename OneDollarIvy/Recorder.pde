/*
 * Simple class to record Points
 *
 */
 
import java.io.Serializable;
import java.util.ArrayList;

class Recorder implements Serializable {
  final float MIN_STROKE_LENGTH = 5.0; // longueur cumulee minimale, en pixels
  Point [] points;
  boolean recording;
  boolean hasPoints;
  ArrayList<Point[]> strokes = new ArrayList<Point[]>();
  boolean multiValidated;
  boolean waitForRelease;

  Recorder() {
     points = new Point[0];
     recording = false;
  }

  void update() {
    if (waitForRelease) {
      if (!mousePressed) waitForRelease = false;
      return;
    }
    if (recording) {
      if (mousePressed) {
        points = (Point[])append(points, new Point(mouseX, mouseY));
      }
      else {
        recording = false;
        if( points.length > 5) {
          hasPoints = true;
        }
      }
    }
    else {
      if(mousePressed) {
        points = new Point[0];
        recording = true;
        hasPoints = false;
      }
    }
  }

  void draw( ) {
     color c = color(0,0,0); // Dark
     if(recording) {
       c = color(7, 128, 237); // Blue
     }
     if(points.length > 1) {
       for( int i = 1; i < points.length; i++) {
         stroke(c);
         line( points[i-1].X, points[i-1].Y,
               points[i].X, points[i  ].Y);
       }
     }
  }

  void reset() {
    points = new Point[0];
    strokes.clear();
    recording = false;
    hasPoints = false;
    multiValidated = false;
    waitForRelease = mousePressed;
  }

  void addMultiPoint() {
    if (points.length == 0 || mouseX != points[points.length-1].X || mouseY != points[points.length-1].Y) {
      points = (Point[])append(points, new Point(mouseX, mouseY));
    }
  }

  void endMultiStroke() {
    if (!recording) return;
    addMultiPoint();
    float length = 0;
    for (int i=1; i<points.length; i++) {
      length += points[i-1].distance(points[i]);
    }
    if (points.length > 1 && length >= MIN_STROKE_LENGTH) {
      strokes.add(points);
    }
    else {
      println("Trait ignore : longueur inferieure a " + MIN_STROKE_LENGTH + " pixels.");
    }
    points = new Point[0];
    recording = false;
  }

  void updateMultiple() {
    if (waitForRelease) {
      if (!mousePressed) waitForRelease = false;
      return;
    }
    if (recording) {
      if (mousePressed) addMultiPoint();
      else endMultiStroke();
    }
    else if (mousePressed) {
      if (multiValidated) {
        strokes.clear();
        multiValidated = false;
      }
      points = new Point[0];
      recording = true;
      addMultiPoint();
    }
  }

  void validateMultiple() {
    if (multiValidated) return;
    endMultiStroke();
    waitForRelease = mousePressed;
    if (strokes.size() == 0) {
      println("Aucun trait valide : geste non valide.");
      return;
    }
    println("Geste multitrace valide : " + strokes.size() + " trait(s).");
    for (int i=0; i<strokes.size(); i++) {
      println("Trait " + (i+1) + " : " + strokes.get(i).length + " points.");
    }
    multiValidated = true;
    // Acquisition uniquement : aucun appel au reconnaisseur ni apprentissage.
  }

  void drawMultiple() {
    stroke(0);
    for (Point[] trait : strokes) {
      for (int i=1; i<trait.length; i++) {
        line(trait[i-1].X, trait[i-1].Y, trait[i].X, trait[i].Y);
      }
    }
    if (recording) {
      stroke(7, 128, 237);
      for (int i=1; i<points.length; i++) {
        line(points[i-1].X, points[i-1].Y, points[i].X, points[i].Y);
      }
    }
  }

}
