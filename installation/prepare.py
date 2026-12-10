"""Premier lancement en ligne ; toutes les installations portables restent locales."""
from contextlib import contextmanager
import ctypes.util
import hashlib
import importlib.metadata
import json
import os
from pathlib import Path
import platform
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / '.runtime'
SPEECH = ROOT / 'SpeechLab'
MANIFEST = json.loads((ROOT / 'installation/downloads.json').read_text(encoding='utf-8'))


def run(command, **kwargs):
    return subprocess.run([str(x) for x in command], check=True, **kwargs)


@contextmanager
def installation_lock():
    # Verrou du noyau : libere meme si le premier lancement est interrompu.
    RUNTIME.mkdir(exist_ok=True)
    with open(RUNTIME / 'installation.lock', 'a+b') as handle:
        handle.seek(0); handle.write(b'0'); handle.flush(); handle.seek(0)
        try:
            if os.name == 'nt':
                import msvcrt
                msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            raise RuntimeError('Une preparation est deja en cours. Attendre sa fin avant de relancer.')
        try:
            yield
        finally:
            if os.name == 'nt':
                handle.seek(0); msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)
            else:
                fcntl.flock(handle, fcntl.LOCK_UN)


def target():
    machine = platform.machine().lower()
    arch = {'amd64':'x64', 'x86_64':'x64', 'arm64':'aarch64', 'aarch64':'aarch64'}.get(machine)
    system = {'darwin':'macos', 'win32':'windows', 'linux':'linux'}.get(sys.platform)
    if not arch or not system or (system == 'windows' and arch != 'x64'):
        raise RuntimeError('Systeme non pris en charge : Mac Intel/Apple Silicon, Windows x64, Linux x64/ARM64 requis.')
    return system, arch


def download(url, filename, sha256=None, size=None):
    """HTTPS officiel, fichier provisoire puis renommage ; reprise possible apres echec."""
    filename = Path(filename)
    filename.parent.mkdir(parents=True, exist_ok=True)
    def valid():
        if not filename.is_file() or filename.stat().st_size == 0: return False
        if size and filename.stat().st_size != size: return False
        if not sha256: return True
        with open(filename, 'rb') as handle:
            return hashlib.file_digest(handle, 'sha256').hexdigest() == sha256
    if valid(): return filename
    print('Telechargement :', filename.name, flush=True)
    request = urllib.request.Request(url, headers={'User-Agent':'TP-IHM-first-launch'})
    partial = filename.with_suffix(filename.suffix + '.part')
    try:
        with urllib.request.urlopen(request, timeout=90) as response, open(partial, 'wb') as output:
            shutil.copyfileobj(response, output)
        partial.replace(filename)
        if not valid():
            filename.unlink()
            raise RuntimeError('Telechargement incomplet ou empreinte incorrecte : ' + filename.name)
    finally:
        partial.unlink(missing_ok=True)
    return filename


def unpack(archive, directory):
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    if zipfile.is_zipfile(archive):
        with zipfile.ZipFile(archive) as source:
            for entry in source.infolist():
                destination = (directory / entry.filename).resolve()
                if not destination.is_relative_to(directory.resolve()):
                    raise RuntimeError('Chemin inattendu dans une archive.')
                if stat.S_ISLNK(entry.external_attr >> 16):
                    link = source.read(entry).decode('utf-8')
                    if not (destination.parent/link).resolve().is_relative_to(directory.resolve()):
                        raise RuntimeError('Lien inattendu dans une archive.')
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    destination.symlink_to(link)
                    continue
                source.extract(entry, directory)
                mode = (entry.external_attr >> 16) & 0o777
                if mode and os.name != 'nt': destination.chmod(mode)
    else:
        with tarfile.open(archive) as source:
            source.extractall(directory, filter='data')


def linux_dependencies(microphone=True, native_voice=True):
    if not sys.platform.startswith('linux'): return
    if not os.environ.get('DISPLAY'):
        raise RuntimeError('Une session graphique X11 ou Wayland avec XWayland est necessaire (DISPLAY absent).')
    libraries = (['portaudio', 'gomp'] if microphone else []) + ['X11', 'Xrender', 'Xtst', 'Xi', 'fontconfig']
    missing = [name for name in libraries if not ctypes.util.find_library(name)]
    if native_voice and not shutil.which('espeak-ng'): missing.append('espeak-ng')
    if not missing: return
    packages = ['libx11-6', 'libxext6', 'libxi6', 'libxrender1', 'libxtst6',
                'fontconfig', 'fonts-dejavu-core']
    if native_voice: packages += ['espeak-ng', 'libasound2-plugins']
    if microphone: packages += ['libportaudio2', 'libgomp1']
    if not shutil.which('apt-get'):
        raise RuntimeError('Bibliotheques Linux manquantes : ' + ', '.join(missing) +
                           '. Installer leurs equivalents avec le gestionnaire de paquets ; voir multimodal/LINUX.md.')
    print('Installation des composants audio/graphiques Linux. Le systeme peut demander votre mot de passe.', flush=True)
    prefix = [] if os.geteuid() == 0 else ['pkexec'] if shutil.which('pkexec') else ['sudo']
    run([*prefix, 'apt-get', 'update'])
    run([*prefix, 'apt-get', 'install', '-y', *packages])
    still_missing = [name for name in libraries if not ctypes.util.find_library(name)]
    if still_missing or (native_voice and not shutil.which('espeak-ng')):
        raise RuntimeError('Composants Linux encore absents : ' + ', '.join(still_missing))


def windows_runtime():
    if os.name != 'nt': return
    import winreg
    try:
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE,
                            r'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64',
                            0, winreg.KEY_READ | winreg.KEY_WOW64_64KEY) as key:
            if winreg.QueryValueEx(key, 'Installed')[0] == 1: return
    except OSError:
        pass
    print('Preparation du runtime audio Microsoft. Accepter la demande Windows si elle apparait.', flush=True)
    installer = download('https://aka.ms/vs/17/release/vc_redist.x64.exe', RUNTIME/'downloads/vc_redist.x64.exe')
    script = "$ErrorActionPreference='Stop'; $p=Start-Process -FilePath $env:IHM_VC_INSTALLER -ArgumentList '/install','/passive','/norestart' -Verb RunAs -Wait -PassThru; exit $p.ExitCode"
    result = subprocess.run(['powershell.exe', '-NoProfile', '-Command', script],
                            env={**os.environ, 'IHM_VC_INSTALLER':str(installer)})
    if result.returncode not in (0, 1638, 3010):
        raise RuntimeError('Installation du runtime Visual C++ refusee ou echouee. Relancer apres installation.')


def dependencies_ready():
    for line in (SPEECH / 'requirements.txt').read_text().splitlines():
        if not line.strip(): continue
        if 'sys_platform == "win32"' in line and sys.platform != 'win32': continue
        name, version = line.split(';')[0].strip().split('==')
        try:
            if importlib.metadata.version(name) != version: return False
        except importlib.metadata.PackageNotFoundError:
            return False
    return True


def python_dependencies():
    if sys.version_info[:2] != (3, 11): raise RuntimeError('Python 3.11 requis.')
    if not dependencies_ready():
        print('Installation des bibliotheques vocales dans le projet...', flush=True)
        run([sys.executable, '-m', 'pip', 'install', '-r', SPEECH/'requirements.txt'])
    # Charge aussi les bibliotheques natives : un pip installe ne suffit pas.
    run([sys.executable, '-c', 'import tkinter, sounddevice, ctranslate2, faster_whisper, filelock'])
    config = json.loads((SPEECH/'config.json').read_text())
    model = SPEECH / config['model_directory']
    # Les quatre fichiers sont ceux utilises par Faster-Whisper small.
    if not all((model/name).is_file() and (model/name).stat().st_size > 0
               for name in ['config.json','model.bin','tokenizer.json','vocabulary.txt']):
        env = {**os.environ, 'HF_HOME':str(SPEECH/'models/.hub'), 'HF_HUB_OFFLINE':'0'}
        run([sys.executable, SPEECH/'app.py', '--download'], env=env)


def java_home(directory):
    suffix = '.exe' if os.name == 'nt' else ''
    candidates = [Path(directory), Path(directory)/'Contents/Home']
    for home in candidates:
        javac = home / ('bin/javac'+suffix)
        if javac.is_file():
            result = subprocess.run([str(javac), '-version'], capture_output=True, text=True)
            if result.returncode == 0 and result.stdout.strip().startswith('javac 17.'):
                return home
    return None


def processing_environment():
    system, arch = target()
    suffix = '.zip' if system in ('windows','macos') else '.tgz'
    p_arch = 'arm64' if system == 'linux' and arch == 'aarch64' else arch
    filename = f'processing-4.3.3-{system}-{p_arch}{suffix}'
    candidates = []
    if os.environ.get('PROCESSING_HOME'): candidates.append(Path(os.environ['PROCESSING_HOME']))
    if system == 'macos': candidates.append(Path('/Applications/Processing.app'))
    candidates.extend(p for p in ROOT.glob('processing*') if p.is_dir())
    binary = shutil.which('processing') or shutil.which('processing-java')
    if binary: candidates.append(Path(binary).resolve().parent)
    local = RUNTIME / ('processing-'+system+'-'+arch)
    candidates.extend(local.rglob('Processing.app'))
    candidates.extend(p.parent.parent for p in local.rglob('core/library') if p.is_dir())
    def is_processing(home):
        app = home/'Contents/Java' if (home/'Contents/Java').is_dir() else home
        version = app/'lib/version.txt'
        return (app/'core/library/core.jar').is_file() and (app/'modes/java/mode').is_dir() and version.is_file() and version.read_text().strip() == '4.3.3'
    home = next((p for p in candidates if is_processing(p)), None)
    if home is None:
        asset = MANIFEST['processing'][filename]
        archive = download(asset['url'], RUNTIME/'downloads'/filename, sha256=asset.get('sha256'), size=asset['size'])
        with tempfile.TemporaryDirectory(dir=RUNTIME) as temporary:
            unpack(archive, temporary)
            matches = [p for p in Path(temporary).rglob('Processing.app') if is_processing(p)]
            matches.extend(p.parent.parent for p in Path(temporary).rglob('core/library') if is_processing(p.parent.parent))
            if not matches: raise RuntimeError('Processing extrait mais architecture introuvable.')
            extracted = matches[0]
            local.mkdir(parents=True, exist_ok=True)
            destination = local / extracted.name
            if destination.exists(): raise RuntimeError('Installation Processing locale incomplete ; verifier .runtime avant de relancer.')
            shutil.move(str(extracted), destination)
            home = destination
    os.environ['PROCESSING_HOME'] = str(home)
    jdk_candidates = [Path(os.environ['JAVA_HOME'])] if os.environ.get('JAVA_HOME') else []
    jdk_candidates += list(home.glob('Contents/PlugIns/*/Contents/Home'))
    jdk_candidates += [home/'java', home/'runtime', home/'lib/runtime', RUNTIME/'jdk17']
    javac = shutil.which('javac')
    if javac: jdk_candidates.append(Path(javac).resolve().parent.parent)
    jdk = next((found for p in jdk_candidates if (found := java_home(p))), None)
    if jdk is None:
        os_name = 'mac' if system == 'macos' else system
        a_arch = 'aarch64' if arch == 'aarch64' else 'x64'
        package = MANIFEST['jdk17'][os_name+'-'+a_arch]
        archive = download(package['url'], RUNTIME/'downloads'/package['name'], sha256=package['sha256'], size=package['size'])
        with tempfile.TemporaryDirectory(dir=RUNTIME) as temporary:
            unpack(archive, temporary)
            candidates = [p.parent.parent for p in Path(temporary).rglob('javac'+('.exe' if os.name=='nt' else ''))]
            jdk = next((found for p in candidates if (found := java_home(p))), None)
            if not jdk: raise RuntimeError('Le telechargement ne contient pas de JDK 17 utilisable.')
            destination = RUNTIME/'jdk17'
            if destination.exists(): raise RuntimeError('JDK local incomplet ; verifier .runtime/jdk17 avant de relancer.')
            shutil.move(str(jdk), destination); jdk = destination
    os.environ['JAVA_HOME'] = str(jdk)
    print('Processing 4.3.3 et Java 17 disponibles.', flush=True)


def main():
    try:
        tp6 = '--tp6' in sys.argv[1:]
        if tp6 and os.name != 'nt' and not any(arg in sys.argv for arg in ('--build-only', '--external-voice', '--prepare-only')):
            raise RuntimeError('Le TP6 utilise ppilot5 officiel (Windows/SAPI5). Sur Mac/Linux, compiler avec --build-only ou connecter un ppilot5 Windows avec --external-voice. La palette TP3-5 reste independante.')
        with installation_lock():
            target()
            # Ne pas installer pendant qu'une demonstration tourne deja.
            sys.path.insert(0, str(ROOT/'multimodal'))
            import lancer
            if not tp6 and lancer.existing_agents():
                raise RuntimeError('La palette est deja ouverte. Fermer sa fenetre avant de relancer.')
            linux_dependencies(microphone=not tp6, native_voice=not tp6)
            if not tp6:
                windows_runtime()
                python_dependencies()
            processing_environment()
        arguments = sys.argv[1:]
        if '--prepare-only' in arguments:
            print('Preparation terminee. Aucun agent lance.', flush=True)
            return
        # Remplacer le processus garde les signaux et la fermeture du lanceur.
        if tp6: arguments.remove('--tp6')
        command = [sys.executable, '-u', str(ROOT/('TP6/lancer.py' if tp6 else 'multimodal/lancer.py')), *arguments]
        if os.name == 'nt':
            raise SystemExit(subprocess.call(command))
        os.execv(sys.executable, command)
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        print('Preparation interrompue :', error, file=sys.stderr)
        raise SystemExit(1)


if __name__ == '__main__':
    main()
