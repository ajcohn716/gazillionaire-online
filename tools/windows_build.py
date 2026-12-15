"""Build the private Windows client inside a fresh per-user setup directory."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from paths import ROOT, DATA
from export_source import check

SDK = ROOT / 'sdk'
JAR = ROOT / 'ffdec/ffdec.jar'
BUILD = ROOT / 'build'
CLIENT = BUILD / 'windows'


def step(name):
    print('STEP ' + name, flush=True)


def run(*args):
    subprocess.run(args, cwd=ROOT, check=True)


def script(name, *args):
    run(sys.executable, '-X', 'utf8', '-u', ROOT / 'tools' / name, *args)


def compile_air(*args):
    run('java', '-Xmx768m', '-Dsun.io.useCanonCaches=false',
        '-Djava.util.Arrays.useLegacyMergeSort=true', '-jar', SDK / 'lib/mxmlc.jar',
        '+flexlib=' + str(SDK / 'frameworks'), '+configname=air', *args)


def game_build(src, output):
    includes = (ROOT / 'tools/includes.txt').read_text().strip()
    compile_air('-source-path', src, '-locale=', '-includes=' + includes,
                '-frames.frame=Gazillionaire,Gazillionaire', '-default-size', '760', '570',
                '-default-background-color', '0xFFFFFF', '-target-player=32.0',
                '-swf-version=43', '-output', output,
                src / '_Gazillionaire_mx_managers_SystemManager.as')
    tmp = output.with_suffix('.tmp')
    run('java', '-cp', os.pathsep.join(map(str, [BUILD / 'tools', JAR])),
        'RestoreMxmlNamespaces', output, tmp)
    tmp.replace(output)


def main(game):
    if DATA != ROOT / '.local-data' or BUILD.exists() or DATA.exists():
        raise SystemExit('Setup requires a new private directory.')
    jdk = ROOT / 'jdk-17.0.18+8'
    os.environ.update(PATH=str(jdk / 'bin') + os.pathsep + os.environ['PATH'],
                      JAVA_HOME=str(jdk), FFDEC_JAR=str(JAR), AIR_HOME=str(SDK),
                      FLEX_HOME=str(SDK), JAVA_TOOL_OPTIONS='-Djava.awt.headless=true -Dfile.encoding=UTF-8 -Djansi.graceful=true -Dlibrary.jansi.name=disabled',
                      APPDATA=str(ROOT / 'preferences'))
    step('Checking the Steam installation')
    expected = json.loads((ROOT / 'docs/reference/code_match_report.json').read_text())
    original = DATA / 'original/Gazillionaire.swf'
    original.parent.mkdir(parents=True)
    shutil.copyfile(game / original.name, original)
    check(original, expected['original_sha256'])
    check(JAR, expected['jpexs_jar_sha256'])
    step('Extracting local source and artwork')
    script('export_source.py', original)
    run('java', '-Xmx4g', '-Duser.home=' + str(DATA), '-jar', JAR,
        '-format', 'sprite:gif,shape:svg,image:png_gif_jpeg,font:ttf,sound:mp3,movie:flv',
        '-export', 'image,shape,sprite,font,sound,movie,binaryData',
        DATA / 'assets/main_embedded', original)
    step('Building the independent offline baseline')
    script('prepare_build.py')
    (BUILD / 'tools').mkdir()
    run('javac', '-cp', JAR, '-d', BUILD / 'tools', ROOT / 'tools/code_match/RestoreMxmlNamespaces.java')
    game_build(ROOT / 'app/src', BUILD / 'Gazillionaire.swf')
    step('Verifying original bytecode')
    script('measure_code.py', '--ffdec-jar', JAR)
    actual = json.loads((BUILD / 'code_match/report.json').read_text())
    for key, value in expected.items():
        if key != 'rebuilt_sha256' and actual[key] != value:
            raise SystemExit('Strict baseline mismatch: ' + key)
    step('Building multiplayer')
    script('overlay.py')
    game_build(BUILD / 'online', BUILD / 'Online.swf')
    step('Preparing the Windows client')
    src = BUILD / 'ui'
    src.mkdir()
    CLIENT.mkdir()
    for name in ('GazOnline.mxml', 'Client.as', 'LobbySteam.as'):
        shutil.copyfile(ROOT / 'multiplayer/ui' / name, src / name)
    compile_air('-debug=true', '-theme=' + str(SDK / 'frameworks/themes/Halo/halo.swc'),
                '-target-player=32.0', '-swf-version=43',
                '-source-path+=' + str(ROOT / 'multiplayer'),
                '-source-path+=' + str(ROOT / 'multiplayer/match'),
                '-output', CLIENT / 'GazOnline.swf', src / 'GazOnline.mxml')
    shutil.copyfile(BUILD / 'Online.swf', CLIENT / 'Online.swf')
    xml = (ROOT / 'tools/app.xml').read_text().replace('Gazillionaire', 'GazOnline')
    xml = xml.replace('760', '900').replace('570', '680')
    (CLIENT / 'app.xml').write_text(xml)
    (CLIENT / 'second.xml').write_text(xml.replace('<id>GazOnline</id>', '<id>GazOnlineSecond</id>'))
    for name in ('SWF', 'MP3', 'PNG', 'resources'):
        folder = game / name
        if folder.is_symlink() or folder.is_junction():
            raise ValueError('Expected local asset directory')
        (CLIENT / name).mkdir()
        for file in folder.iterdir():
            if file.is_file() and not file.is_symlink() and (
                    name == 'resources' or file.suffix.upper() == '.' + name):
                shutil.copyfile(file, CLIENT / name / file.name)
        if not any((CLIENT / name).iterdir()):
            raise ValueError('Missing assets: ' + name)
    step('Build verified')


if __name__ == '__main__':
    main(Path(sys.argv[1]))
