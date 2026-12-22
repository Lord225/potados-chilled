"""Upload through Redstonefun's login and schematic forms."""

from __future__ import annotations

from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit

SITE_URL = "https://redstonefun.pl"
LOGIN_URL = f"{SITE_URL}/login"
PROFILE_URL = f"{SITE_URL}/profil"
UPLOAD_URL = f"{SITE_URL}/upload"


class _Page(HTMLParser):
    """Read form fields and schematic listing cells without extra dependencies."""

    def __init__(self, html: str):
        super().__init__(convert_charrefs=True)
        self.forms: list[dict] = []
        self.links: list[str] = []
        self.cells: list[str] = []
        self._form: dict | None = None
        self._cell: list[str] | None = None
        self.feed(html)

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag == "form":
            self._form = {
                "action": attributes.get("action", ""),
                "hidden": {},
                "files": [],
            }
            self.forms.append(self._form)
        elif tag == "input" and self._form is not None:
            name = attributes.get("name")
            if name and "disabled" not in attributes:
                kind = (attributes.get("type") or "text").lower()
                if kind == "hidden":
                    self._form["hidden"][name] = attributes.get("value") or ""
                elif kind == "file":
                    self._form["files"].append(name)
        elif tag == "a" and (href := attributes.get("href")):
            self.links.append(href)
        if tag == "td":
            self._cell = []

    def handle_data(self, data):
        if self._cell is not None:
            self._cell.append(data)

    def handle_endtag(self, tag):
        if tag == "form":
            self._form = None
        if tag == "td" and self._cell is not None:
            self.cells.append("".join(self._cell).strip())
            self._cell = None

    def form(self, endpoint: str, page_url: str) -> dict | None:
        return next(
            (
                form
                for form in self.forms
                if urljoin(page_url, form["action"]) == endpoint
            ),
            None,
        )

    def has_schematic(self, filename: str, nick: str) -> bool:
        path = Path(filename)
        names = {path.name, path.stem, f"{nick}@{path.name}", f"{nick}@{path.stem}"}
        return any(cell in names for cell in self.cells) or any(
            unquote(urlsplit(link).path).rsplit("/", 1)[-1] in names
            for link in self.links
        )


class UploadError(Exception):
    """A schematic upload failed."""


def upload_schematic(path: str | Path, nick: str, password: str) -> str:
    """Log in, submit the upload form, and verify the new profile listing.

    Cookies stay in a single in-memory session. Redirects alone do not prove
    success: rejected uploads also redirect back to the frontend.
    """
    try:
        import requests
    except ImportError as error:
        raise UploadError(
            "Upload support requires: pip install 'potados-asm[schematic]'"
        ) from error
    path = Path(path)
    # Redstonefun adds the account prefix to the submitted filename.
    filename = path.name.removeprefix(f"{nick}@")
    stage = "loading the login page"
    try:
        with requests.Session() as session:
            home = session.get(f"{SITE_URL}/", timeout=60, allow_redirects=False)
            home.raise_for_status()
            login_form = _Page(home.text).form(LOGIN_URL, f"{SITE_URL}/")
            if login_form is None:
                raise UploadError(
                    "Could not find Redstonefun's login form; the site may have changed"
                )
            stage = "logging in"
            login = session.post(
                LOGIN_URL,
                data={**login_form["hidden"], "nickname": nick, "password": password},
                headers={"Origin": SITE_URL, "Referer": f"{SITE_URL}/"},
                timeout=60,
                allow_redirects=False,
            )
            login.raise_for_status()
            if login.status_code not in (302, 303) or urljoin(
                LOGIN_URL, login.headers.get("Location", "")
            ) not in (f"{SITE_URL}/", PROFILE_URL):
                raise UploadError(
                    "Redstonefun login failed; check your nickname and password"
                )

            stage = "loading your profile"
            profile = session.get(PROFILE_URL, timeout=60, allow_redirects=False)
            profile.raise_for_status()
            before = _Page(profile.text)
            upload_form = before.form(UPLOAD_URL, PROFILE_URL)
            if profile.status_code != 200 or upload_form is None:
                raise UploadError(
                    "Redstonefun login failed or the profile upload form is unavailable"
                )
            if len(upload_form["files"]) != 1:
                raise UploadError(
                    "Could not identify the schematic file field in Redstonefun's upload form"
                )
            if before.has_schematic(filename, nick):
                raise UploadError(
                    "A schematic with this name already exists in your Redstonefun profile"
                )

            stage = "uploading the schematic"
            with path.open("rb") as schematic:
                response = session.post(
                    UPLOAD_URL,
                    data=upload_form["hidden"],
                    files={
                        upload_form["files"][0]: (
                            filename,
                            schematic,
                            "application/octet-stream",
                        )
                    },
                    headers={"Origin": SITE_URL, "Referer": PROFILE_URL},
                    timeout=60,
                    allow_redirects=False,
                )
            response.raise_for_status()
            if response.status_code not in (302, 303):
                raise UploadError(
                    "Redstonefun rejected the upload; check your profile for details"
                )
            destination = urljoin(UPLOAD_URL, response.headers.get("Location", ""))
            if destination not in (f"{SITE_URL}/", PROFILE_URL):
                raise UploadError("Redstonefun returned an unexpected upload redirect")
            # Consume the redirect (and any flash notification), then check the
            # authenticated listing rather than accepting a generic HTTP 302.
            stage = "confirming the uploaded schematic"
            landing = session.get(destination, timeout=60, allow_redirects=False)
            landing.raise_for_status()
            after = (
                landing
                if destination == PROFILE_URL
                else session.get(PROFILE_URL, timeout=60, allow_redirects=False)
            )
            after.raise_for_status()
            if after.status_code != 200 or not _Page(after.text).has_schematic(
                filename, nick
            ):
                raise UploadError(
                    "Could not confirm the schematic in your Redstonefun profile; check /profil before retrying"
                )
    except requests.RequestException as error:
        # Do not include the request body or credentials in error messages.
        detail = (
            f"HTTP {error.response.status_code}"
            if error.response is not None
            else type(error).__name__
        )
        raise UploadError(
            f"Could not upload schematic to Redstonefun (network or HTTP error while {stage}: {detail})"
        ) from error
    return f"//load rf/{nick}@{filename}\n//schem load {nick}@{filename}"


def copy_command(command: str) -> None:
    try:
        import pyperclip
    except ImportError as error:
        raise UploadError(
            "Clipboard support requires: pip install 'potados-asm[schematic]'"
        ) from error
    try:
        pyperclip.copy(command)
    except pyperclip.PyperclipException as error:
        raise UploadError(
            "Could not copy the command; no clipboard is available"
        ) from error
