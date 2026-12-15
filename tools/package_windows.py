"""Build a single Windows wizard with a reviewed source-only payload."""
from hashlib import sha256
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile, ZIP_DEFLATED, ZipInfo

from package_online import ROOT, inputs, NAME


def payload(path):
    files = dict((name, data) for name, data, _ in inputs())
    required = ['LICENSE', 'docs/reference/code_match_report.json',
                'tools/code_match/MeasureCode.java', 'tools/code_match/RestoreMxmlNamespaces.java',
                'tools/code_match/classes.txt', 'tools/app.xml', 'tools/paths.py',
                'tools/windows_build.py', 'tools/prepare_build.py', 'tools/export_source.py', 'tools/clean_source.py',
                'tools/recover_embeds.py', 'tools/overlay.py', 'tools/measure_code.py',
                'tools/member_cleanup.json', 'tools/codegen_cleanup.json', 'tools/initializer_cleanup.json']
    required.extend(n for n in files if n.startswith('multiplayer/') and '/server/' not in n)
    # Use the exact compiler ordering from the independent reference target.
    shell = files['tools/build.sh'].decode().replace('\\\n', '')
    groups = re.findall(r'^INCLUDES\+?="([^"]+)"$', shell, re.M)
    if len(groups) != 3:
        raise ValueError('Review compiler includes')
    with ZipFile(path, 'w') as archive:
        def add(name, data):
            archive.writestr(ZipInfo(name, (2000, 1, 1, 0, 0, 0)), data, ZIP_DEFLATED)
        for name in required:
            add(name, files[name])
        add('tools/includes.txt', ''.join(groups).replace('\\$', '$'))


if __name__ == '__main__':
    out = ROOT / 'build/releases'
    out.mkdir(exist_ok=True, parents=True)
    bundle = ROOT / 'build/wizard.zip'
    payload(bundle)
    exe = out / (NAME + '-setup.exe')
    subprocess.run(['mcs', '-target:winexe', '-platform:x64', '-optimize+',
                    '-r:System.Windows.Forms', '-r:System.Drawing', '-r:System.IO.Compression',
                    '-r:System.IO.Compression.FileSystem', '-resource:' + str(bundle) + ',kit',
                    '-out:' + str(exe), ROOT / 'tools/WindowsSetup.cs'], check=True)
    digest = sha256(exe.read_bytes()).hexdigest()
    exe.with_suffix('.exe.sha256').write_text(f'{digest}  {exe.name}\n')
    print(digest, exe)
