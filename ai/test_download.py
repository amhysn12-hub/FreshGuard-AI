import hashlib
import tempfile
import unittest
import zipfile
from pathlib import Path
from download import install, select


class DownloadTests(unittest.TestCase):
    def test_manifest(self):
        items = list(select("runtime"))
        self.assertEqual(len(items), 9)
        self.assertEqual(len(list(select("simulation"))), 7)
        self.assertEqual(len(list(select("all"))), 40)
        self.assertEqual(len({name for name, *_ in select("all")}), 40)

    def test_video_and_checksum(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            source = root / "payload"
            source.write_bytes(b"abc")
            info = dict(size=3, sha256=hashlib.sha256(b"abc").hexdigest(), path="clips/a.mp4")
            install(source, info, root)
            install(source, info, root)
            out = root / info["path"]
            out.write_bytes(b"xyz")
            with self.assertRaises(ValueError):
                install(source, info, root)
            self.assertEqual(out.read_bytes(), b"xyz")
            with self.assertRaises(ValueError):
                install(source, dict(info, path="../escape"), root)
            with self.assertRaises(ValueError):
                install(source, dict(info, size=4), root)

    def test_archive(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            archive = root / "sample.zip"
            for key in ("models/classifier", "../escape"):
                with zipfile.ZipFile(archive, "w") as z:
                    z.writestr(key, b"test")
                info = dict(size=archive.stat().st_size, sha256=hashlib.sha256(archive.read_bytes()).hexdigest())
                if key.startswith(".."):
                    with self.assertRaises(ValueError):
                        install(archive, info, root)
                else:
                    install(archive, info, root)
                    install(archive, info, root)
                    (root / key).write_bytes(b"custom")
                    with self.assertRaises(FileExistsError):
                        install(archive, info, root)
