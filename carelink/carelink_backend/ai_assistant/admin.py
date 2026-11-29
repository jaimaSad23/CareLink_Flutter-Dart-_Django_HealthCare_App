from django.contrib import admin
from .models import ChatSession, ChatMessage


@admin.register(ChatSession)
class ChatSessionAdmin(admin.ModelAdmin):
    list_display = ('id', 'user', 'title', 'updated_at')
    readonly_fields = ('id', 'created_at', 'updated_at')
    search_fields = ('title',)


@admin.register(ChatMessage)
class ChatMessageAdmin(admin.ModelAdmin):
    list_display = ('id', 'user', 'role', 'session', 'created_at')
    list_filter = ('role',)
    readonly_fields = ('id', 'created_at')
