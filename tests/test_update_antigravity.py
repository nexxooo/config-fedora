from __future__ import annotations

import io
import json
import os
import stat
import struct
import subprocess
import tarfile
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parent.parent
UPDATER_SCRIPT = REPO_ROOT / "antigravity" / "update-antigravity"
DEPLOY_SCRIPT = REPO_ROOT / "antigravity.sh"

PNG_1X1 = (
    b"\x89PNG\r\n\x1a\n"
    b"\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89"
    b"\x00\x00\x00\rIDATx\x9cc`\x00\x00\x00\x02\x00\x01\xe2!\xbc3"
    b"\x00\x00\x00\x00IEND\xaeB`\x82"
)


def build_minimal_asar(version: str) -> bytes:
    pkg_bytes = json.dumps({"name": "antigravity", "version": version}).encode("utf-8")
    header = {"files": {"package.json": {"size": len(pkg_bytes), "offset": "0"}}}
    header_json = json.dumps(header).encode("utf-8")
    padding = (4 - (len(header_json) % 4)) % 4
    header_padded = header_json + b"\x00" * padding
    header_size = 8 + len(header_padded)
    prefix = struct.pack("<IIII", 4, header_size, header_size - 4, len(header_json))
    return prefix + header_padded + pkg_bytes


def make_tar_gz(files: dict[str, tuple[bytes, int]]) -> bytes:
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tf:
        for relpath, (data, mode) in files.items():
            info = tarfile.TarInfo(name=relpath)
            info.size = len(data)
            info.mode = mode
            tf.addfile(info, io.BytesIO(data))
    return buf.getvalue()


def make_app_archive(version: str, *, include_binary: bool = True, extra_file: str | None = None) -> bytes:
    files: dict[str, tuple[bytes, int]] = {
        "Antigravity/resources/app.asar": (build_minimal_asar(version), 0o644),
        "Antigravity/resources/antigravity.png": (PNG_1X1, 0o644),
    }
    if include_binary:
        files["Antigravity/antigravity-app"] = (
            f"#!/bin/sh\necho app-{version}\n".encode("utf-8"),
            0o755,
        )
    if extra_file is not None:
        files[f"Antigravity/{extra_file}"] = (b"marker\n", 0o644)
    return make_tar_gz(files)


def make_ide_archive(version: str, *, include_binary: bool = True, extra_file: str | None = None) -> bytes:
    product = json.dumps({"ideVersion": version}).encode("utf-8")
    files: dict[str, tuple[bytes, int]] = {
        "Antigravity IDE/resources/app/product.json": (product, 0o644),
        "Antigravity IDE/resources/icon.png": (PNG_1X1, 0o644),
    }
    if include_binary:
        files["Antigravity IDE/bin/antigravity-ide"] = (
            f"#!/bin/sh\necho ide-{version}\n".encode("utf-8"),
            0o755,
        )
    if extra_file is not None:
        files[f"Antigravity IDE/{extra_file}"] = (b"marker\n", 0o644)
    return make_tar_gz(files)


CLI_INSTALL_SCRIPT = """#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$HOME/.local/bin"
cat <<'EOF' > "$HOME/.local/bin/agy"
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  --version)
    echo "agy 1.0.0"
    ;;
  update)
    mkdir -p "$HOME/.cache"
    echo "update-called" >> "$HOME/.cache/agy-update.log"
    echo "agy updated"
    ;;
  *)
    echo "unknown command: ${1:-}" >&2
    exit 2
    ;;
esac
EOF
chmod +x "$HOME/.local/bin/agy"
"""


class ReleaseServerState:
    def __init__(self) -> None:
        self.app_releases: list[dict[str, str]] = []
        self.ide_releases: list[dict[str, str]] = []
        self.archives: dict[str, bytes] = {}
        self.cli_install_script: bytes = CLI_INSTALL_SCRIPT.encode("utf-8")
        self.requests: list[str] = []


def start_mock_server(state: ReleaseServerState) -> tuple[ThreadingHTTPServer, threading.Thread, str]:
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: object) -> None:
            return

        def do_GET(self) -> None:
            state.requests.append(self.path)
            if self.path == "/app/releases":
                body = json.dumps(state.app_releases).encode("utf-8")
                self._send(200, "application/json", body)
            elif self.path == "/ide/releases":
                body = json.dumps(state.ide_releases).encode("utf-8")
                self._send(200, "application/json", body)
            elif self.path == "/cli/install.sh":
                self._send(200, "text/x-shellscript", state.cli_install_script)
            elif self.path in state.archives:
                self._send(200, "application/gzip", state.archives[self.path])
            else:
                self._send(404, "text/plain", b"not found")

        def _send(self, status: int, content_type: str, body: bytes) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    host, port = server.server_address
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, thread, f"http://{host}:{port}"


class TestUpdateAntigravity(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory(prefix="ag-test-")
        self.home = Path(self.tmp_dir.name)
        self.state = ReleaseServerState()
        self.server, self.thread, self.base_url = start_mock_server(self.state)
        self._publish_releases("1.0.0", "exec1")

    def tearDown(self) -> None:
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=5)
        self.tmp_dir.cleanup()

    def _publish_releases(
        self,
        version: str,
        exec_id: str,
        *,
        app_archive: bytes | None = None,
        ide_archive: bytes | None = None,
    ) -> None:
        self.state.app_releases = [{"version": version, "execution_id": exec_id}]
        self.state.ide_releases = [{"version": version, "execution_id": exec_id}]
        for arch in ("linux-x64", "linux-arm"):
            self.state.archives[f"/downloads/app/{version}-{exec_id}/{arch}/Antigravity.tar.gz"] = (
                app_archive if app_archive is not None else make_app_archive(version, extra_file=f"v{version}.txt")
            )
            self.state.archives[f"/downloads/ide/{version}-{exec_id}/{arch}/AntigravityIDE.tar.gz"] = (
                ide_archive if ide_archive is not None else make_ide_archive(version, extra_file=f"v{version}.txt")
            )

    def _env(self) -> dict[str, str]:
        return {
            "HOME": str(self.home),
            "PATH": f"{self.home}/.local/bin:/usr/local/bin:/usr/bin:/bin",
            "ANTIGRAVITY_APP_RELEASES_URL": f"{self.base_url}/app/releases",
            "ANTIGRAVITY_APP_DOWNLOAD_TEMPLATE": (
                f"{self.base_url}/downloads/app/{{version}}-{{execution_id}}/{{arch}}/Antigravity.tar.gz"
            ),
            "ANTIGRAVITY_IDE_RELEASES_URL": f"{self.base_url}/ide/releases",
            "ANTIGRAVITY_IDE_DOWNLOAD_TEMPLATE": (
                f"{self.base_url}/downloads/ide/{{version}}-{{execution_id}}/{{arch}}/AntigravityIDE.tar.gz"
            ),
            "ANTIGRAVITY_CLI_INSTALL_URL": f"{self.base_url}/cli/install.sh",
        }

    def _run_updater(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [str(UPDATER_SCRIPT), *args],
            env=self._env(),
            capture_output=True,
            text=True,
            check=False,
        )

    def test_missing_targets_skipped_without_install_flag(self) -> None:
        res = self._run_updater()
        self.assertEqual(res.returncode, 0, msg=res.stderr)
        self.assertFalse((self.home / ".local" / "share" / "antigravity").exists())
        self.assertFalse((self.home / ".local" / "share" / "antigravity-ide").exists())
        self.assertFalse((self.home / ".local" / "bin" / "agy").exists())
        self.assertEqual(self.state.requests, [])

    def test_install_creates_apps_cli_symlinks_icons_and_desktop_entries(self) -> None:
        res = self._run_updater("--install")
        self.assertEqual(res.returncode, 0, msg=res.stdout + res.stderr)

        app_bin = self.home / ".local" / "bin" / "antigravity"
        ide_bin = self.home / ".local" / "bin" / "antigravity-ide"
        cli_bin = self.home / ".local" / "bin" / "agy"

        self.assertTrue(app_bin.is_symlink())
        self.assertEqual(
            Path(os.readlink(app_bin)),
            self.home / ".local" / "share" / "antigravity" / "antigravity-app",
        )
        self.assertTrue(ide_bin.is_symlink())
        self.assertEqual(
            Path(os.readlink(ide_bin)),
            self.home / ".local" / "share" / "antigravity-ide" / "bin" / "antigravity-ide",
        )
        self.assertTrue(cli_bin.is_file() and os.access(cli_bin, os.X_OK))

        app_icon = self.home / ".local" / "share" / "icons" / "antigravity.png"
        ide_icon = self.home / ".local" / "share" / "icons" / "antigravity-ide.png"
        self.assertTrue(app_icon.is_file())
        self.assertTrue(ide_icon.is_file())

        for desktop_name, expected_exec, expected_icon in (
            (
                "antigravity.desktop",
                f"Exec={self.home}/.local/share/antigravity/antigravity-app %U",
                f"Icon={app_icon}",
            ),
            (
                "antigravity-ide.desktop",
                f"Exec={self.home}/.local/share/antigravity-ide/bin/antigravity-ide %F",
                f"Icon={ide_icon}",
            ),
        ):
            desktop_path = self.home / ".local" / "share" / "applications" / desktop_name
            self.assertTrue(desktop_path.is_file(), msg=f"Missing {desktop_path}")
            content = desktop_path.read_text(encoding="utf-8")
            self.assertIn(expected_exec, content)
            self.assertIn(expected_icon, content)
            self.assertIn(f"Path={self.home}/", content)
            self.assertNotIn("/home/nexxo", content)

    def test_second_run_same_version_is_idempotent(self) -> None:
        first = self._run_updater("--install")
        self.assertEqual(first.returncode, 0, msg=first.stderr)

        self.state.requests.clear()
        second = self._run_updater("--install")
        self.assertEqual(second.returncode, 0, msg=second.stderr)

        downloaded_tarballs = [p for p in self.state.requests if p.endswith(".tar.gz")]
        cli_installs = [p for p in self.state.requests if p == "/cli/install.sh"]
        self.assertEqual(downloaded_tarballs, [])
        self.assertEqual(cli_installs, [])
        self.assertEqual(
            (self.home / ".local" / "share" / "antigravity" / ".installed-version").read_text().strip(),
            "1.0.0",
        )
        self.assertEqual(
            (self.home / ".local" / "share" / "antigravity-ide" / ".installed-version").read_text().strip(),
            "1.0.0",
        )

    def test_check_reports_upgrade_without_mutating_installs(self) -> None:
        self.assertEqual(self._run_updater("--install").returncode, 0)
        (self.home / ".local" / "share" / "antigravity" / ".installed-version").unlink()
        (self.home / ".local" / "share" / "antigravity-ide" / ".installed-version").unlink()
        self._publish_releases("2.0.0", "exec2")
        self.state.requests.clear()

        res = self._run_updater("--check")
        self.assertEqual(res.returncode, 0, msg=res.stderr)
        self.assertEqual(res.stdout.count("1.0.0 -> 2.0.0"), 2, msg=res.stdout)
        self.assertIn("agy 1.0.0", res.stdout)

        downloaded_tarballs = [p for p in self.state.requests if p.endswith(".tar.gz")]
        self.assertEqual(downloaded_tarballs, [])
        self.assertTrue((self.home / ".local" / "share" / "antigravity" / "v1.0.0.txt").is_file())
        self.assertTrue((self.home / ".local" / "share" / "antigravity-ide" / "v1.0.0.txt").is_file())
        self.assertFalse((self.home / ".cache" / "agy-update.log").exists())

    def test_upgrade_swaps_atomically_preserves_gemini_config_and_updates_cli(self) -> None:
        config_path = self.home / ".gemini" / "config" / "config.json"
        config_path.parent.mkdir(parents=True, exist_ok=True)
        original_config = '{"token":"secret","plugins":["pstack"]}\n'
        config_path.write_text(original_config, encoding="utf-8")

        self.assertEqual(self._run_updater("--install").returncode, 0)
        self._publish_releases("2.1.0", "exec2")

        res = self._run_updater()
        self.assertEqual(res.returncode, 0, msg=res.stdout + res.stderr)

        app_dir = self.home / ".local" / "share" / "antigravity"
        ide_dir = self.home / ".local" / "share" / "antigravity-ide"
        self.assertEqual((app_dir / ".installed-version").read_text().strip(), "2.1.0")
        self.assertEqual((ide_dir / ".installed-version").read_text().strip(), "2.1.0")
        self.assertTrue((app_dir / "v2.1.0.txt").is_file())
        self.assertFalse((app_dir / "v1.0.0.txt").exists())
        self.assertTrue((ide_dir / "v2.1.0.txt").is_file())
        self.assertFalse((ide_dir / "v1.0.0.txt").exists())
        self.assertFalse(app_dir.with_name("antigravity.bak").exists())
        self.assertFalse(ide_dir.with_name("antigravity-ide.bak").exists())

        self.assertEqual(config_path.read_text(encoding="utf-8"), original_config)
        agy_log = self.home / ".cache" / "agy-update.log"
        self.assertTrue(agy_log.is_file())
        self.assertIn("update-called", agy_log.read_text(encoding="utf-8"))

    def test_invalid_archive_preserves_previous_installation(self) -> None:
        self.assertEqual(self._run_updater("--install", "--only", "app").returncode, 0)
        app_dir = self.home / ".local" / "share" / "antigravity"
        self.assertTrue((app_dir / "v1.0.0.txt").is_file())

        bad_archive = make_app_archive("2.0.0", include_binary=False)
        self._publish_releases("2.0.0", "exec-bad", app_archive=bad_archive)

        res = self._run_updater("--only", "app")
        self.assertNotEqual(res.returncode, 0)
        self.assertEqual((app_dir / ".installed-version").read_text().strip(), "1.0.0")
        self.assertTrue((app_dir / "v1.0.0.txt").is_file())
        self.assertTrue((app_dir / "antigravity-app").is_file())
        self.assertFalse(app_dir.with_name("antigravity.bak").exists())

        self._publish_releases("2.0.1", "exec-corrupt", app_archive=b"not-a-valid-tarball")
        res_corrupt = self._run_updater("--only", "app")
        self.assertNotEqual(res_corrupt.returncode, 0)
        self.assertEqual((app_dir / ".installed-version").read_text().strip(), "1.0.0")
        self.assertTrue((app_dir / "v1.0.0.txt").is_file())

    def test_deploy_script_preserves_config_and_existing_skills_and_plugins(self) -> None:
        gemini_cfg = self.home / ".gemini" / "config"
        (gemini_cfg / "skills" / "custom-user-skill").mkdir(parents=True, exist_ok=True)
        (gemini_cfg / "skills" / "custom-user-skill" / "SKILL.md").write_text("mine\n", encoding="utf-8")
        (gemini_cfg / "plugins" / "custom-user-plugin").mkdir(parents=True, exist_ok=True)
        (gemini_cfg / "plugins" / "custom-user-plugin" / "plugin.json").write_text("{}\n", encoding="utf-8")
        config_json = gemini_cfg / "config.json"
        original_config = '{"auth":"do-not-touch"}\n'
        config_json.write_text(original_config, encoding="utf-8")

        res = subprocess.run(
            [str(DEPLOY_SCRIPT), "--skip-apps", "--no-timer"],
            env=self._env(),
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(res.returncode, 0, msg=res.stdout + res.stderr)

        installed_updater = self.home / ".local" / "bin" / "update-antigravity"
        self.assertTrue(installed_updater.is_file())
        self.assertTrue(bool(installed_updater.stat().st_mode & stat.S_IXUSR))
        self.assertTrue((self.home / ".config" / "systemd" / "user" / "antigravity-updater.service").is_file())
        self.assertTrue((self.home / ".config" / "systemd" / "user" / "antigravity-updater.timer").is_file())
        self.assertTrue((gemini_cfg / "plugins" / "pstack" / "skills" / "poteto-mode" / "SKILL.md").is_file())
        self.assertTrue((gemini_cfg / "skills" / "frontend-design" / "SKILL.md").is_file())
        self.assertTrue((gemini_cfg / "skills" / "custom-user-skill" / "SKILL.md").is_file())
        self.assertTrue((gemini_cfg / "plugins" / "custom-user-plugin" / "plugin.json").is_file())
        self.assertEqual(config_json.read_text(encoding="utf-8"), original_config)


if __name__ == "__main__":
    unittest.main()
