from rest_framework import serializers
from .models import ChatMessage, ChatSession
from .display_text import friendly_text


class ChatRequestSerializer(serializers.Serializer):
    query = serializers.CharField(required=False, allow_blank=True, default='', max_length=4000)
    file = serializers.ImageField(required=False)
    session_id = serializers.UUIDField(required=False)

    def validate_file(self, value):
        if value.size > 8 * 1024 * 1024:
            raise serializers.ValidationError('Image must be 8 MB or smaller.')
        if value.image.format not in {'JPEG', 'PNG', 'WEBP'}:
            raise serializers.ValidationError('Choose a JPEG, PNG or WebP image.')
        if value.image.width * value.image.height > 20_000_000:
            raise serializers.ValidationError('Image resolution is too large.')
        return value

    def validate(self, attrs):
        if not attrs.get('query') and not attrs.get('file'):
            raise serializers.ValidationError('Enter a message or attach an image.')
        return attrs


class ChatMessageSerializer(serializers.ModelSerializer):
    user_id = serializers.IntegerField(read_only=True)
    session_id = serializers.UUIDField(read_only=True)

    def to_representation(self, instance):
        data = super().to_representation(instance)
        if instance.role == 'user':
            data['text'] = friendly_text(instance.text)
        return data

    class Meta:
        model = ChatMessage
        fields = ('id', 'user_id', 'session_id', 'role', 'text', 'has_attachment',
                  'medicines', 'doctor_recommendation', 'actions', 'created_at')


class ChatSessionSerializer(serializers.ModelSerializer):
    user_id = serializers.IntegerField(read_only=True)
    message_count = serializers.IntegerField(read_only=True)
    last_message = serializers.SerializerMethodField()
    has_prescription = serializers.SerializerMethodField()
    doctor_recommendation = serializers.SerializerMethodField()

    def get_last_message(self, obj):
        msg = obj.messages.order_by('-created_at', '-id').first()
        return friendly_text(msg.text)[:100] if msg and msg.role == 'user' else (msg.text[:100] if msg else '')

    def get_has_prescription(self, obj):
        return obj.messages.filter(has_attachment=True).exists() or obj.messages.filter(medicines__isnull=False).exists()

    def get_doctor_recommendation(self, obj):
        return obj.messages.exclude(doctor_recommendation__isnull=True).exclude(doctor_recommendation='').values_list('doctor_recommendation', flat=True).last()

    class Meta:
        model = ChatSession
        fields = ('id', 'user_id', 'title', 'created_at', 'updated_at', 'message_count',
                  'last_message', 'has_prescription', 'doctor_recommendation')
