"""Build a single Windows wizard with a reviewed source-only payload."""
import argparse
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
                'tools/lobby_host.py', 'tools/direct.py', 'tools/windows_build.py', 'tools/prepare_build.py', 'tools/export_source.py', 'tools/clean_source.py',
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
    parser = argparse.ArgumentParser()
    parser.add_argument('--steam', type=Path, help='Local Steamworks SDK root')
    rights = parser.add_mutually_exclusive_group()
    rights.add_argument('--public-runtime', action='store_true', help='Bundle the redistributable DLL for the unofficial playtest')
    rights.add_argument('--private-runtime', action='store_true', help='Include the authorized Valve runtime for private testing only')
    parser.add_argument('--compiler', type=Path, help='Path to Windows x64 C++ cross-compiler')
    args = parser.parse_args()
    extras = []
    if args.steam:
        if not args.compiler or not (args.private_runtime or args.public_runtime):
            parser.error('Specify --compiler and choose --private-runtime or --public-runtime')
        runtime = args.steam / 'redistributable_bin/win64/steam_api64.dll'
        if sha256(runtime.read_bytes()).hexdigest() != 'e6d9bafb9a41e42fba7b21553db49f8719027af3f0deb23ff86cfc44d60e776d':
            parser.error('Expected Steamworks 1.65 x64 runtime')
        compiler = args.compiler.absolute()
        license_path = compiler.parent.parent / 'LICENSE.TXT'
        windres = compiler.with_name('x86_64-w64-mingw32-windres')
        directory = ROOT / 'build/steam-win'
        subprocess.run(['cmake', '-S', ROOT / 'probes/steam', '-B', directory,
                        '-DSDK=' + str(args.steam.resolve()), '-DCMAKE_SYSTEM_NAME=Windows',
                        '-DCMAKE_CXX_COMPILER=' + str(compiler), '-DCMAKE_RC_COMPILER=' + str(windres),
                        '-DCMAKE_BUILD_TYPE=Release'], check=True)
        subprocess.run(['cmake', '--build', directory], check=True)
        extras = ['-define:STEAM_TEST', '-resource:' + str(directory/'gaz_probe.exe') + ',probe',
                  '-resource:' + str(runtime) + ',steam64',
                  '-resource:' + str(license_path) + ',llvmLicense', ROOT/'tools/SteamSetup.cs']
    exe = out / (NAME + ('-steam.4' if args.steam else '-direct.1') + '-setup.exe')
    # Target Framework reference assemblies, not the host Mono runtime's extra APIs.
    subprocess.run(['mcs', '-sdk:4.6.2', '-target:winexe', '-platform:x64', '-optimize+',
                    '-r:System.Windows.Forms', '-r:System.Drawing', '-r:System.IO.Compression',
                    '-r:System.IO.Compression.FileSystem', '-resource:' + str(bundle) + ',kit',
                    '-out:' + str(exe), ROOT / 'tools/WindowsSetup.cs', *extras], check=True)
    digest = sha256(exe.read_bytes()).hexdigest()
    exe.with_suffix('.exe.sha256').write_text(f'{digest}  {exe.name}\n')
    print(digest, exe)
