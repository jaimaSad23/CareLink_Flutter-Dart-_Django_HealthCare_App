"""Medicine product photos. Every photo lives in one place: media/medicine/.

GET /media/medicine/<file>          original photo
GET /media/medicine/<file>?w=320    resized WebP (cached on disk after the first request)

Only public product photos are served here; no patient uploads or reports.
"""
import hashlib
import io
import threading
from pathlib import Path

from django.conf import settings
from django.http import FileResponse, Http404, HttpResponseNotModified
from django.views.decorators.http import require_safe

ALLOWED_SUFFIXES = {'.png', '.jpg', '.jpeg', '.webp'}
# Fixed sizes only, so a client cannot fill the disk with arbitrary variants.
ALLOWED_WIDTHS = (96, 160, 240, 320, 480, 640)
CACHE_HEADER = 'public, max-age=2592000, immutable'
_lock = threading.Lock()


def photo_root() -> Path:
    return (Path(settings.MEDIA_ROOT) / 'medicine').resolve()


def _source(filename: str) -> Path:
    if Path(filename).name != filename or Path(filename).suffix.lower() not in ALLOWED_SUFFIXES:
        raise Http404('Medicine image not found.')
    root = photo_root()
    path = root / filename
    if path.is_symlink() or path.resolve().parent != root or not path.is_file():
        raise Http404('Medicine image not found.')
    return path


def _width(request):
    raw = request.GET.get('w')
    if not raw:
        return None
    try:
        wanted = int(raw)
    except ValueError:
        return None
    # Round up to the next allowed size (or the largest).
    return next((w for w in ALLOWED_WIDTHS if w >= wanted), ALLOWED_WIDTHS[-1])


def _thumbnail(source: Path, width: int) -> Path:
    stat = source.stat()
    key = hashlib.sha1(f'{source.name}:{stat.st_mtime_ns}:{stat.st_size}:{width}'.encode()).hexdigest()[:16]
    target = source.parent / '.thumbs' / f'{source.stem}-{width}-{key}.webp'
    if target.is_file():
        return target
    from PIL import Image  # imported lazily: only the first request per size pays for it
    with _lock:
        if target.is_file():
            return target
        target.parent.mkdir(exist_ok=True)
        with Image.open(source) as image:
            image = image.convert('RGBA') if image.mode in ('P', 'LA') else image
            if image.width > width:
                image.thumbnail((width, width * 4), Image.LANCZOS)
            buffer = io.BytesIO()
            image.save(buffer, 'WEBP', quality=80, method=4)
        tmp = target.with_suffix('.tmp')
        tmp.write_bytes(buffer.getvalue())
        tmp.replace(target)
    return target


@require_safe
def medicine_image(request, filename):
    source = _source(filename)
    width = _width(request)
    path = _thumbnail(source, width) if width else source
    stat = path.stat()
    etag = f'"{stat.st_mtime_ns:x}-{stat.st_size:x}"'
    if request.headers.get('If-None-Match') == etag:
        response = HttpResponseNotModified()
    else:
        response = FileResponse(path.open('rb'), content_type='image/webp' if width else None)
    response['ETag'] = etag
    response['Cache-Control'] = CACHE_HEADER
    response['X-Content-Type-Options'] = 'nosniff'
    return response
