from django.views.generic import TemplateView


class AdminPortalView(TemplateView):
    """Serves the single-page admin portal. All data comes from /api/admin/* with an admin session token."""
    template_name = 'portal/index.html'

    def get(self, request, *args, **kwargs):
        response = super().get(request, *args, **kwargs)
        response['Cache-Control'] = 'no-store'
        response['X-Frame-Options'] = 'DENY'
        response['Referrer-Policy'] = 'same-origin'
        return response
