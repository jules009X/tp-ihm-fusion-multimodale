/* Sauvegarde des traits originaux $N, separee des fichiers .dat du $1. */
import java.io.*;
import java.nio.file.*;
import java.nio.channels.FileChannel;

class MultistrokeStorage {
  NDollarRecognizer engine;

  class StoredModel {
    String Name;
    ArrayList<Point[]> Strokes;
    StoredModel(String name, ArrayList<Point[]> strokes) {
      Name = name;
      Strokes = strokes;
    }
  }

  MultistrokeStorage(NDollarRecognizer recognizer) {
    engine = recognizer;
  }

  File FilePath() {
    return new File(dataPath("multistroke_templates"), "templates.json");
  }

  boolean ContainsName(ArrayList<String> names, String name) {
    for (String used : names) if (used.equalsIgnoreCase(name)) return true;
    return false;
  }

  ArrayList<StoredModel> ReadModels(JSONObject json) throws IOException {
    if (json == null || json.getInt("version") != 1) throw new IOException("Format JSON absent ou version inconnue.");
    JSONArray models = json.getJSONArray("models");
    if (models == null) throw new IOException("Liste de modeles absente.");
    ArrayList<StoredModel> loaded = new ArrayList<StoredModel>();
    ArrayList<String> names = new ArrayList<String>();
    for (NDollarRecognizer.Multistroke model : engine.Models) if (!model.Custom) names.add(model.Name);
    for (int i=0; i<models.size(); i++) {
      JSONObject entry = models.getJSONObject(i);
      String name = entry.getString("name").trim();
      if (name.length() == 0 || ContainsName(names, name)) throw new IOException("Nom vide ou deja utilise : " + name);
      JSONArray strokes = entry.getJSONArray("strokes");
      if (strokes == null || strokes.size() == 0 || strokes.size() > engine.MAX_STROKES) {
        throw new IOException("Nombre de traits invalide : " + name);
      }
      ArrayList<Point[]> original = new ArrayList<Point[]>();
      for (int j=0; j<strokes.size(); j++) {
        JSONArray points = strokes.getJSONArray(j);
        if (points == null || points.size() < 2) throw new IOException("Trait insuffisant : " + name);
        Point[] stroke = new Point[points.size()];
        for (int k=0; k<points.size(); k++) {
          JSONObject point = points.getJSONObject(k);
          stroke[k] = new Point(point.getFloat("x"), point.getFloat("y"));
        }
        original.add(stroke);
      }
      loaded.add(new StoredModel(name, engine.CopyStrokes(original)));
      names.add(name);
    }
    return loaded;
  }

  boolean Export() {
    File target = FilePath();
    File temporary = null;
    try {
      JSONArray models = new JSONArray();
      for (NDollarRecognizer.Multistroke model : engine.Models) {
        if (!model.Custom) continue;
        JSONObject entry = new JSONObject();
        entry.setString("name", model.Name);
        JSONArray strokes = new JSONArray();
        for (Point[] stroke : model.OriginalStrokes) {
          JSONArray points = new JSONArray();
          for (Point p : stroke) {
            JSONObject point = new JSONObject();
            point.setFloat("x", p.X);
            point.setFloat("y", p.Y);
            points.append(point);
          }
          strokes.append(points);
        }
        entry.setJSONArray("strokes", strokes);
        models.append(entry);
      }
      JSONObject json = new JSONObject();
      json.setInt("version", 1);
      json.setJSONArray("models", models);
      ReadModels(json); // verifier les donnees avant d'ecrire
      Files.createDirectories(target.getParentFile().toPath());
      temporary = File.createTempFile("templates-", ".tmp", target.getParentFile());
      if (!saveJSONObject(json, temporary.getAbsolutePath())) throw new IOException("Ecriture JSON impossible.");
      ReadModels(loadJSONObject(temporary.getAbsolutePath())); // verifier le fichier produit
      try (FileChannel channel = FileChannel.open(temporary.toPath(), StandardOpenOption.WRITE)) {
        channel.force(true);
      }
      // Pas de remplacement non atomique : une erreur conserve l'ancien fichier.
      Files.move(temporary.toPath(), target.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
      println("$N : " + models.size() + " modele(s) personnalise(s) sauvegarde(s) dans " + target.getAbsolutePath());
      return true;
    }
    catch (Exception e) {
      println("Erreur d'export $N " + target.getAbsolutePath() + " : " + e + ". Ancienne sauvegarde conservee.");
      return false;
    }
    finally {
      if (temporary != null && temporary.exists() && !temporary.delete()) println("Fichier temporaire non supprime : " + temporary);
    }
  }

  boolean Import() {
    File file = FilePath();
    if (!file.exists()) {
      println("$N : aucune sauvegarde personnalisee. Dictionnaire conserve.");
      return false;
    }
    try {
      ArrayList<StoredModel> stored = ReadModels(loadJSONObject(file.getAbsolutePath()));
      ArrayList<NDollarRecognizer.Multistroke> loaded = new ArrayList<NDollarRecognizer.Multistroke>();
      for (NDollarRecognizer.Multistroke model : engine.Models) if (!model.Custom) loaded.add(model);
      for (StoredModel model : stored) {
        loaded.add(engine.PrepareModel(model.Name, model.Strokes, true));
      }
      // Ne publier le nouveau dictionnaire qu'apres validation de tous les modeles.
      engine.Models = loaded;
      println("$N : " + stored.size() + " modele(s) personnalise(s) charge(s) depuis " + file.getAbsolutePath());
      return true;
    }
    catch (Exception e) {
      println("Erreur d'import $N " + file.getAbsolutePath() + " : " + e + ". Dictionnaire en memoire conserve.");
      return false;
    }
  }
}
