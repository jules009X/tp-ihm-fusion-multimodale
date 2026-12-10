"""Exporter un essai du journal courant : JSONL complet et CSV pour les chronogrammes."""
from pathlib import Path
import argparse
import csv
import json
from datetime import datetime

ROOT=Path(__file__).resolve().parent.parent

def export(label, source, start=0, stop=None):
    records=[json.loads(line) for line in Path(source).read_text(encoding='utf-8').splitlines() if line.strip()]
    records=records[start:stop]
    output=ROOT/'multimodal/traces';output.mkdir(exist_ok=True)
    target=output/label
    target.with_suffix('.jsonl').write_text(''.join(json.dumps(r,ensure_ascii=False)+'\n' for r in records),encoding='utf-8')
    with target.with_suffix('.csv').open('w',newline='',encoding='utf-8-sig') as file:
        writer=csv.writer(file);writer.writerow(['timestamp_utc','elapsed_ms','agent','etape','message'])
        first=records[0]['epoch_ms'] if records else 0
        for record in records:
            text=record['line'];kind='diagnostic'
            if text.startswith('USER '):kind='action utilisateur'
            elif 'AUDIO :' in text:kind='transcription et concepts'
            elif text.startswith('VISIBLE ') or text.startswith('Objet :'):kind='effet visible Palette'
            elif 'ENVOI' in text or 'Ivy envoi' in text:kind='emission Ivy'
            elif text.startswith('RECU '):kind='reception Ivy'
            elif record['agent']=='Fusion' and ('Parole :' in text or 'Geste :' in text or 'pret' in text or 'Incomplete' in text):kind='decision Fusion'
            writer.writerow([record['timestamp'],record['epoch_ms']-first,record['agent'],kind,text])
    return target

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('label');parser.add_argument('--start',type=int,default=0);parser.add_argument('--stop',type=int)
    parser.add_argument('--source',type=Path)
    args=parser.parse_args()
    if not args.label.replace('_','').replace('-','').isalnum():parser.error('Nom simple requis')
    source=args.source or Path((ROOT/'multimodal/dernier-journal.txt').read_text())/'trace.jsonl'
    print(export(args.label,source,args.start,args.stop))
