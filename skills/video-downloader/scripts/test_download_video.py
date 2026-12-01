#!/usr/bin/env python3
"""Tests for download_video.py. Stdlib only; never touches the network.

Run directly: python3 test_download_video.py
"""

import inspect
import os
import sys
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import download_video  # noqa: E402

EXPECTED_DEFAULT_DIR = os.path.expanduser("~/Downloads")
SAMPLE_URL = "https://www.youtube.com/watch?v=VIDEO_ID"
SAMPLE_INFO = {"title": "t", "duration": 61, "uploader": "u"}


class DefaultOutputDirTest(unittest.TestCase):
    def test_cli_default_is_downloads(self) -> None:
        args = download_video._build_arg_parser().parse_args([SAMPLE_URL])
        self.assertEqual(args.output, EXPECTED_DEFAULT_DIR)

    def test_function_default_is_downloads(self) -> None:
        param = inspect.signature(download_video.download_video).parameters
        self.assertEqual(param["output_path"].default, EXPECTED_DEFAULT_DIR)

    def test_default_dir_reaches_downloader_command(self) -> None:
        with mock.patch.object(download_video, "check_yt_dlp"), \
                mock.patch.object(
                    download_video, "get_video_info", return_value=SAMPLE_INFO
                ), \
                mock.patch.object(download_video.subprocess, "run") as run:
            ok = download_video.download_video(SAMPLE_URL)
        self.assertTrue(ok)
        cmd = run.call_args.args[0]
        template = cmd[cmd.index("-o") + 1]
        self.assertEqual(template, f"{EXPECTED_DEFAULT_DIR}/%(title)s.%(ext)s")


if __name__ == "__main__":
    unittest.main()
