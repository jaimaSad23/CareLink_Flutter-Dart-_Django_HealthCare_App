"""Endpoints for the active doctor directory and doctor details."""
from rest_framework import generics
from rest_framework.permissions import AllowAny
from ..models import Doctor
from ..serializers import DoctorSerializer

class DoctorListAPIView(generics.ListAPIView):
    authentication_classes = []
    permission_classes = [AllowAny]
    queryset = Doctor.objects.filter(is_active=True).order_by("id")
    serializer_class = DoctorSerializer

class DoctorDetailAPIView(generics.RetrieveAPIView):
    authentication_classes = []
    permission_classes = [AllowAny]
    queryset = Doctor.objects.filter(is_active=True)
    serializer_class = DoctorSerializer
