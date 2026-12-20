"""Update the existing public Bilibili Toy using the creator's official CLI session.

Only the immutable build and non-secret identifiers belong in the release journal.
The CLI owns OAuth. Preview URLs are capabilities and never enter logs or state.
"""
from __future__ import annotations

import gzip
import hashlib
from datetime import datetime, timezone
from html import unescape
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time
from urllib.parse import urljoin, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
import zipfile
import zlib

from release_console import set_stage


ROOT = Path(__file__).resolve().parents[1]
REVIEW_SECONDS = 900
POLL_SECONDS = 20
HOST = 'www.bilibili.com'
CONTENT_HOST = 'www.bilibilitoy.com'
PUBLIC_URL = re.compile(r'https://www\.bilibili\.com/toy/([A-Za-z0-9_-]+)/index\.html')
RESOURCE_NAMES = ('guide.js', 'guide.css')


class ToyError(ValueError):
    """A release-stopping error safe to expose on the quiet console."""


class NotSubmitted(ToyError):
    """The CLI or server explicitly declined this request before accepting it."""


def enabled(config, audience):
    # Older frozen releases never opted into a Toy deployment.
    return audience == 'public' and 'bilibili_toy' in config


def package_name(version):
    return f'spellwoven-wands-wiki-{version}.zip'


def target(config):
    toy = config.get('bilibili_toy')
    if (not isinstance(toy, dict) or not PUBLIC_URL.fullmatch(str(toy.get('url', '')))
            or any(not re.fullmatch(r'[1-9]\d*', str(toy.get(k, ''))) for k in ('id', 'author_mid'))):
        raise ToyError('Expected an existing Bilibili Toy ID, author MID and /toy/<slug>/index.html URL.')
    return {k: str(toy[k]) for k in ('id', 'author_mid', 'url')}


def _sha(data):
    return hashlib.sha256(data).hexdigest()


def _identity(state):
    version = state['version']
    artifacts = state['artifact_hashes']
    return dict(target(state['config']), version=version, commit=state['steps'].get('commit'),
                zip_sha256=artifacts[package_name(version)],
                guide_sha256=artifacts[f'field-guide-{version}.zip'])


def validate_snapshot(directory, state):
    """Keep resume bound to the same public target, guide, package and commit."""
    version = state['version']
    names = (package_name(version), f'field-guide-{version}.zip')
    if any(not state['artifact_hashes'].get(name) for name in names):
        raise ToyError('Frozen public release is missing its Toy or field guide ZIP.')
    identity = _identity(state)
    if _sha((directory / names[0]).read_bytes()) != identity['zip_sha256']:
        raise ToyError('The frozen Toy ZIP changed.')
    pending, receipt = state.get('pending', {}).get('toy'), state['steps'].get('toy')
    if 'toy' in state.get('pending', {}) and (not isinstance(pending, dict)
            or pending.get('phase') not in ('submitting', 'submitted')):
        raise ToyError('Invalid pending Toy submission. Inspect the creator portal before resuming.')
    for record in (pending, receipt):
        if record is not None and (not isinstance(record, dict) or not identity['commit']
                                   or any(record.get(k) != v for k, v in identity.items())):
            raise ToyError('Toy journal belongs to another release or target.')
    if pending is not None and receipt is not None:
        raise ToyError('Conflicting pending and completed Toy updates.')
    if 'toy' in state['steps'] and (not receipt or receipt.get('status') != 'verified'):
        raise ToyError('Missing verified Toy update receipt.')
    return identity


def _executable():
    explicit = os.environ.get('TOY_CLI')
    if explicit:
        candidates = [Path(explicit)]
    else:
        binary = 'toy.exe' if os.name == 'nt' else 'toy'
        candidates = [ROOT / 'dist/release-tools' / binary]
        if path := shutil.which(binary):
            candidates.append(Path(path))
        if os.name == 'nt' and os.environ.get('LOCALAPPDATA'):
            candidates.append(Path(os.environ['LOCALAPPDATA']) / 'Programs/toy/toy.exe')
        candidates.append(Path.home() / '.local/bin' / binary)
    for candidate in candidates:
        if candidate.is_file() and (os.name != 'nt' or candidate.suffix.lower() == '.exe'):
            return str(candidate.resolve())
    raise ToyError('Bilibili Toy CLI not found. Install the official toy CLI or set TOY_CLI to its path.')


def _cli(*args):
    # release.run prints stdout/stderr. Never use it for creator data or private previews.
    executable = _executable()
    env = {k: v for k, v in os.environ.items() if k not in ('GH_TOKEN', 'GITHUB_TOKEN', 'STEAM_USER')}
    try:
        result = subprocess.run([executable, *map(str, args), '--json'], env=env,
                                stdin=subprocess.DEVNULL, capture_output=True, text=True,
                                encoding='utf-8', errors='replace', timeout=150)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise ToyError(f'Toy {args[0]} did not finish ({type(exc).__name__}).') from None
    if result.returncode:
        error = result.stderr + '\n' + result.stdout
        if re.search(r'toy login|登录态已失效|未登录|\b3070(?:01|29)\b', error, re.I):
            raise NotSubmitted(f'Bilibili authorization required. Run "{executable}" login in an interactive terminal.')
        code = re.search(r'\bcode=(\d+)', error)
        if code and code[1] == '307000':
            raise NotSubmitted('Toy rejected the request parameters (307000). Check the ZIP and CLI version.')
        hint = f' (code {code[1]})' if code else ''
        raise ToyError(f'Toy {args[0]} failed{hint}. Check the creator portal for the release status.')
    try:
        return json.loads(result.stdout)
    except ValueError:
        raise ToyError(f'Toy {args[0]} returned no valid JSON receipt.') from None


def _item(toy):
    """Find the configured ID among the logged-in creator's own works."""
    slug = PUBLIC_URL.fullmatch(toy['url'])[1]
    for page in range(1, 101):
        data = _cli('mylist', '--page', page, '--size', 20)
        rows = data
        if isinstance(data, dict):
            rows = next((data[key] for key in ('list', 'items', 'toys', 'records', 'data')
                         if isinstance(data.get(key), list)), None)
        if not isinstance(rows, list):
            raise ToyError('Unsupported Toy mylist response. Check the official CLI version.')
        for row in rows:
            if not isinstance(row, dict) or str(row.get('id', row.get('toy_id'))) != toy['id']:
                continue
            if row.get('slug') and row['slug'] != slug:
                raise ToyError('The configured Toy ID and creator slug differ.')
            visibility = str(row.get('visibility', '')).lower().replace('_', '-')
            if (visibility in ('link', 'link-only', 'password', 'private', '仅链接可见', '密码可见')
                    or row.get('app_only') in (True, 1, '1', 'true')):
                raise ToyError('Toy is no longer publicly accessible. Code releases do not change its visibility.')
            return row
        if len(rows) < 20 or (isinstance(data, dict) and data.get('has_more') is False):
            break
    raise ToyError(f'Toy {toy["id"]} was not found under this creator. Refusing to create or replace a page.')


def _check_url(url, *, asset=False):
    parsed = urlsplit(url)
    host = parsed.netloc.lower()
    if (parsed.scheme != 'https' or not (host in (HOST, CONTENT_HOST)
            or (asset and re.fullmatch(r'[a-z0-9.-]+\.hdslb\.com', host)))):
        raise ToyError('Unexpected Toy host. Refusing to follow the link.')


class _ToyRedirects(HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, newurl):
        _check_url(newurl, asset=True)
        return super().redirect_request(request, fp, code, msg, headers, newurl)


def _read(url, *, asset=False):
    """Anonymous browser-like GET. Do not expose signed URLs in chained exceptions."""
    try:
        _check_url(url, asset=asset)
        req = Request(url, headers={'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                                   'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36',
                                   'Referer': 'https://www.bilibili.com/', 'Cache-Control': 'no-cache'})
        with build_opener(_ToyRedirects()).open(req, timeout=12) as response:
            _check_url(response.geturl(), asset=asset)
            # The Toy CDN can return gzip even to clients requesting identity.
            # Bound the decoded bytes, since these are compared with the ZIP.
            if response.headers.get('Content-Encoding', '').strip().lower() == 'gzip':
                with gzip.GzipFile(fileobj=response, mode='rb') as stream:
                    return stream.read(50_000_001)
            return response.read(50_000_001)
    except (OSError, EOFError, zlib.error, ValueError, HTTPException) as exc:
        raise ToyError(f'Toy page could not be read ({type(exc).__name__}).') from None


def _content_url(url, *, public=None):
    """Bilibili wraps the entry in a host page. Only follow its own content frame."""
    if urlsplit(url).netloc == CONTENT_HOST and not public:
        return url
    wrapper = _read(url).decode('utf-8', errors='replace')
    if public:
        meta = re.search(r'window\.__TOY_META__\s*=\s*\{([^}]+)\}', wrapper)
        for field, key in (('toy_id', 'id'), ('author_mid', 'author_mid')):
            if not meta or not re.search(rf'["\x27]?\b{field}["\x27]?\s*:\s*["\x27]?{public[key]}\b', meta[1]):
                raise ToyError('The public Toy page does not identify the expected work and author.')
    for src in re.findall(r'<iframe\b[^>]*?\bsrc=["\x27]([^"\x27]+)', wrapper, re.I):
        link = urljoin(url, unescape(src))
        parsed = urlsplit(link)
        if (parsed.scheme == 'https' and parsed.netloc == CONTENT_HOST and parsed.path.startswith('/toy/')
                and (not public or parsed.path == urlsplit(public['url']).path)):
            return link
    raise ToyError('No matching Bilibili Toy content frame was found.')


def _review_status(row):
    labels = {str(row.get(key, '')).strip().lower()
              for key in ('status', 'status_text', 'review_status', 'audit_status')}
    if labels.intersection(('rejected', 'refused', 'failed', '审核未通过', '已驳回', '未通过')):
        return 'rejected'
    if labels.intersection(('pending', 'reviewing', 'in_review', 'auditing', '审核中')):
        return 'pending'
    # Numeric or unknown status codes never constitute evidence of approval.
    return 'unknown'


def preflight(config):
    toy = target(config)
    if _review_status(_item(toy)) == 'pending':
        raise ToyError('An update to this Toy is already under review. Check the creator portal before publishing.')
    return _content_url(toy['url'], public=toy)


def _resources(directory, identity):
    with zipfile.ZipFile(directory / package_name(identity['version'])) as archive:
        return {name: _sha(archive.read(name)) for name in RESOURCE_NAMES}


def _readback(url, identity, resources, *, preview=False):
    content = _content_url(url, public=None if preview else identity)
    entry = _read(content)
    marker = f'<meta name="spellwoven-release" content="{identity["version"]}:{identity["guide_sha256"]}">'
    if marker.encode() not in entry:
        raise ToyError('Toy does not yet serve the expected version and frozen guide fingerprint.')
    for name, expected in resources.items():
        if (f'"./{name}"'.encode() not in entry
                or _sha(_read(urljoin(content, name), asset=True)) != expected):
            raise ToyError(f'Toy {name} differs from the frozen build.')
    return dict(identity, status='verified', resources=resources)


def deploy(directory, state, persist):
    """Submit once, then wait for the exact build to become publicly readable."""
    identity = validate_snapshot(directory, state)
    if (state['audience'] != 'public' or not identity['commit']
            or not state.get('approved_notes_sha256') or not state['steps'].get('pages')):
        raise ToyError('Toy updates require an approved public release with deployed Pages.')
    resources = _resources(directory, identity)
    pending = state.setdefault('pending', {})
    if 'toy' not in pending:
        set_stage('publish/toy-preview')
        current = _read(preflight(state['config']))
        # The first, browser-published version predates our marker. Subsequent
        # releases can also recover a completed upload without its local receipt.
        live = re.search(rb'<meta name="spellwoven-release" content="(\d+\.\d+\.\d+):[0-9a-f]{64}">', current)
        if live:
            current_version = live[1].decode('ascii')
            if current_version == identity['version']:
                return _readback(identity['url'], identity, resources)
            if tuple(map(int, current_version.split('.'))) > tuple(map(int, identity['version'].split('.'))):
                raise ToyError('A newer Toy build is already live. Refusing to roll back the public guide.')
        args = ('update', identity['id'], directory / package_name(identity['version']))
        preview = _cli(*args)
        link = preview.get('preview_url') if isinstance(preview, dict) else None
        if not isinstance(link, str) or not link or link == identity['url']:
            raise ToyError('Toy did not return a private preview for this update.')
        _check_url(link)
        _readback(link, identity, resources, preview=True)
        # Recheck the file after preview. An unknown submit outcome must never cause a second update.
        validate_snapshot(directory, state)
        set_stage('publish/toy-submit')
        pending['toy'] = dict(identity, phase='submitting', started_utc=datetime.now(timezone.utc).isoformat())
        persist()
        try:
            submitted = _cli(*args, '--yes')
        except NotSubmitted:
            # A definite refusal can be retried after the underlying issue is resolved.
            # Timeouts, unexpected JSON and interruptions deliberately keep the intent.
            del pending['toy']
            persist()
            raise
        if (not isinstance(submitted, dict) or str(submitted.get('id', submitted.get('toy_id'))) != identity['id']
                or submitted.get('status') is None):
            raise ToyError('Toy submission is unconfirmed. Inspect the creator portal. Resume will only read back.')
        pending['toy']['phase'] = 'submitted'
        persist()

    set_stage('publish/toy-review')
    deadline = time.monotonic() + REVIEW_SECONDS
    detail = 'Awaiting approval.'
    while True:
        status = _review_status(_item(identity))
        if status == 'rejected':
            raise ToyError('Toy update rejected. Inspect the creator portal. No automatic resubmission.')
        if status != 'pending':
            try:
                return _readback(identity['url'], identity, resources)
            except ToyError as exc:
                detail = str(exc)
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise ToyError(f'Toy review not confirmed. {detail} Resume waits without resubmitting.')
        time.sleep(min(POLL_SECONDS, remaining))


def verify(directory, state):
    identity = validate_snapshot(directory, state)
    if not state['steps'].get('toy'):
        raise ToyError('Missing Toy release receipt.')
    return _readback(identity['url'], identity, _resources(directory, identity))
