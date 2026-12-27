#!/usr/bin/env python3
# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
"""Package existence and age check for PyPI and npm.

Catches hallucinated package names (slopsquatting) before they reach a lockfile:
  - the package must exist in the public registry
  - its FIRST release must be at least --min-age-days old (default 30)
  - when a version is pinned exactly, that VERSION must be at least --min-version-age-days old (default 3,
    the same wait as Dependabot's default cooldown); use 0 to skip the version check

Exit codes: 0 = all packages pass, 1 = at least one package is missing or too young,
            2 = a registry lookup failed (network error, rate limit), so the result is unknown.

Standard library only. Queries the public PyPI JSON API (https://pypi.org/pypi/<name>/json) and
the npm registry (https://registry.npmjs.org/<name>). No credentials are used or needed.

Examples:
  python3 check_packages.py --ecosystem pypi requests flask
  python3 check_packages.py --ecosystem npm left-pad @types/node
  python3 check_packages.py --requirements requirements.txt
  python3 check_packages.py --package-json package.json --min-age-days 60
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

USER_AGENT = "package-existence-check/1.0 (python-urllib)"
TIMEOUT_SECONDS = 15

EXIT_OK = 0
EXIT_POLICY_FAIL = 1
EXIT_LOOKUP_ERROR = 2


class LookupError_(Exception):
    """A registry could not be reached or returned an unexpected answer."""


def fetch_json(url: str, accept: str = "application/json") -> dict | None:
    """Return parsed JSON, or None when the registry answers 404 (package does not exist)."""
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": accept})
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as response:
            return json.load(response)
    except urllib.error.HTTPError as err:
        if err.code == 404:
            return None
        raise LookupError_(f"HTTP {err.code} from {url}") from err
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as err:
        raise LookupError_(f"{type(err).__name__} for {url}: {err}") from err


def parse_time(value: str) -> datetime:
    """Parse registry timestamps such as 2014-03-14T09:09:20.762Z."""
    return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)


# ---------------------------------------------------------------------------
# PyPI
# ---------------------------------------------------------------------------
def normalize_pypi(name: str) -> str:
    """PEP 503 name normalization."""
    return re.sub(r"[-_.]+", "-", name).lower()


def pypi_upload_times(name: str) -> tuple[bool, dict[str, datetime]]:
    """Return (exists, {version: earliest upload time})."""
    norm = normalize_pypi(name)
    data = fetch_json(f"https://pypi.org/pypi/{urllib.parse.quote(norm)}/json")
    if data is None:
        return False, {}
    times: dict[str, datetime] = {}
    releases = data.get("releases")
    if isinstance(releases, dict):
        for version, files in releases.items():
            stamps = [parse_time(f["upload_time_iso_8601"]) for f in files if f.get("upload_time_iso_8601")]
            if stamps:
                times[version] = min(stamps)
        return True, times
    # The "releases" key is marked deprecated in the PyPI JSON API docs. Fall back to the
    # Index API (JSON form of /simple/), which lists every file with its upload time.
    index = fetch_json(
        f"https://pypi.org/simple/{urllib.parse.quote(norm)}/",
        accept="application/vnd.pypi.simple.v1+json",
    )
    if index is None:
        return True, {}
    for file_info in index.get("files", []):
        stamp = file_info.get("upload-time")
        match = re.match(rf"^{re.escape(norm).replace('-', '[-_.]')}-([^-]+?)(?:-|\.tar|\.zip)",
                         file_info.get("filename", ""), re.IGNORECASE)
        if stamp and match:
            version = match.group(1)
            when = parse_time(stamp)
            if version not in times or when < times[version]:
                times[version] = when
    return True, times


# ---------------------------------------------------------------------------
# npm
# ---------------------------------------------------------------------------
def npm_upload_times(name: str) -> tuple[bool, dict[str, datetime], datetime | None]:
    """Return (exists, {version: publish time}, created time)."""
    quoted = urllib.parse.quote(name, safe="@")  # @scope/pkg -> @scope%2Fpkg
    data = fetch_json(f"https://registry.npmjs.org/{quoted}")
    if data is None:
        return False, {}, None
    time_map = data.get("time", {}) or {}
    created = parse_time(time_map["created"]) if "created" in time_map else None
    versions = {v: parse_time(t) for v, t in time_map.items() if v not in ("created", "modified")}
    return True, versions, created


# ---------------------------------------------------------------------------
# Input parsing
# ---------------------------------------------------------------------------
REQ_NAME = re.compile(r"^\s*([A-Za-z0-9][A-Za-z0-9._-]*)\s*(\[[^\]]*\])?\s*(==\s*([^\s;,#]+))?")


def read_requirements(path: str) -> list[tuple[str, str | None]]:
    """Read names (and exact == pins) from a requirements file. Options and URLs are skipped."""
    packages = []
    with open(path, encoding="utf-8") as handle:
        for raw in handle:
            line = raw.split("#", 1)[0].strip()
            if not line or line.startswith("-") or "://" in line:
                if line.startswith(("--extra-index-url", "--index-url", "-i ")):
                    print(f"NOTE    {path}: index option found, review it: {line}")
                continue
            match = REQ_NAME.match(line)
            if match:
                packages.append((match.group(1), match.group(4)))
    return packages


def read_package_json(path: str) -> list[tuple[str, str | None]]:
    """Read dependency names from package.json. Exact versions (1.2.3) are checked for age."""
    with open(path, encoding="utf-8") as handle:
        manifest = json.load(handle)
    packages = []
    for section in ("dependencies", "devDependencies", "optionalDependencies", "peerDependencies"):
        for name, spec in (manifest.get(section) or {}).items():
            exact = spec if re.fullmatch(r"\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?", str(spec)) else None
            packages.append((name, exact))
    return packages


def split_cli_spec(spec: str, ecosystem: str) -> tuple[str, str | None]:
    """'flask==3.0.0' (pypi) or 'left-pad@1.3.0' / '@types/node@20.1.0' (npm)."""
    if ecosystem == "pypi" and "==" in spec:
        name, version = spec.split("==", 1)
        return name.strip(), version.strip()
    if ecosystem == "npm" and "@" in spec[1:]:
        at = spec.rindex("@")
        return spec[:at], spec[at + 1:]
    return spec, None


# ---------------------------------------------------------------------------
# Check
# ---------------------------------------------------------------------------
def check(ecosystem: str, name: str, version: str | None, min_age: int, min_version_age: int,
          now: datetime) -> tuple[bool, str]:
    if ecosystem == "pypi":
        exists, versions = pypi_upload_times(name)
        first = min(versions.values()) if versions else None
    else:
        exists, versions, created = npm_upload_times(name)
        first = created or (min(versions.values()) if versions else None)

    if not exists:
        return False, f"FAIL    {name}: not found in the {ecosystem} registry (possible hallucinated name)"
    if first is None:
        return False, f"FAIL    {name}: exists but has no release dates; review it by hand"

    age_days = (now - first).days
    if age_days < min_age:
        return False, f"FAIL    {name}: first release {first:%Y-%m-%d}, only {age_days} days ago (minimum {min_age})"

    if version and min_version_age > 0:
        published = versions.get(version)
        if published is None:
            return False, f"FAIL    {name}=={version}: version not found in the registry"
        version_days = (now - published).days
        if version_days < min_version_age:
            return False, (f"FAIL    {name}=={version}: version published {published:%Y-%m-%d}, "
                           f"{version_days} days ago (minimum {min_version_age})")

    pinned = f"=={version}" if version else ""
    return True, f"OK      {name}{pinned}: first release {first:%Y-%m-%d} ({age_days} days ago)"


def main() -> int:
    parser = argparse.ArgumentParser(description="Fail when a package does not exist or is too new.")
    parser.add_argument("packages", nargs="*", help="package names, optionally name==ver (pypi) or name@ver (npm)")
    parser.add_argument("--ecosystem", choices=["pypi", "npm"], help="registry for names given on the command line")
    parser.add_argument("--requirements", action="append", default=[], help="requirements file (PyPI)")
    parser.add_argument("--package-json", action="append", default=[], help="package.json file (npm)")
    parser.add_argument("--min-age-days", type=int, default=30, help="minimum age of the first release (default 30)")
    parser.add_argument("--min-version-age-days", type=int, default=3,
                        help="minimum age of an exactly pinned version (default 3, 0 = skip)")
    args = parser.parse_args()

    work: list[tuple[str, str, str | None]] = []
    if args.packages:
        if not args.ecosystem:
            parser.error("--ecosystem is required when package names are given on the command line")
        work += [(args.ecosystem, *split_cli_spec(p, args.ecosystem)) for p in args.packages]
    for path in args.requirements:
        work += [("pypi", n, v) for n, v in read_requirements(path)]
    for path in args.package_json:
        work += [("npm", n, v) for n, v in read_package_json(path)]
    if not work:
        parser.error("nothing to check: give package names, --requirements or --package-json")

    now = datetime.now(timezone.utc)
    failed = lookup_errors = 0
    for ecosystem, name, version in work:
        try:
            ok, message = check(ecosystem, name, version, args.min_age_days, args.min_version_age_days, now)
        except LookupError_ as err:
            lookup_errors += 1
            print(f"ERROR   {name}: registry lookup failed: {err}")
            continue
        print(message)
        failed += 0 if ok else 1

    print(f"\nChecked {len(work)} package(s): {failed} failed, {lookup_errors} lookup error(s).")
    if failed:
        return EXIT_POLICY_FAIL
    if lookup_errors:
        return EXIT_LOOKUP_ERROR
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
