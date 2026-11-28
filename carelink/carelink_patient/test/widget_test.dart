import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carelink_patient/features/doctors/domain/doctor.dart';
import 'package:carelink_patient/features/doctors/presentation/widgets/doctor_booking_button.dart';

void main() {
  testWidgets('Doctor card booking button reports selected doctor', (tester) async {
    const doctor = Doctor(
      id: 501,
      fullName: 'Test Doctor',
      specialty: 'Cardiology',
      qualifications: 'MBBS',
      hospital: 'Test Hospital',
      experienceYears: 5,
      consultationFee: 500,
      about: '',
      isActive: true,
    );
    Doctor? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DoctorBookingButton(
          doctor: doctor,
          onPressed: (value) => selected = value,
        ),
      ),
    ));
    await tester.tap(find.text('Book Appointment'));
    expect(selected?.id, 501);
  });
}
