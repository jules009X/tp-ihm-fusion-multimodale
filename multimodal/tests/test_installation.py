"""Tests cibles de l'installation ; aucun paquet systeme ni modele telecharge."""
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
from unittest import TestCase, main, mock
import zipfile

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('ihm_preparation_test', ROOT/'installation/prepare.py')
setup = importlib.util.module_from_spec(spec); spec.loader.exec_module(setup)


class InstallationChecks(TestCase):
    def test_platform_architectures(self):
        for system,machine,expected in [('darwin','arm64',('macos','aarch64')),('darwin','x86_64',('macos','x64')),('win32','AMD64',('windows','x64')),('linux','aarch64',('linux','aarch64')),('linux','x86_64',('linux','x64'))]:
            with mock.patch.object(setup.sys,'platform',system),mock.patch.object(setup.platform,'machine',return_value=machine):
                self.assertEqual(setup.target(),expected)
        with mock.patch.object(setup.platform,'machine',return_value='i686'):
            with self.assertRaises(RuntimeError): setup.target()

    def test_incomplete_download_never_becomes_a_cached_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'download.zip';digest=hashlib.sha256(b'complete').hexdigest()
            with mock.patch.object(setup.urllib.request,'urlopen',return_value=io.BytesIO(b'incomplete')):
                with self.assertRaisesRegex(RuntimeError,'incomplet'): setup.download('https://example.test/a',path,sha256=digest)
            self.assertFalse(path.exists());self.assertFalse(path.with_suffix('.zip.part').exists())
            with mock.patch.object(setup.urllib.request,'urlopen',return_value=io.BytesIO(b'complete')):
                setup.download('https://example.test/a',path,sha256=digest)
            with mock.patch.object(setup.urllib.request,'urlopen',side_effect=AssertionError('aucun reseau au second passage')):
                self.assertEqual(setup.download('https://example.test/a',path,sha256=digest),path)

    def test_zip_permissions_and_escape(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive=Path(tmp)/'app.zip';folder=Path(tmp)/'extrait'
            with zipfile.ZipFile(archive,'w') as z:
                info=zipfile.ZipInfo('app/bin/java');info.external_attr=0o100755<<16;z.writestr(info,b'java')
            setup.unpack(archive,folder)
            if os.name!='nt':self.assertEqual((folder/'app/bin/java').stat().st_mode&0o777,0o755)
            with zipfile.ZipFile(archive,'w') as z:z.writestr('../outside','refus')
            with self.assertRaisesRegex(RuntimeError,'Chemin inattendu'):setup.unpack(archive,folder)
            self.assertFalse((Path(tmp)/'outside').exists())

    def test_existing_mac_processing_and_jdk_reused_without_network(self):
        with tempfile.TemporaryDirectory(prefix='installation avec espaces ') as tmp:
            home=Path(tmp)/'Processing.app';app=home/'Contents/Java'
            (app/'core/library').mkdir(parents=True);(app/'core/library/core.jar').write_text('jar')
            (app/'modes/java/mode').mkdir(parents=True);(app/'lib').mkdir();(app/'lib/version.txt').write_text('4.3.3')
            jdk=home/'Contents/PlugIns/JDK/Contents/Home';(jdk/'bin').mkdir(parents=True)
            (jdk/'bin/javac').write_text('javac')
            with mock.patch.dict(os.environ,{'PROCESSING_HOME':str(home)},clear=True),mock.patch.object(setup,'ROOT',Path(tmp)),mock.patch.object(setup,'RUNTIME',Path(tmp)/'.runtime'),mock.patch.object(setup,'target',return_value=('macos','aarch64')),mock.patch.object(setup,'download',side_effect=AssertionError('pas de telechargement')),mock.patch.object(setup.subprocess,'run',return_value=subprocess.CompletedProcess([],0,'javac 17.0.8\n','')):
                setup.processing_environment()
                self.assertEqual(os.environ['PROCESSING_HOME'],str(home));self.assertEqual(os.environ['JAVA_HOME'],str(jdk))

    def test_complete_model_does_not_download_again(self):
        with tempfile.TemporaryDirectory() as tmp:
            speech=Path(tmp);(speech/'config.json').write_text(json.dumps({'model_directory':'models/small'}))
            model=speech/'models/small';model.mkdir(parents=True)
            for name in ['config.json','model.bin','tokenizer.json','vocabulary.txt']:(model/name).write_text('present')
            with mock.patch.object(setup,'SPEECH',speech),mock.patch.object(setup,'dependencies_ready',return_value=True),mock.patch.object(setup,'run') as command:
                setup.python_dependencies()
                self.assertEqual(command.call_count,1)
                self.assertIn('import tkinter',command.call_args.args[0][-1])
            (model/'model.bin').unlink()
            with mock.patch.object(setup,'SPEECH',speech),mock.patch.object(setup,'dependencies_ready',return_value=True),mock.patch.object(setup,'run') as command:
                setup.python_dependencies()
                self.assertEqual(command.call_count,2);self.assertEqual(command.call_args.args[0][-1],'--download')
                self.assertEqual(command.call_args.kwargs['env']['HF_HUB_OFFLINE'],'0')

    def test_linux_missing_packages_are_not_ignored(self):
        with mock.patch.object(setup.sys,'platform','linux'),mock.patch.dict(os.environ,{'DISPLAY':':1'},clear=True),mock.patch.object(setup.ctypes.util,'find_library',return_value=None),mock.patch.object(setup.shutil,'which',return_value=None),mock.patch.object(setup,'run') as command:
            with self.assertRaisesRegex(RuntimeError,'Bibliotheques Linux manquantes'):setup.linux_dependencies()
            command.assert_not_called()

    def test_windows_script_uses_literal_paths_and_argument_arrays(self):
        bat=(ROOT/'lancer.bat').read_text();ps=(ROOT/'installation/bootstrap.ps1').read_text()
        self.assertIn('-File "%~dp0installation\\bootstrap.ps1" %*',bat)
        self.assertIn("& $python -u 'installation\\prepare.py' @args",ps)
        self.assertIn('Expand-Archive -LiteralPath',ps)
        self.assertNotIn('Invoke-Expression',ps)

    def test_manifest_has_each_required_binary(self):
        for name in ['mac-aarch64','mac-x64','windows-x64','linux-x64','linux-aarch64']:
            asset=setup.MANIFEST['jdk17'][name];self.assertEqual(len(asset['sha256']),64)
            self.assertTrue(asset['url'].startswith('https://github.com/adoptium/temurin17-binaries/'))
        for asset in setup.MANIFEST['uv'].values():self.assertEqual(len(asset['sha256']),64)


if __name__=='__main__':main(verbosity=2)
