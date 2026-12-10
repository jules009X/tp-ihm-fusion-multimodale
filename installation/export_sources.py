"""Archive du projet courant, sans environnements, caches ni ancien travail Python."""
import hashlib
import json
import re
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ['installation', 'multimodal', 'Palette', 'Fusion', 'OneDollarIvy',
           'OneDollarIvyMultimodal', 'VocalSimulator', 'SpeechLab', 'SpeechAgent', 'TTSAgent',
           'TP6', 'rendu']
EXCLUDE = {'.git', '.venv', '.python', '.uv-cache', '__pycache__', 'models',
           'captures', 'traces', '.runtime'}


def export(destination):
    files = [ROOT/name for name in ['README.md', '.gitignore', 'lancer.command', 'lancer.bat', 'lancer.sh']]
    for folder in FOLDERS:
        files.extend(p for p in (ROOT/folder).rglob('*') if p.is_file()
                     and not any(part in EXCLUDE for part in p.relative_to(ROOT).parts)
                     and p.name not in {'.DS_Store', 'dernier-journal.txt'}
                     and p.name != 'VALIDATION.md'
                     and not p.name.startswith(('validation_', 'TESTS'))
                     and p.suffix not in {'.pyc', '.class', '.log', '.zip', '.wav'})
    checksums = {}
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(set(files)):
            name = path.relative_to(ROOT).as_posix()
            data = path.read_bytes()
            if path.suffix in {'.md', '.txt'}:
                # La documentation publique utilise des chemins d'exemple.
                try:
                    text = data.decode('utf-8')
                except UnicodeDecodeError:
                    text = None  # Documentation originale ppilot5 en Windows-1252.
                if text is not None:
                    text = text.replace(str(ROOT), '/chemin/vers/TP_IHM')
                    data = text.encode('utf-8')
            if name == 'README.md':
                # L'ancien projet Python reste intact dans le dossier de travail.
                text = data.decode('utf-8').split('\n---\n', 1)[0]
                text = text.replace('La vérification avant vidéo et les traces sont dans [le bilan de validation](multimodal/traces/avant_video/VALIDATION.md).',
                                    'Les traces originales de validation restent conservées dans le dossier de travail Mac.')
                data = (text+'\n').encode('utf-8')
            info = zipfile.ZipInfo.from_file(path, 'TP_IHM/'+name)
            archive.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED)
            checksums[name] = hashlib.sha256(data).hexdigest()
        archive.writestr('TP_IHM/installation/source-sha256.json',json.dumps(checksums,indent=2)+'\n')
    print(f'{destination} : {len(checksums)} fichiers sources/ressources, {Path(destination).stat().st_size} octets')


if __name__ == '__main__':
    export(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'TP_IHM_multiplateforme.zip')
