"""
admin.py  ->  shows our tables in the Django admin panel (http://127.0.0.1:8000/admin/)
so we can add / edit / delete medicines using a ready-made website. No extra code needed.
"""

from django.contrib import admin

from .models import Category, Medicine

admin.site.register(Category)
admin.site.register(Medicine)
