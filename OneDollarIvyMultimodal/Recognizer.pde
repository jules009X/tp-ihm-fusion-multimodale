/*
 * Recognizer - définition des templates
 */

import java.io.*; 
import java.util.Stack; 
import java.util.StringTokenizer;  


class Recognizer {
  float Infinity = 1e9; 
  Template [] Templates = {};
  
   Recognizer() {
     // nothing to do
   }

  /* ===================================================== */
  Result Recognize(Point [] points) {
    points = Resample(points, NumPoints);
    points = RotateToZero(points);
    points = ScaleToSquare(points, SquareSize);
    points = TranslateToOrigin(points);
    float best = Infinity;
    float sndBest = Infinity;
    int t = -1;
    for( int i = 0; i < Templates.length; i++) {
      float d = DistanceAtBestAngle(points, Templates[i], -AngleRange, AngleRange, AnglePrecision);
      if( d < best ) {
        sndBest = best;
        best = d;
        t = i;
      }
      else if( d < sndBest) {
        sndBest = d;
      }
    }
    float score = 1.0 - (best / HalfDiagonal);
    float otherScore = 1.0 - (sndBest / HalfDiagonal);
    float ratio = otherScore / score;
    // The threshold of 0.7 is arbitrary, and not part of the original code.
    if( t > -1 && score > 0.7) {
      return new Result( Templates[t].Name, score, ratio );
    }
    else {
      return new Result( "NONE", 0.0, 1.0);
    }
  }

  int AddTemplate( String name, Point [] points) {
    if (name == null || !ValidName(name.trim()) || !ValidPoints(points)) {
      println("Apprentissage refuse : nom ou trace invalide.");
      return 0;
    }
    name = name.trim();
    Template model = new Template(name, points);
    if (model.Points.length != NumPoints || !ValidPoints(model.Points)) {
      println("Apprentissage refuse : modele normalise invalide.");
      return 0;
    }
    Templates = (Template []) append(Templates, model);
    int num = 0;
    for (int i = 0; i < Templates.length; i++) {
      if (Templates[i].Name.equals(name)) {
        num++;
      }
    }
    println("Modele ajoute : " + name + ". Appuyer sur E pour le sauvegarder.");
    return num;
  }

  boolean ValidName(String name) {
    return name != null && name.trim().length() > 0
      && !name.equals(".") && !name.equals("..")
      && name.indexOf('/') < 0 && name.indexOf('\\') < 0;
  }

  boolean ValidPoints(Point [] points) {
    if (points == null || points.length < 2) return false;
    for (Point p : points) {
      if (p == null || !Float.isFinite(p.X) || !Float.isFinite(p.Y)) return false;
    }
    float length = PathLength(points);
    return Float.isFinite(length) && length > 0;
  }

  void DeleteUserTemplates( ) {
    Templates = (Template [])subset(Templates, 0, NumTemplates);
  }

  /* ---------------------------------- */
  Point [] Resample( Point [] points, int n) {
    float I = PathLength( points ) / ( (float)n -1.0 );
    float D = 0.0;
    Point [] newpoints = {};
    Stack stack = new Stack();
    for( int i = 0; i < points.length; i++) {
      stack.push( points[ points.length -1 - i]);
    }
    
   while( !stack.empty()) {
     Point pt1 = (Point) stack.pop();
     if( stack.empty()) {
       newpoints = (Point [])append( newpoints, pt1);
       continue;
     }
     Point pt2 = (Point) stack.peek();
     float d = pt1.distance( pt2);
     if( (D + d) >= I) {
       float qx = pt1.X + (( I - D ) / d ) * (pt2.X - pt1.X);
       float qy = pt1.Y + (( I - D ) / d ) * (pt2.Y - pt1.Y);
       Point q = new Point( qx, qy);
       newpoints = (Point [])append( newpoints, q);
       stack.push( q );
       D = 0.0;
     } 
     else {
       D += d;
     }
   }
   if (newpoints.length == (n -1)) {
     newpoints = (Point [])append(newpoints, points[points.length -1]);
   }
   return newpoints;
  }
 
 
  Point [] RotateToZero(Point [] points) {
    Point c = Centroid(points);
    float theta = atan2( c.Y - points[0].Y, c.X - points[0].X);
    return RotateBy( points, -theta);
  }

  Point [] ScaleToSquare( Point [] points, float sz) {
    Rectangle B = BoundingBox( points );
    Point [] newpoints = {};
    for( int i = 0; i < points.length; i++) {
      float qx = points[i].X * (sz / B.Width);
      float qy = points[i].Y * (sz / B.Height);
      newpoints = (Point [])append( newpoints,  new Point(qx, qy));
    }
    return newpoints;
  }

 Point [] TranslateToOrigin(Point [] points) {
   Point c = Centroid(points);
   Point [] newpoints = {};
   for( int i = -0; i < points.length; i++) {
     float qx = points[i].X - c.X;
     float qy = points[i].Y - c.Y;
     newpoints = (Point [])append(newpoints,  new Point(qx, qy));
   }
   return newpoints;
  }
  
  Point [] RotateBy( Point [] points, float theta) {
    Point c = Centroid( points );
    float Cos = cos( theta );
    float Sin = sin( theta );
    Point [] newpoints = {};
    for( int i = 0; i < points.length; i++) {
      float qx = (points[i].X - c.X) * Cos - (points[i].Y - c.Y) * Sin + c.X;
      float qy = (points[i].X - c.X) * Sin + (points[i].Y - c.Y) * Cos + c.Y;
      newpoints = (Point[]) append(newpoints, new Point( qx, qy ));
   }
   return newpoints;
  }

  float DistanceAtAngle( Point [] points, Template T, float theta) {
    Point [] newpoints = RotateBy( points, theta);
    return PathDistance( newpoints, T.Points);
  }  
  
  float DistanceAtBestAngle( Point [] points, Template T, float a, float b, float threshold) {
   float x1 = Phi * a + (1.0 - Phi) * b;
   float f1 = DistanceAtAngle(points, T, x1);
   float x2 = (1.0 - Phi) * a + Phi * b;
   float f2 = DistanceAtAngle(points, T, x2);
   while( abs( b - a ) > threshold) {
     if( f1 < f2 ) {
       b = x2;
       x2 = x1;
       f2 = f1;
       x1 = Phi * a + (1.0 - Phi) * b;
       f1 = DistanceAtAngle(points, T, x1);
     }
     else {
       a = x1;
       x1 = x2;
       f1 = f2;
       x2 = (1.0 - Phi) * a + Phi * b;
       f2 = DistanceAtAngle(points, T, x2);
     }
   }
   return min(f1, f2);
  }
  
   
  float PathLength( Point [] points) {
    float d = 0.0;
    for( int i = 1; i < points.length; i++) {
      d += points[i-1].distance( points[i]);
    }
    return d;
  }


  float PathDistance( Point [] pts1, Point [] pts2) {
    if( pts1.length != pts2.length) {
      // println( "Lengths differ. " + pts1.length + " != " + pts2.length);
      return Infinity;
    }
    float d = 0.0;
    for( int i = 0; i < pts1.length; i++) {
      d += pts1[i].distance( pts2[i]);
    }
    return d / (float)pts1.length;
  }


  Rectangle BoundingBox( Point [] points) {
    float minX = Infinity;
    float maxX = -Infinity;
    float minY = Infinity;
    float maxY = -Infinity;

    for( int i = 1; i < points.length; i++) {
      minX = min( points[i].X, minX);
      maxX = max( points[i].X, maxX);
      minY = min( points[i].Y, minY);
      maxY = max( points[i].Y, maxY);
    }
    return new Rectangle( minX, minY, maxX - minX, maxY - minY);
  }


  Point Centroid( Point [] points) {
    Point centriod = new Point(0.0, 0.0);
    for( int i = 1; i < points.length; i++) {
      centriod.X += points[i].X;
      centriod.Y += points[i].Y;
    }
    centriod.X /= points.length;
    centriod.Y /= points.length;
    return centriod;
  }  
  
  void Export() { // Export templates
    if (Templates.length == 0) {
      println("Export : aucun modele a sauvegarder.");
      return;
    }
    File dir = new File(dataPath("") + "/templates");
    if (!dir.isDirectory() && !dir.mkdirs()) {
      println("Export impossible : dossier inaccessible " + dir.getAbsolutePath());
      return;
    }
    for (Template model : Templates) {
      if (!ValidName(model.Name) || model.Points.length != NumPoints || !ValidPoints(model.Points)) {
        println("Export refuse : modele invalide " + model.Name);
        continue;
      }
      File file = new File(dir, model.Name + ".dat");
      try (DataOutputStream dos = new DataOutputStream(new FileOutputStream(file))) {
        for (Point p : model.Points) {
          dos.writeFloat(p.X);
          dos.writeFloat(p.Y);
        }
        println("Modele sauvegarde : " + file.getAbsolutePath());
      }
      catch (Exception e) {
        println("Erreur d'export " + file.getAbsolutePath() + " : " + e);
      }
    }
  }

  void Import() { // import templates
    File dir = new File(dataPath("") + "/templates");
    try {
      File[] liste = dir.listFiles();
      if (liste == null) throw new IOException("Dossier absent ou inaccessible : " + dir.getAbsolutePath());
      Template [] imported = {};
      for (File item : liste) {
        if (!item.isFile() || !item.getName().endsWith(".dat")) continue;
        String name = item.getName().substring(0, item.getName().length() - 4);
        if (!ValidName(name) || item.length() != NumPoints * 2 * 4) {
          throw new IOException("Fichier de modele invalide : " + item.getAbsolutePath());
        }
        Point [] points = new Point[NumPoints];
        try (DataInputStream dis = new DataInputStream(new FileInputStream(item))) {
          for (int i = 0; i < NumPoints; i++) {
            points[i] = new Point(dis.readFloat(), dis.readFloat());
          }
        }
        if (!ValidPoints(points)) throw new IOException("Trace invalide : " + item.getAbsolutePath());
        Template model = new Template(name, points);
        if (model.Points.length != NumPoints || !ValidPoints(model.Points)) {
          throw new IOException("Modele normalise invalide : " + item.getAbsolutePath());
        }
        imported = (Template []) append(imported, model);
      }
      if (imported.length == 0) {
        println("Import : aucun fichier .dat valide dans " + dir.getAbsolutePath()
          + ". Modeles en memoire conserves : " + Templates.length);
        return;
      }
      // Remplacer le dictionnaire uniquement apres une lecture complete reussie.
      Templates = imported;
      println("Import : " + Templates.length + " modeles charges depuis " + dir.getAbsolutePath());
    }
    catch (Exception e) {
      println("Erreur d'import : " + e + ". Modeles en memoire conserves : " + Templates.length);
    }
  }

  String[] getTemplatesName() {
    String[] names = {}; 
    for (int i=0;i<Templates.length;i++)
       names = (String[])(append(names, Templates[i].Name)); 
    return (names);
  }
}
