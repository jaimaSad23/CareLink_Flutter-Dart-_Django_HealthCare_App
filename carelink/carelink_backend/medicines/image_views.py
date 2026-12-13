"""Public product photos only. No patient uploads or reports are served here."""
from pathlib import Path
from django.conf import settings
from django.http import FileResponse, Http404
from django.views.decorators.http import require_safe

@require_safe
def medicine_image(request, filename):
    if (Path(filename).name != filename or Path(filename).suffix.lower() not in
            {'.png', '.jpg', '.jpeg', '.webp'}):
        raise Http404('Medicine image not found.')
    roots = [Path(settings.MEDIA_ROOT) / 'medicine',
             Path(__file__).resolve().parent / 'static' / 'medicine_catalogue']
    for directory in roots:
        root = directory.resolve()
        path = root / filename
        if not path.is_symlink() and path.resolve().parent == root and path.is_file():
            break
    else:
        raise Http404('Medicine image not found.')
    response = FileResponse(path.open('rb'))
    response["Cache-Control"] = "public, max-age=604800, immutable"
    response['X-Content-Type-Options'] = 'nosniff'
    return response
