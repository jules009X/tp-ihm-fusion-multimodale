"""Contrats des lanceurs, sans interface ni installation de paquets."""
from pathlib import Path
from types import SimpleNamespace
from unittest import TestCase, main, mock
import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('ihm_launcher_test', ROOT / 'multimodal/lancer.py')
launcher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(launcher)


def executable(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('#!/bin/sh\nexit 0\n')
    path.chmod(0o755)
    return path


class PlatformChecks(TestCase):
    def test_microphone_diagnostic_matches_platform(self):
        spec=importlib.util.spec_from_file_location('speechlab_platform_test', ROOT/'SpeechLab/app.py')
        app=importlib.util.module_from_spec(spec)
        with mock.patch.object(sys,'path',[str(ROOT/'SpeechLab'),*sys.path]):
            spec.loader.exec_module(app)
        self.assertIn('Linux',app.microphone_hint('linux'))
        self.assertNotIn('macOS',app.microphone_hint('linux'))
        self.assertIn('Windows',app.microphone_hint('win32'))
        self.assertIn('macOS',app.microphone_hint('darwin'))

    def install_fixture(self, managed):
        # Executables factices : aucun telechargement ni paquet installe pendant ce test.
        with tempfile.TemporaryDirectory(prefix='installation Linux avec espaces ') as tmp:
            home=Path(tmp)/'SpeechLab';home.mkdir();shutil.copyfile(ROOT/'SpeechLab/installer-linux.sh',home/'installer-linux.sh')
            tools=Path(tmp)/'bin';tools.mkdir();trace=Path(tmp)/'appels.txt'
            uname=executable(tools/'uname');uname.write_text('#!/bin/sh\nprintf "Linux\\n"\n')
            executable(tools/'espeak-ng')
            python=executable(tools/'python3.11')
            python.write_text('#!/bin/sh\nprintf "%s\\n" "$0" "$@" >> "$IHM_TEST_REPORT"\nif [ "$1" = -m ] && [ "$2" = venv ]; then\n mkdir -p "$3/bin"\n cp "$0" "$3/bin/python"\n chmod +x "$3/bin/python"\nfi\n')
            if managed:
                uv=executable(tools/'uv')
                uv.write_text('#!/bin/sh\nwhile [ "$#" -gt 0 ]; do\n if [ "$1" = --install-dir ]; then shift; target="$1"; fi\n shift\ndone\nmkdir -p "$target/cpython-3.11.18-linux-x86_64-gnu/bin"\ncp "$IHM_FAKE_PY" "$target/cpython-3.11.18-linux-x86_64-gnu/bin/python3.11"\n')
            env={**os.environ,'PATH':str(tools)+os.pathsep+os.defpath,'IHM_TEST_REPORT':str(trace),'IHM_FAKE_PY':str(python)}
            result=subprocess.run(['sh',str(home/'installer-linux.sh')],env=env,capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertTrue((home/'.venv/bin/python').is_file())
            calls=trace.read_text()
            self.assertIn('.venv/bin/python\n-m\npip\ninstall\n-r\nrequirements.txt',calls)
            self.assertIn('.venv/bin/python\napp.py\n--download',calls)

    def test_linux_installer_with_system_python_contract(self):
        self.install_fixture(False)

    def test_linux_installer_with_versioned_uv_python_contract(self):
        self.install_fixture(True)

    def test_processing_linux_java_home_with_spaces(self):
        with tempfile.TemporaryDirectory(prefix='ihm platform ') as tmp:
            home = Path(tmp) / 'Processing Linux'
            home.mkdir()
            jdk = Path(tmp) / 'JDK Linux'
            java = executable(jdk / 'bin/java')
            executable(jdk / 'bin/javac')
            with mock.patch.object(launcher, 'sys', SimpleNamespace(platform='linux')), mock.patch.dict(os.environ, {'PROCESSING_HOME':str(home), 'JAVA_HOME':str(jdk)}, clear=True):
                result = launcher.processing()
            self.assertEqual(result[0], java)
            self.assertIn(str(home / 'core/library/*'), result[3])

    def test_processing_linux_symlink_and_system_jdk(self):
        with tempfile.TemporaryDirectory(prefix='ihm platform ') as tmp:
            home = Path(tmp) / 'Processing Linux'
            script = executable(home / 'processing')
            executable(home / 'java/bin/java')  # runtime sans javac : utiliser le JDK systeme
            jdk = Path(tmp) / 'JDK systeme'
            java = executable(jdk / 'bin/java')
            javac = executable(jdk / 'bin/javac')
            link = Path(tmp) / 'bin/processing'
            link.parent.mkdir(); link.symlink_to(script)
            found = lambda name: str(link) if name=='processing' else str(javac) if name=='javac' else None
            with mock.patch.object(launcher, 'ROOT', Path(tmp)/'projet'), mock.patch.object(launcher, 'sys', SimpleNamespace(platform='linux')), mock.patch.dict(os.environ, {}, clear=True), mock.patch.object(launcher.shutil, 'which', side_effect=found):
                result = launcher.processing()
            self.assertEqual(result[0].resolve(), java.resolve())
            self.assertEqual(result[3], str(home.resolve() / 'core/library/*'))

    def test_processing_windows_layout_retained(self):
        with tempfile.TemporaryDirectory(prefix='ihm platform ') as tmp:
            home = Path(tmp) / 'Processing Windows'; home.mkdir()
            java = executable(home / 'java/bin/java.exe')
            executable(home / 'java/bin/javac.exe')
            windows = SimpleNamespace(name='nt', environ={'PROCESSING_HOME':str(home)}, pathsep=';')
            with mock.patch.object(launcher, 'os', windows), mock.patch.object(launcher, 'sys', SimpleNamespace(platform='win32')):
                result = launcher.processing()
            self.assertEqual(result[0], java)
            self.assertIn(';', result[2])

    def test_linux_jdk_17_required(self):
        with mock.patch.object(launcher.subprocess,'run',return_value=SimpleNamespace(stdout='javac 17.0.17\n')):
            launcher.check_linux_jdk('/jdk/bin/javac')
        with mock.patch.object(launcher.subprocess,'run',return_value=SimpleNamespace(stdout='javac 21.0.2\n')):
            with self.assertRaisesRegex(RuntimeError,'JDK 17 requis'):
                launcher.check_linux_jdk('/jdk/bin/javac')

    def test_missing_jdk_explained(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.object(launcher, 'sys', SimpleNamespace(platform='linux')), mock.patch.dict(os.environ, {'PROCESSING_HOME':tmp}, clear=True), mock.patch.object(launcher.shutil,'which',return_value=None):
                with self.assertRaisesRegex(RuntimeError,'JDK Processing introuvable'):
                    launcher.processing()

    def test_linux_display_missing_before_starting_any_agent(self):
        with mock.patch.object(launcher, 'sys', SimpleNamespace(platform='linux')), mock.patch.dict(os.environ, {'WAYLAND_DISPLAY':'wayland-0'}, clear=True), mock.patch.object(sys,'argv',['lancer.py']):
            with self.assertRaisesRegex(SystemExit,'XWayland'):
                launcher.main()

    def test_linux_espeak_missing_before_starting_any_agent(self):
        with mock.patch.object(launcher, 'sys', SimpleNamespace(platform='linux')), mock.patch.dict(os.environ, {'DISPLAY':':1'}, clear=True), mock.patch.object(sys,'argv',['lancer.py']), mock.patch.object(launcher.shutil,'which',return_value=None):
            with self.assertRaisesRegex(SystemExit,'espeak-ng'):
                launcher.main()

    def test_launcher_quotes_paths_and_arguments(self):
        with tempfile.TemporaryDirectory(prefix='projet IHM avec espaces ') as tmp:
            home = Path(tmp); shutil.copyfile(ROOT/'lancer.sh',home/'lancer.sh')
            (home/'installation').mkdir()
            shutil.copyfile(ROOT/'installation/bootstrap.sh',home/'installation/bootstrap.sh')
            report = home/'arguments.txt'
            python = executable(home/'SpeechLab/.venv/bin/python')
            python.write_text('#!/bin/sh\nprintf "%s\\n" "$@" > "$IHM_TEST_REPORT"\n')
            result = subprocess.run(['sh',str(home/'lancer.sh'),'--simule','deux mots'],env={**os.environ,'IHM_TEST_REPORT':str(report)},capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertEqual(report.read_text().splitlines(),['-u','installation/prepare.py','--simule','deux mots'])

    def test_posix_scripts_syntax(self):
        for path in ['lancer.sh','installation/bootstrap.sh','SpeechLab/installer-linux.sh','lancer.command','multimodal/arreter.command']:
            subprocess.run(['sh','-n',str(ROOT/path)],check=True)

    @__import__('unittest').skipUnless(sys.platform=='darwin','verification du garde-fou Mac')
    def test_linux_installer_refuses_mac_without_touching_venv(self):
        before = (ROOT/'SpeechLab/.venv/pyvenv.cfg').read_bytes()
        result = subprocess.run(['sh',str(ROOT/'SpeechLab/installer-linux.sh')],capture_output=True,text=True)
        self.assertNotEqual(result.returncode,0)
        self.assertIn('Linux uniquement',result.stderr)
        self.assertEqual(before,(ROOT/'SpeechLab/.venv/pyvenv.cfg').read_bytes())


if __name__=='__main__':
    main(verbosity=2)
