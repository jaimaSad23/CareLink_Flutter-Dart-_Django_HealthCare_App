"""Endpoints for the active doctor directory and doctor details."""
from rest_framework import generics
from ..models import Doctor
from ..serializers import DoctorSerializer

class DoctorListAPIView(generics.ListAPIView):
    queryset = Doctor.objects.filter(is_active=True).order_by("id")
    serializer_class = DoctorSerializer

class DoctorDetailAPIView(generics.RetrieveAPIView):
    queryset = Doctor.objects.filter(is_active=True)
    serializer_class = DoctorSerializer
