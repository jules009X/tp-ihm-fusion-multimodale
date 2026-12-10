"""Tests Java des vraies classes compilées par le dernier lancement (sans réseau)."""
from pathlib import Path
import sys
import os
import tempfile
import subprocess
root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'multimodal'))
from lancer import processing
java,javac,_,core=processing()
work=Path(sys.argv[1]) if len(sys.argv)>1 else Path((root/'multimodal/dernier-journal.txt').read_text())
output=Path(tempfile.mkdtemp(prefix='ihm-unified-check-'))
cp=os.pathsep.join(map(str,[output,work/'Palette',work/'Fusion',work/'VocalSimulator',work/'OneDollarIvyMultimodal',root/'OneDollarIvy/code/ivy-java-1.2.18.jar',core]))
subprocess.run([javac,'-encoding','UTF-8','-sourcepath',str(Path(__file__).parent),'-cp',cp,'-d',str(output),str(Path(__file__).with_name('UnifiedChecks.java')),str(Path(__file__).with_name('FusionChecks.java')),str(Path(__file__).with_name('GuideChecks.java'))],check=True)
subprocess.run([java,'-cp',cp,'UnifiedChecks',str(root/'OneDollarIvyMultimodal')],check=True)

subprocess.run([java,"-cp",cp,"FusionChecks"],check=True)
subprocess.run([java,"-cp",cp,"GuideChecks",str(root/'OneDollarIvyMultimodal')],check=True)
