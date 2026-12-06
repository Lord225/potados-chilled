from io import StringIO

import pytest
from potados_asm import UploadError, cli, upload_schematic
from potados_asm.cli import run
from potados_asm.upload import LOGIN_URL, PROFILE_URL, SITE_URL, UPLOAD_URL

requests = pytest.importorskip("requests")

HOME = '<form action="/login"><input type="hidden" name="csrf_token" value="login-token"></form>'
UPLOAD_FORM = '<form action="/upload" method="post" enctype="multipart/form-data"><input type="hidden" name="csrf_token" value="upload-token"><input type="file" name="schematic_file"></form>'
LISTED = UPLOAD_FORM + '<table><tr><td>test</td><td>Download</td></tr></table>'


def _response(status=200, html="", location=None):
    response = requests.Response()
    response.status_code = status
    response._content = html.encode()
    response.encoding = "utf-8"
    if location is not None:
        response.headers["Location"] = location
    return response


class _Session:
    """A strict ordered fake: unexpected requests fail rather than access the network."""

    def __init__(self, steps):
        self.steps = list(steps)
        self.calls = []
        self.closed = False

    def __enter__(self):
        return self

    def __exit__(self, *args):
        self.closed = True

    def _request(self, method, url, kwargs):
        self.calls.append((method, url, kwargs))
        expected_method, expected_url, response = self.steps.pop(0)
        assert (method, url) == (expected_method, expected_url)
        assert kwargs["timeout"] == 60
        assert kwargs["allow_redirects"] is False
        if isinstance(response, Exception):
            raise response
        if callable(response):
            return response(kwargs)
        return response

    def get(self, url, **kwargs):
        return self._request("GET", url, kwargs)

    def post(self, url, **kwargs):
        return self._request("POST", url, kwargs)


def _install(monkeypatch, steps):
    session = _Session(steps)
    monkeypatch.setattr(requests, "Session", lambda: session)
    return session


def _login_steps(profile=UPLOAD_FORM):
    return [
        ("GET", SITE_URL + "/", _response(html=HOME)),
        ("POST", LOGIN_URL, _response(302, location="/")),
        ("GET", PROFILE_URL, _response(html=profile)),
    ]


def test_frontend_session_login_upload_and_confirmation(tmp_path, monkeypatch):
    path = tmp_path / "TestNick@test.schem"
    path.write_bytes(b"schematic bytes")

    def upload(kwargs):
        assert kwargs["data"] == {"csrf_token": "upload-token"}
        assert kwargs["headers"] == {"Origin": SITE_URL, "Referer": PROFILE_URL}
        filename, stream, content_type = kwargs["files"]["schematic_file"]
        assert filename == "test.schem"
        assert stream.read() == b"schematic bytes"
        assert content_type == "application/octet-stream"
        return _response(302, location="/")

    session = _install(monkeypatch, _login_steps() + [
        ("POST", UPLOAD_URL, upload),
        ("GET", SITE_URL + "/", _response(html="Uploaded")),
        ("GET", PROFILE_URL, _response(html=LISTED)),
    ])
    assert upload_schematic(path, "TestNick", "test-password") == "//load rf/TestNick@test.schem"
    assert session.calls[1][2]["data"] == {
        "csrf_token": "login-token", "nickname": "TestNick", "password": "test-password",
    }
    assert session.calls[1][2]["headers"] == {"Origin": SITE_URL, "Referer": SITE_URL + "/"}
    assert not session.steps
    assert session.closed


@pytest.mark.parametrize("profile", [_response(302, location="/"), _response(html=HOME)])
def test_failed_login_never_uploads(tmp_path, monkeypatch, profile):
    steps = _login_steps()
    steps[-1] = ("GET", PROFILE_URL, profile)
    session = _install(monkeypatch, steps)
    with pytest.raises(UploadError, match="login failed"):
        upload_schematic(tmp_path / "test.schem", "nick", "secret")
    assert not session.steps
    assert len(session.calls) == 3


def test_duplicate_name_is_not_overwritten(tmp_path, monkeypatch):
    session = _install(monkeypatch, _login_steps(LISTED))
    with pytest.raises(UploadError, match="already exists"):
        upload_schematic(tmp_path / "test.schem", "nick", "secret")
    assert len(session.calls) == 3


@pytest.mark.parametrize("body", ["", UPLOAD_FORM, '<table><td>some_other_file</td></table>'])
def test_upload_redirect_does_not_prove_success(tmp_path, monkeypatch, body):
    path = tmp_path / "test.schem"
    path.write_bytes(b"schematic")
    _install(monkeypatch, _login_steps() + [
        ("POST", UPLOAD_URL, _response(302, location="/")),
        ("GET", SITE_URL + "/", _response(html="Upload rejected")),
        ("GET", PROFILE_URL, _response(html=body)),
    ])
    with pytest.raises(UploadError, match="Could not confirm"):
        upload_schematic(path, "nick", "secret")


@pytest.mark.parametrize("target", ["https://other.example/", "/login", ""])
def test_unexpected_login_redirect_is_rejected(tmp_path, monkeypatch, target):
    session = _install(monkeypatch, [
        ("GET", SITE_URL + "/", _response(html=HOME)),
        ("POST", LOGIN_URL, _response(302, location=target)),
    ])
    with pytest.raises(UploadError, match="login failed"):
        upload_schematic(tmp_path / "test.schem", "nick", "secret")
    assert len(session.calls) == 2


@pytest.mark.parametrize("response", [
    _response(200, html="Invalid file"), _response(302, location="https://other.example/"),
])
def test_rejected_or_external_upload_redirect(tmp_path, monkeypatch, response):
    path = tmp_path / "test.schem"
    path.write_bytes(b"schematic")
    session = _install(monkeypatch, _login_steps() + [("POST", UPLOAD_URL, response)])
    with pytest.raises(UploadError):
        upload_schematic(path, "nick", "secret")
    assert len(session.calls) == 4


def test_profile_redirect_can_confirm_upload(tmp_path, monkeypatch):
    path = tmp_path / "test.schem"
    path.write_bytes(b"schematic")
    _install(monkeypatch, _login_steps() + [
        ("POST", UPLOAD_URL, _response(303, location="/profil")),
        ("GET", PROFILE_URL, _response(html=LISTED)),
    ])
    assert upload_schematic(path, "nick", "secret") == "//load rf/nick@test.schem"


@pytest.mark.parametrize("profile", [
    '<form action="/upload"></form>',
    '<form action="/upload"><input type="file" name="one"><input type="file" name="two"></form>',
])
def test_missing_or_ambiguous_file_input(tmp_path, monkeypatch, profile):
    _install(monkeypatch, _login_steps(profile))
    with pytest.raises(UploadError, match="file field"):
        upload_schematic(tmp_path / "test.schem", "nick", "secret")


@pytest.mark.parametrize("failure", [requests.Timeout("private diagnostics"), _response(403), _response(500)])
def test_network_and_http_errors_are_sanitized(tmp_path, monkeypatch, failure):
    _install(monkeypatch, [("GET", SITE_URL + "/", failure)])
    with pytest.raises(UploadError, match="network or HTTP") as error:
        upload_schematic(tmp_path / "test.schem", "nick", "secret")
    assert "secret" not in str(error.value)
    assert "private diagnostics" not in str(error.value)


def test_cli_assembles_uploads_and_copies(tmp_path, monkeypatch, capsys):
    pytest.importorskip("nbt")
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr("sys.stdin", StringIO("HALT"))
    monkeypatch.setenv("REDSTONEFUN_NICK", "TestNick")
    monkeypatch.setenv("REDSTONEFUN_PASSWORD", "secret")
    monkeypatch.setattr(cli.secrets, "token_hex", lambda _: "0123456789")
    commands = []

    def upload(path, nick, password):
        assert path.as_posix() == "cache/potados/TestNick@0123456789.schem"
        assert path.read_bytes().startswith(b"\x1f\x8b")
        assert (nick, password) == ("TestNick", "secret")
        return f"//load rf/{path.name}"

    monkeypatch.setattr(cli, "upload_schematic", upload)
    monkeypatch.setattr(cli, "copy_command", commands.append)
    assert run(["-", "--upload", "--copy"]) == 0
    assert commands == ["//load rf/TestNick@0123456789.schem"]
    assert commands[0] in capsys.readouterr().out


def test_cli_retains_schematic_after_failed_upload(tmp_path, monkeypatch, capsys):
    pytest.importorskip("nbt")
    monkeypatch.setattr("sys.stdin", StringIO("HALT"))

    def upload(*args):
        raise UploadError("Invalid username or password")

    monkeypatch.setattr(cli, "upload_schematic", upload)
    output = tmp_path / "program.schem"
    assert run(["-", "--upload", "--nick", "nick", "--pass", "secret", "-o", str(output)]) == 1
    assert output.read_bytes().startswith(b"\x1f\x8b")
    assert "Invalid username or password" in capsys.readouterr().err
