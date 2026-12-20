#!/usr/bin/env python3
"""Build a portable script bundle; system binaries are not included."""
import io
import hashlib
import os
import subprocess
import sys
import tarfile
from pathlib import Path


def main():
    root = Path(__file__).resolve().parent
    print('[INFO] Starting package build: ' + str(root), flush=True)
    files = sorted(root.glob('*.sh')) + [
        root / 'fg2folded.py',
        root / 'commands.conf',
        root / 'README.md',
        root / 'DEPENDENCIES.md',
    ]
    entries = [(path, '100755' if path.suffix in ('.sh', '.py') else '100644')
               for path in files]
    for name in ('FlameGraph', 'perf-tools'):
        print('[INFO] Reading submodule: ' + name, flush=True)
        module = root / name
        if not (module / '.git').exists():
            raise RuntimeError('Initialize submodules: git submodule update --init --recursive')
        # Git modes also identify symlinks checked out as plain files on Windows.
        index = subprocess.check_output(
            ['git', '-C', str(module), 'ls-files', '--stage', '-z'], timeout=30)
        for record in index.split(b'\0'):
            if not record:
                continue
            metadata, filename = record.split(b'\t', 1)
            mode, _, stage = metadata.decode('ascii').split()
            if stage != '0' or mode not in ('100644', '100755', '120000'):
                raise RuntimeError('Unsupported submodule entry: ' + os.fsdecode(filename))
            entries.append((module / os.fsdecode(filename), mode))
    for path, mode in entries:
        if not path.is_file() and not (mode == '120000' and path.is_symlink()):
            raise RuntimeError('Missing package input: ' + str(path))

    output = root / 'dist' / 'perf-kit.tar.gz'
    output.parent.mkdir(exist_ok=True)
    print('[INFO] Packing {} files: {}'.format(len(entries), output), flush=True)
    with tarfile.open(str(output), 'w:gz') as archive:
        for path, mode in entries:
            info = tarfile.TarInfo('perf-kit/' + path.relative_to(root).as_posix())
            if mode == '120000':
                info.type = tarfile.SYMTYPE
                info.linkname = os.readlink(path) if path.is_symlink() else path.read_text(encoding='utf-8')
                info.mode = 0o777
                archive.addfile(info)
                continue
            data = path.read_bytes()
            # Normalize text only; preserve images and compressed samples byte-for-byte.
            try:
                data.decode('utf-8')
            except UnicodeDecodeError:
                pass
            else:
                if b'\0' not in data:
                    data = data.replace(b'\r\n', b'\n')
            info.size = len(data)
            info.mode = 0o755 if mode == '100755' else 0o644
            archive.addfile(info, io.BytesIO(data))
    checksum = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_name(output.name + '.sha256').write_text(
        checksum + '  ' + output.name + '\n', encoding='ascii')
    print('[OK] Package built successfully: ' + str(output), flush=True)


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        print('[ERROR] Package build failed: ' + str(error), file=sys.stderr, flush=True)
        sys.exit(1)
