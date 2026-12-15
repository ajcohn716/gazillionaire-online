#!/usr/bin/env python3
"""Assemble a reproducible source-only development kit from reviewed paths."""
from gzip import GzipFile
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import tarfile
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
NAME = 'gazillionaire-online-0.1.0-alpha.1'
MANIFEST = ROOT/'tools/online-files.txt'


def inputs():
    paths = MANIFEST.read_text().splitlines()
    if not paths or paths != sorted(set(paths)):
        raise ValueError('Expected a sorted manifest without duplicates')
    for name in paths:
        path = ROOT/name
        if (path.resolve() != path or not path.is_relative_to(ROOT) or
                not path.is_file() or '..' in path.parts):
            raise ValueError(f'Invalid release path {name}')
        if name not in ('Play Online', 'Start Windows.cmd', 'LICENSE', 'README.md', 'ROADMAP.md', '.gitignore'):
            if name.split('/')[0] not in ('tools','tests','docs','deploy','multiplayer','probes'):
                raise ValueError(f'Unexpected source directory {name}')
            if path.suffix not in {'.as','.mxml','.py','.sh','.java','.cmd','.cs','.cpp','.h',
                                   '.md','.xml','.service','.json','.txt','.tsv'}:
                raise ValueError(f'Unexpected source type {name}')
        data = path.read_bytes()
        data.decode('utf-8')
        if b'\x00' in data:
            raise ValueError(f'Binary input {name}')
        yield name, data, 0o755 if path.stat().st_mode & 0o111 else 0o644


def main():
    output = ROOT/'build/releases'/(NAME+'.tar.gz')
    output.parent.mkdir(parents=True,exist_ok=True)
    with NamedTemporaryFile(dir=output.parent,delete=False) as tmp:
        stage = Path(tmp.name)
        try:
            with GzipFile(filename='',fileobj=tmp,mode='wb',mtime=0) as gzip:
                with tarfile.open(fileobj=gzip,mode='w') as archive:
                    for name,data,mode in inputs():
                        info = tarfile.TarInfo(f'{NAME}/{name}')
                        info.mode = mode
                        # Flex treats an epoch-zero source timestamp as a missing file.
                        info.mtime = 946684800
                        info.size = len(data)
                        archive.addfile(info,BytesIO(data))
            tmp.flush()
            stage.replace(output)
        finally:
            stage.unlink(missing_ok=True)
    digest = sha256(output.read_bytes()).hexdigest()
    output.with_suffix('.gz.sha256').write_text(f'{digest}  {output.name}\n')
    print(digest,output)


if __name__ == '__main__':
    main()
