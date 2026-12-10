/*
 * $N Multistroke Recognizer - pseudo-code Anthony et Wobbrock (2010).
 * Rotation bornee ; nombre de traits libre ; quatre traits au maximum.
 * Les variantes sont calculees uniquement a l'ajout d'un modele.
 */
import java.util.ArrayList;

class NDollarRecognizer {
  final int NUM_POINTS = 96;
  final float SQUARE_SIZE = 250;
  final float ONE_D_THRESHOLD = 0.30;
  final int START_INDEX = 12;
  final int MAX_STROKES = 4;
  final double START_ANGLE = Math.toRadians(30.0);
  final double ANGLE_RANGE = Math.toRadians(45.0);
  final double ANGLE_PRECISION = Math.toRadians(2.0);
  final double PHI = (Math.sqrt(5.0) - 1.0) / 2.0;
  final double EPSILON = 1e-9;
  final float MIN_SCORE = 0.70; // seuil de notre application, pas de l'algorithme
  final boolean BOUNDED_ROTATION = true;
  final boolean REQUIRE_SAME_STROKES = false; // option du pseudo-code officiel

  ArrayList<Multistroke> Models = new ArrayList<Multistroke>();

  class Unistroke {
    Point[] Points;
    Point StartVector;

    Unistroke(Point[] points) {
      Points = Resample(points, NUM_POINTS);
      double angle = IndicativeAngle(Points);
      Points = RotateBy(Points, -angle);
      Points = ScaleDimTo(Points);
      if (BOUNDED_ROTATION) Points = RotateBy(Points, angle);
      Points = TranslateToOrigin(Points);
      StartVector = CalcStartUnitVector(Points);
    }
  }

  class Multistroke {
    String Name;
    int NumStrokes;
    boolean Custom;
    boolean ExtraExamples = false; // variantes geometriques ajoutees une seule fois
    ArrayList<Point[]> OriginalStrokes;
    ArrayList<Unistroke> Variants = new ArrayList<Unistroke>();

    Multistroke(String name, int count) {
      Name = name;
      NumStrokes = count;
    }
  }

  NDollarRecognizer() {
    AddTemplate("croix", Example(new float[][][] {
      {{0,100},{200,100}}, {{100,0},{100,200}}
    }));
    AddTemplate("x", Example(new float[][][] {
      {{0,0},{200,200}}, {{0,200},{200,0}}
    }));
    AddTemplate("triangle", Example(new float[][][] {
      {{100,0},{200,180}}, {{200,180},{0,180}}, {{0,180},{100,0}}
    }));
    AddTemplate("carre", Example(new float[][][] {
      {{0,0},{180,0}}, {{180,0},{180,180}},
      {{180,180},{0,180}}, {{0,180},{0,0}}
    }));
  }

  ArrayList<Point[]> Example(float[][][] coordinates) {
    ArrayList<Point[]> strokes = new ArrayList<Point[]>();
    for (float[][] stroke : coordinates) {
      Point[] points = new Point[stroke.length];
      for (int i=0; i<stroke.length; i++) points[i] = new Point(stroke[i][0], stroke[i][1]);
      strokes.add(points);
    }
    return strokes;
  }

  boolean HasName(String name) {
    if (name == null) return false;
    for (Multistroke model : Models) {
      if (model.Name.equalsIgnoreCase(name.trim())) return true;
    }
    return false;
  }

  Multistroke PrepareModel(String name, ArrayList<Point[]> strokes, boolean custom) {
    ArrayList<Point[]> copy = CopyStrokes(strokes);
    Multistroke model = new Multistroke(name, copy.size());
    model.Custom = custom;
    model.OriginalStrokes = copy;
    GenerateUnistrokePermutations(copy, model);
    return model;
  }

  boolean AddTemplate(String name, ArrayList<Point[]> strokes) {
    try {
      if (name == null || name.trim().length() == 0) throw new IllegalArgumentException("Nom vide.");
      if (HasName(name)) throw new IllegalArgumentException("Nom deja utilise : " + name.trim());
      Multistroke model = PrepareModel(name.trim(), strokes, false);
      Models.add(model);
      println("$N : " + model.Name + ", " + model.NumStrokes + " traits, " + model.Variants.size() + " variantes.");
      return true;
    }
    catch (IllegalArgumentException e) {
      println("$N modele refuse : " + e.getMessage());
      return false;
    }
  }

  boolean AddCustomTemplate(String name, Multistroke model) {
    if (name == null) {
      println("Apprentissage $N annule.");
      return false;
    }
    name = name.trim();
    if (name.length() == 0) {
      println("Apprentissage $N refuse : nom vide.");
      return false;
    }
    if (HasName(name)) {
      println("Apprentissage $N refuse : nom deja utilise, " + name + ".");
      return false;
    }
    if (model == null || model.OriginalStrokes == null || model.NumStrokes < 1
      || model.NumStrokes > MAX_STROKES || model.Variants.size() == 0) {
      println("Apprentissage $N refuse : modele non prepare.");
      return false;
    }
    model.Name = name;
    model.Custom = true;
    Models.add(model);
    println("Modele $N ajoute : " + name + ", " + model.Variants.size()
      + " variantes. Appuyer sur E en mode N pour sauvegarder.");
    return true;
  }

  // Etape 1 : k! ordres et 2^k combinaisons de sens, une seule fois.
  void GenerateUnistrokePermutations(ArrayList<Point[]> strokes, Multistroke model) {
    int[] order = new int[strokes.size()];
    for (int i=0; i<order.length; i++) order[i] = i;
    ArrayList<int[]> orders = new ArrayList<int[]>();
    HeapPermute(order.length, order, orders);
    for (int[] permutation : orders) {
      for (int mask=0; mask<(1<<strokes.size()); mask++) {
        model.Variants.add(new Unistroke(MakeUnistroke(strokes, permutation, mask)));
      }
    }
  }

  void HeapPermute(int n, int[] order, ArrayList<int[]> orders) {
    if (n == 1) {
      orders.add(order.clone());
      return;
    }
    for (int i=0; i<n; i++) {
      HeapPermute(n-1, order, orders);
      int j = (n%2 == 1) ? 0 : i;
      int saved = order[j];
      order[j] = order[n-1];
      order[n-1] = saved;
    }
  }

  Point[] MakeUnistroke(ArrayList<Point[]> strokes, int[] order, int mask) {
    ArrayList<Point> combined = new ArrayList<Point>();
    for (int i=0; i<order.length; i++) {
      Point[] stroke = strokes.get(order[i]);
      boolean reverse = (mask & (1<<i)) != 0;
      for (int j=0; j<stroke.length; j++) {
        Point p = stroke[reverse ? stroke.length-1-j : j];
        combined.add(new Point(p.X, p.Y));
      }
    }
    return combined.toArray(new Point[0]);
  }

  ArrayList<Point[]> CopyStrokes(ArrayList<Point[]> strokes) {
    if (strokes == null || strokes.size() == 0) throw new IllegalArgumentException("Geste vide.");
    if (strokes.size() > MAX_STROKES) throw new IllegalArgumentException("Quatre traits au maximum.");
    ArrayList<Point[]> copy = new ArrayList<Point[]>();
    for (Point[] stroke : strokes) {
      if (stroke == null || stroke.length < 2) throw new IllegalArgumentException("Trait vide ou insuffisant.");
      Point[] points = new Point[stroke.length];
      for (int i=0; i<stroke.length; i++) {
        if (stroke[i] == null) throw new IllegalArgumentException("Point absent.");
        points[i] = CheckedPoint(stroke[i].X, stroke[i].Y);
      }
      if (PathLength(points) <= EPSILON) throw new IllegalArgumentException("Trait sans longueur.");
      copy.add(points);
    }
    return copy;
  }

  // Etape 2 : concatenation interne, jamais utilisee pour dessiner les traits.
  Point[] CombineStrokes(ArrayList<Point[]> strokes) {
    int[] order = new int[strokes.size()];
    for (int i=0; i<order.length; i++) order[i] = i;
    return MakeUnistroke(strokes, order, 0);
  }

  // Etape 3 : interpolation a longueur cumulee, exactement n points.
  Point[] Resample(Point[] input, int n) {
    if (input == null || n < 2) throw new IllegalArgumentException("Reechantillonnage invalide.");
    ArrayList<Point> clean = new ArrayList<Point>();
    for (Point p : input) {
      if (p == null) throw new IllegalArgumentException("Point absent.");
      Point q = CheckedPoint(p.X, p.Y);
      if (clean.size() == 0 || Distance(clean.get(clean.size()-1), q) > 0) clean.add(q);
    }
    if (clean.size() < 2) throw new IllegalArgumentException("Trace sans longueur.");
    double[] cumulative = new double[clean.size()];
    for (int i=1; i<clean.size(); i++) cumulative[i] = cumulative[i-1] + Distance(clean.get(i-1), clean.get(i));
    double length = cumulative[cumulative.length-1];
    if (!Double.isFinite(length) || length <= EPSILON) throw new IllegalArgumentException("Longueur invalide.");
    Point[] result = new Point[n];
    int segment = 1;
    for (int i=0; i<n; i++) {
      double target = length * i / (n-1);
      while (segment < clean.size()-1 && cumulative[segment] < target) segment++;
      double t = (target-cumulative[segment-1]) / (cumulative[segment]-cumulative[segment-1]);
      t = Math.max(0, Math.min(1, t));
      Point a = clean.get(segment-1), b = clean.get(segment);
      result[i] = CheckedPoint(a.X + t*((double)b.X-a.X), a.Y + t*((double)b.Y-a.Y));
    }
    return result;
  }

  // Etape 4 : angle indicatif et rotation autour du centroide complet.
  double IndicativeAngle(Point[] points) {
    Point c = Centroid(points);
    return Math.atan2((double)c.Y-points[0].Y, (double)c.X-points[0].X);
  }

  Point Centroid(Point[] points) {
    if (points == null || points.length == 0) throw new IllegalArgumentException("Centroide vide.");
    double x = 0, y = 0;
    for (Point p : points) { x += p.X; y += p.Y; }
    return CheckedPoint(x/points.length, y/points.length);
  }

  Point[] RotateBy(Point[] points, double angle) {
    Point c = Centroid(points);
    double cosine = Math.cos(angle), sine = Math.sin(angle);
    Point[] result = new Point[points.length];
    for (int i=0; i<points.length; i++) {
      double x = (double)points[i].X-c.X, y = (double)points[i].Y-c.Y;
      result[i] = CheckedPoint(x*cosine-y*sine+c.X, x*sine+y*cosine+c.Y);
    }
    return result;
  }

  // Etape 5 : echelle uniforme pour les traces quasi 1D, sinon deux axes.
  Point[] ScaleDimTo(Point[] points) {
    Rectangle box = BoundingBox(points);
    double maximum = Math.max(box.Width, box.Height);
    if (maximum <= EPSILON) throw new IllegalArgumentException("Boite englobante nulle.");
    boolean uniform = Math.min(box.Width, box.Height) / maximum <= ONE_D_THRESHOLD;
    double sx = SQUARE_SIZE / (uniform ? maximum : box.Width);
    double sy = SQUARE_SIZE / (uniform ? maximum : box.Height);
    Point[] result = new Point[points.length];
    for (int i=0; i<points.length; i++) result[i] = CheckedPoint(points[i].X*sx, points[i].Y*sy);
    return result;
  }

  Rectangle BoundingBox(Point[] points) {
    if (points == null || points.length == 0) throw new IllegalArgumentException("Boite vide.");
    double minX = points[0].X, maxX = minX, minY = points[0].Y, maxY = minY;
    for (Point p : points) {
      minX = Math.min(minX, p.X); maxX = Math.max(maxX, p.X);
      minY = Math.min(minY, p.Y); maxY = Math.max(maxY, p.Y);
    }
    Point size = CheckedPoint(maxX-minX, maxY-minY);
    return new Rectangle((float)minX, (float)minY, size.X, size.Y);
  }

  Point[] TranslateToOrigin(Point[] points) {
    Point c = Centroid(points);
    Point[] result = new Point[points.length];
    for (int i=0; i<points.length; i++) result[i] = CheckedPoint((double)points[i].X-c.X, (double)points[i].Y-c.Y);
    return result;
  }

  // Etape 6 : vecteur unitaire a un huitieme du geste.
  Point CalcStartUnitVector(Point[] points) {
    double x = (double)points[START_INDEX].X-points[0].X;
    double y = (double)points[START_INDEX].Y-points[0].Y;
    double length = Math.hypot(x, y);
    if (length <= EPSILON) throw new IllegalArgumentException("Direction initiale indeterminee.");
    return CheckedPoint(x/length, y/length);
  }

  double AngleBetweenVectors(Point a, Point b) {
    double dot = (double)a.X*b.X + (double)a.Y*b.Y;
    return Math.acos(Math.max(-1, Math.min(1, dot)));
  }

  // Etape 7 : filtrage, section doree et meilleur modele.
  Result Recognize(ArrayList<Point[]> strokes) {
    try {
      ArrayList<Point[]> copy = CopyStrokes(strokes);
      Unistroke candidate = new Unistroke(CombineStrokes(copy));
      double best = Double.POSITIVE_INFINITY;
      String name = "NONE";
      for (Multistroke model : Models) {
        if (REQUIRE_SAME_STROKES && copy.size() != model.NumStrokes) continue;
        for (Unistroke variant : model.Variants) {
          if (AngleBetweenVectors(candidate.StartVector, variant.StartVector) > START_ANGLE) continue;
          double distance = DistanceAtBestAngle(candidate.Points, variant.Points);
          if (distance < best) { best = distance; name = model.Name; }
        }
      }
      if (!Double.isFinite(best)) return new Result("NONE", 0, 1);
      float score = (float)Math.max(0, Math.min(1, 1-best/(0.5*Math.sqrt(2)*SQUARE_SIZE)));
      if (score > MIN_SCORE && !name.equals("NONE")) return new Result(name, score, 1);
    }
    catch (IllegalArgumentException e) {
      println("$N geste refuse : " + e.getMessage());
    }
    return new Result("NONE", 0, 1);
  }

  double DistanceAtBestAngle(Point[] candidate, Point[] template) {
    double a = -ANGLE_RANGE, b = ANGLE_RANGE;
    double x1 = PHI*a + (1-PHI)*b, x2 = (1-PHI)*a + PHI*b;
    double f1 = DistanceAtAngle(candidate, template, x1), f2 = DistanceAtAngle(candidate, template, x2);
    while (b-a > ANGLE_PRECISION) {
      if (f1 < f2) {
        b = x2; x2 = x1; f2 = f1;
        x1 = PHI*a + (1-PHI)*b; f1 = DistanceAtAngle(candidate, template, x1);
      }
      else {
        a = x1; x1 = x2; f1 = f2;
        x2 = (1-PHI)*a + PHI*b; f2 = DistanceAtAngle(candidate, template, x2);
      }
    }
    return Math.min(f1, f2);
  }

  double DistanceAtAngle(Point[] candidate, Point[] template, double angle) {
    Point[] rotated = RotateBy(candidate, angle);
    double sum = 0;
    for (int i=0; i<NUM_POINTS; i++) sum += Distance(rotated[i], template[i]);
    return sum/NUM_POINTS;
  }

  double Distance(Point a, Point b) {
    return Math.hypot((double)b.X-a.X, (double)b.Y-a.Y);
  }

  double PathLength(Point[] points) {
    double length = 0;
    for (int i=1; i<points.length; i++) length += Distance(points[i-1], points[i]);
    return length;
  }

  Point CheckedPoint(double x, double y) {
    if (!Double.isFinite(x) || !Double.isFinite(y) || !Float.isFinite((float)x) || !Float.isFinite((float)y)) {
      throw new IllegalArgumentException("Coordonnees non finies.");
    }
    return new Point((float)x, (float)y);
  }
}
