import javax.swing.text.html.*;
import javax.swing.text.html.parser.ParserDelegator;
import java.io.StringReader;

// Un passage garde le texte et les attributs actifs, sans perdre les balises imbriquees.
class Passage {
  String texte;
  int titre;
  boolean gras,italique,souligne,liste;
  Passage(String texte,int titre,boolean gras,boolean italique,boolean souligne,boolean liste){
    this.texte=texte;this.titre=titre;this.gras=gras;this.italique=italique;this.souligne=souligne;this.liste=liste;
  }
  String code(){
    ArrayList<String> a=new ArrayList<String>();
    if(titre>0)a.add("H"+titre);
    if(gras)a.add("G");if(italique)a.add("I");if(souligne)a.add("S");if(liste)a.add("L");
    return a.isEmpty()?"TXT":String.join(" ",a); // 10 caracteres au maximum
  }
  String attributs(){
    ArrayList<String> a=new ArrayList<String>();
    if(titre>0)a.add("Titre de niveau "+titre);
    if(gras)a.add("Gras");if(italique)a.add("Italique");if(souligne)a.add("Souligné");if(liste)a.add("Élément de liste");
    return a.isEmpty()?"Texte normal":String.join(". ",a);
  }
}
class DocumentTexte {
  final ArrayList<Passage> passages=new ArrayList<Passage>();
  DocumentTexte(String html)throws Exception {
    new ParserDelegator().parse(new StringReader(html),new HTMLEditorKit.ParserCallback(){
      StringBuilder buffer=new StringBuilder();
      int titre=0,g=0,i=0,u=0,li=0,ignore=0;
      void vider(){
        String s=buffer.toString().replaceAll("\\s+"," ").trim();buffer.setLength(0);
        while(!s.isEmpty()){
          int fin=s.length();
          if(fin>180){fin=s.lastIndexOf(' ',180);if(fin<1)fin=180;}
          passages.add(new Passage(s.substring(0,fin),titre,g>0,i>0,u>0,li>0));s=s.substring(fin).trim();
        }
      }
      int niveau(HTML.Tag t){String n=t.toString();return n.matches("h[1-6]")?n.charAt(1)-'0':0;}
      public void handleText(char[] data,int pos){if(ignore==0)buffer.append(data);}
      public void handleStartTag(HTML.Tag t,javax.swing.text.MutableAttributeSet attrs,int pos){
        if(t==HTML.Tag.SCRIPT||t==HTML.Tag.STYLE){ignore++;return;}
        if(ignore>0)return;
        vider();
        if(niveau(t)>0)titre=niveau(t);
        if(t==HTML.Tag.B||t==HTML.Tag.STRONG)g++;
        if(t==HTML.Tag.I||t==HTML.Tag.EM)i++;
        if(t==HTML.Tag.U)u++;if(t==HTML.Tag.LI)li++;
      }
      public void handleEndTag(HTML.Tag t,int pos){
        if(t==HTML.Tag.SCRIPT||t==HTML.Tag.STYLE){ignore=Math.max(0,ignore-1);return;}
        if(ignore>0)return;
        vider();
        if(niveau(t)>0)titre=0;
        if(t==HTML.Tag.B||t==HTML.Tag.STRONG)g=Math.max(0,g-1);
        if(t==HTML.Tag.I||t==HTML.Tag.EM)i=Math.max(0,i-1);
        if(t==HTML.Tag.U)u=Math.max(0,u-1);if(t==HTML.Tag.LI)li=Math.max(0,li-1);
      }
      public void handleSimpleTag(HTML.Tag t,javax.swing.text.MutableAttributeSet attrs,int pos){if(t==HTML.Tag.BR)vider();}
      public void flush(){vider();}
    },true);
  }
}
