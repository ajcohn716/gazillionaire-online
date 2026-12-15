"""Stage the owner's local client without Linux symlinks for Windows testing."""
from pathlib import Path
from shutil import copyfile, copytree
from tempfile import TemporaryDirectory
import os

ROOT = Path(__file__).resolve().parents[1]


def stage():
    os.umask(0o077)
    out = ROOT/'build/windows'
    if out.exists() or out.is_symlink():
        raise SystemExit('Choose a fresh build directory. Existing Windows stage left unchanged.')
    client = ROOT/'build/client'
    with TemporaryDirectory(dir=out.parent) as temp:
        folder = Path(temp)/'windows'
        folder.mkdir()
        for name in ('app.xml','second.xml','GazOnline.swf','Online.swf'):
            src = client/name
            if src.is_symlink() or not src.is_file() or not src.stat().st_size:
                raise ValueError('Run the verified online build before staging.')
            copyfile(src,folder/name)
        for name in ('SWF','MP3','PNG','resources'):
            source = (client/name).resolve(strict=True)
            if any(f.is_symlink() for f in source.rglob('*')):
                raise ValueError('Unexpected links inside '+name)
            copytree(source,folder/name)
        folder.rename(out)
    print('Private local runtime staged. Never distribute this folder.')


if __name__ == '__main__':
    stage()
