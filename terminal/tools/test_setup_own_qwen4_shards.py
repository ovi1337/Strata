"""#7881: the person's own Unsloth UD-IQ4_XS folder keeps shard 2 as ...-UD-IQ4_XS-00002-of-00002.gguf; setup asked for the Q4_K_XL name and stopped ("... is missing").

    python -m pytest terminal/tools/test_setup_own_qwen4_shards.py
"""
from __future__ import annotations

import argparse
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(1, str(HERE))
import setup  # noqa: E402
from strata_control import qwen4_family  # noqa: E402

BLOB = b"STRATA\x00\x01" + b"q4" * 40


def ns(**kw) -> argparse.Namespace:
    base = dict(thinking=None, effort=None, ple=None, loop=None, mtp=None, vision=None, gguf_dir=None, models_dir=None, model=None, context=None, yes=True)
    base.update(kw)
    return argparse.Namespace(**base)


QUIET = dict(say=lambda *x, **y: None, ok=lambda *x, **y: None, warn=lambda *x, **y: None, verify_sha256=lambda *x, **y: None)


class OwnFolderShardNames(unittest.TestCase):

    def test_an_own_iq4_xs_folder_is_taken_with_its_own_shard_2(self):
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)
            s1 = folder / "Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
            s2 = folder / "Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf"
            for f in (s1, s2):
                f.write_bytes(BLOB)
            a = ns(gguf_dir=str(folder))
            with mock.patch.multiple(setup, **QUIET):
                self.assertEqual(setup.qwen4_gguf_fetch(a, "shard1", folder, True, "UD-IQ4_XS"), s1)
                self.assertEqual(setup.qwen4_gguf_fetch(a, "shard2", folder, True, "UD-IQ4_XS"), s2)
            self.assertIsNone(setup.qwen4_gguf_own_file("mmproj", folder, "UD-IQ4_XS"))
            (folder / "mmproj-F16.gguf").write_bytes(BLOB)
            self.assertEqual(setup.qwen4_gguf_own_file("mmproj", folder, "UD-IQ4_XS"), folder / "mmproj-F16.gguf")

    def test_the_download_name_still_wins_and_a_folder_with_no_shard_2_still_stops(self):
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)
            default = folder / qwen4_family.GGUF_FILES["shard2"][0]
            other = folder / "Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf"
            for f in (default, other):
                f.write_bytes(BLOB)
            a = ns(gguf_dir=str(folder))
            with mock.patch.multiple(setup, **QUIET):
                self.assertEqual(setup.qwen4_gguf_fetch(a, "shard2", folder, True, "UD-IQ4_XS"), default)
                default.unlink()
                other.unlink()
                with self.assertRaises(SystemExit):
                    setup.qwen4_gguf_fetch(a, "shard2", folder, True, "UD-IQ4_XS")


class OneFileAsBothShards(unittest.TestCase):
    """dealignai's Qwen4-35B-A3B-UNCENSORED is ONE GGUF (trunk + PLE table): `--gguf-file shard1=F --gguf-file shard2=F`.  The install's disk check counted both shards
    as a download (it looked only at the download names), so a full disk stopped an install that downloads nothing."""

    def test_the_named_file_is_the_local_path_of_both_shards(self):
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)
            one = folder / "Qwen4-35B-A3B-Q4_K_M.gguf"
            one.write_bytes(BLOB)
            a = ns(gguf_dir=str(folder), gguf_file=[f"shard1={one}", f"shard2={one}"])
            with mock.patch.object(setup, "own_files_in", lambda *x, **y: None):
                for role in ("shard1", "shard2"):
                    p = setup.qwen4_gguf_local_path(a, role, folder, True, "UD-Q4_K_XL")
                    self.assertEqual(p, one)
                    self.assertTrue(setup.qwen4_gguf_have(a, p, qwen4_family.gguf_files("UD-Q4_K_XL")[role][1]))
                with mock.patch.multiple(setup, **QUIET):
                    self.assertEqual(setup.qwen4_gguf_fetch(a, "shard1", folder, True, "UD-Q4_K_XL"), one)
                    self.assertEqual(setup.qwen4_gguf_fetch(a, "shard2", folder, True, "UD-Q4_K_XL"), one)

    def test_without_own_files_the_download_name_is_the_path(self):
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)
            a = ns()
            p = setup.qwen4_gguf_local_path(a, "shard1", folder, False, "UD-Q4_K_XL")
            self.assertEqual(p, folder / qwen4_family.gguf_files("UD-Q4_K_XL")["shard1"][0].rsplit("/", 1)[-1])


if __name__ == "__main__":
    unittest.main()
