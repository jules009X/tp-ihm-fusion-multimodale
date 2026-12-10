"""Compiler et lancer le TP6, sans modele Whisper ni acces au microphone."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import threading
import time

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'multimodal'))
from lancer import processing
from processes import WindowsJob


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-only',action='store_true')
    parser.add_argument('--external-voice',action='store_true',help='ppilot5 du professeur lance separement sur le meme bus')
    parser.add_argument('--bus',default='239.255.0.2:2010')
    parser.add_argument('--voice',help='nom exact de la voix Windows SAPI5 (sinon, choix de ppilot5)')
    args=parser.parse_args()
    if not args.build_only and not args.external_voice and os.name!='nt':
        raise SystemExit('ppilot5 v3.3 officiel exige Windows/SAPI5. Sur Mac/Linux : --build-only pour compiler, ou --external-voice avec un vrai ppilot5 Windows sur le meme bus. Aucun remplacement vocal ne sera lance.')
    if not args.build_only and not args.external_voice:
        existing=subprocess.run(['powershell.exe','-NoProfile','-Command',"if (Get-Process -Name ppilot5 -ErrorAction SilentlyContinue) { exit 1 }"],check=False)
        if existing.returncode:
            raise SystemExit('ppilot5 est deja ouvert. Le fermer ou utiliser --external-voice pour le conserver.')
    runtime=ROOT/'.runtime';runtime.mkdir(exist_ok=True)
    lock=open(runtime/'tp6.lock','a+b');lock.seek(0);lock.write(b'0');lock.flush();lock.seek(0)
    try:
        if os.name=='nt':
            import msvcrt
            msvcrt.locking(lock.fileno(),msvcrt.LK_NBLCK,1)
        else:
            import fcntl
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    except OSError:
        raise SystemExit('Le TP6 est deja ouvert. Fermer sa fenetre avant de relancer.')
    java,javac,compiler,core=processing();ivy=ROOT/'TP6/code/ivy-java-1.2.18.jar'
    work=Path(tempfile.mkdtemp(prefix='ihm-tp6-'));(runtime/'tp6-dernier-journal.txt').write_text(str(work),encoding='utf-8')
    print('Journaux TP6 :',work,flush=True)
    with open(work/'compilation.log','w') as log:
        result=subprocess.run([java,'-cp',compiler,'processing.mode.java.Commander',f'--sketch={ROOT/"TP6"}',f'--output={work/"TP6"}','--build'],stdout=log,stderr=subprocess.STDOUT)
    if result.returncode:raise SystemExit((work/'compilation.log').read_text(errors='replace'))
    if args.build_only:
        print('Compilation TP6 reussie.');return
    children=[];logs=[];readers=[];job=WindowsJob()
    trace=open(work/'trace.jsonl','a',encoding='utf-8');trace_lock=threading.Lock()
    def spawn(name,command):
        log=open(work/(name+'.log'),'w',encoding='utf-8');logs.append(log)
        child=subprocess.Popen([str(x) for x in command],cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8',errors='replace',start_new_session=os.name!='nt')
        children.append(child);job.add(child)
        def capture():
            for line in child.stdout:
                record={'timestamp':datetime.now(timezone.utc).isoformat(timespec='milliseconds'),'agent':name,'line':line.rstrip()}
                with trace_lock:
                    log.write(record['timestamp']+' '+line);log.flush();trace.write(json.dumps(record,ensure_ascii=False)+'\n');trace.flush()
        reader=threading.Thread(target=capture,daemon=True);reader.start();readers.append(reader)
        return child
    signal.signal(signal.SIGTERM,lambda *_:sys.exit(143))
    try:
        props=[f'-Dtp6.bus={args.bus}']
        if not args.external_voice:
            command=[ROOT/'TP6/tools/ppilot5/ppilot5.exe','-b',args.bus,'-r','ppilot5']
            if args.voice: command.extend(['-o',args.voice])
            spawn('ppilot5',command)
        app=spawn('lecteur',[java,*props,'-cp',os.pathsep.join([str(work/'TP6'),str(ivy),core]),'processing.core.PApplet',f'--sketch-path={ROOT/"TP6"}','TP6'])
        print('Lecteur TP6 lance. La lecture exige la connexion du ppilot5 officiel. Fermer la fenetre arrete les agents lances ici ; un ppilot5 externe reste sous votre controle.',flush=True)
        while app.poll() is None:
            if any(p.poll() is not None for p in children if p is not app):raise RuntimeError('Agent vocal arrete. Consulter '+str(work))
            time.sleep(.2)
        if app.returncode:raise RuntimeError('Le lecteur a echoue. Consulter '+str(work))
    except KeyboardInterrupt:
        print('Arret du TP6.')
    finally:
        for child in reversed(children):
            if child.poll() is None:
                if os.name=='nt':child.terminate()
                else:
                    try:os.killpg(child.pid,signal.SIGTERM)
                    except ProcessLookupError:pass
        for child in children:
            try:child.wait(timeout=4)
            except subprocess.TimeoutExpired:child.kill();child.wait()
            if os.name!='nt':
                try:os.killpg(child.pid,signal.SIGKILL)
                except ProcessLookupError:pass
        job.close()
        for reader in readers:reader.join(timeout=1)
        for log in logs:log.close()
        trace.close();lock.close()


if __name__=='__main__':main()
