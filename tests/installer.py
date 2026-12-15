"""Use a disposable source kit, real purchased inputs and an existing local SDK."""
from pathlib import Path
import os
import subprocess
import tarfile
import tempfile
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import package_online

if __name__ == '__main__':
    package_online.main()
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as temp:
        with tarfile.open(ROOT/'build/releases'/(package_online.NAME+'.tar.gz')) as archive:
            archive.extractall(temp,filter='data')
        kit = Path(temp)/package_online.NAME
        (kit/'sdk').symlink_to(ROOT/'sdk',target_is_directory=True)
        (kit/'build').mkdir()
        subprocess.run([sys.executable,'-u','-c','''
import launcher as app
from pathlib import Path
import os
assert app.invitation('1234 '+'a'*48+' '+'b'*48)[0] == '1234'
code = '1234 '+'a'*48+' '+'b'*48
args = app.tunnel_args('player@host.example',code)
assert args[-2:] == ['127.0.0.1:1234:127.0.0.1:1234','player@host.example']
assert 'a'*48 not in ' '.join(args)
for invalid in ('-p22','-oProxyCommand=x@host','player@host -R','a@b;c'):
    try:
        app.tunnel_args(invalid,code)
    except ValueError:
        continue
    raise AssertionError('unexpected SSH destination')
app.install(app.DEFAULT, app.find_ffdec(), print)
assert app.CLIENT.exists()
import stage_windows
stage_windows.stage()
staged = app.BUILD/'windows'
assert app.digest(staged/'GazOnline.swf') == app.digest(app.CLIENT)
assert (staged/'PNG/TITLE.PNG').is_file()
assert not any(f.is_symlink() for f in staged.rglob('*'))
if 'GAZ_TEST_SDK' in os.environ:
    app.build_probe(Path(os.environ['GAZ_TEST_SDK']), print)
    assert app.PROBE.exists() and app.CONTEXT.read_text().strip()=='1169100'
print('PASS local development installer')
'''],cwd=kit,env=dict(os.environ,PYTHONPATH=str(kit/'tools')),check=True)
