/// The server-issued receipt after a successful POST (HTTP 201).
/// The Flutter UI does not generate IDs or decide which patient is booking.
class AppointmentReceipt {
  const AppointmentReceipt({
    required this.appointmentId,
    required this.patientId,
    required this.doctorId,
    required this.slotId,
    required this.patientName,
    required this.doctorName,
    required this.specialty,
    required this.hospital,
    required this.dayOfWeek,
    required this.appointmentDate,
    required this.appointmentTimestamp,
    required this.time,
    required this.mode,
    required this.fee,
    required this.patientNote,
    required this.status,
    required this.createdAt,
    this.paymentId = '',
    this.paymentMethod = '',
    this.paymentStatus = '',
    this.walletProvider = '',
    this.paymentAmountCollected = '0.00',
    this.paymentTestAmount = '0.00',
  });

  final int appointmentId, patientId, doctorId, slotId;
  final String patientName, doctorName, specialty, hospital;
  final String dayOfWeek, appointmentDate, appointmentTimestamp, time;
  final String mode, fee, patientNote, status, createdAt;

  final String paymentId, paymentMethod, paymentStatus, walletProvider;
  final String paymentAmountCollected, paymentTestAmount;

  factory AppointmentReceipt.fromJson(Map<String, dynamic> response) {
    final dynamic value = response['patient_card'];
    final card = value is Map ? Map<String, dynamic>.from(value) : response;
    int id(String key) {
      final v = card[key] ?? response[key];
      return v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? 0;
    }

    String text(String key) => (card[key] ?? response[key])?.toString() ?? '';
    return AppointmentReceipt(
      appointmentId: id('appointment_id'),
      patientId: id('patient_id'),
      doctorId: id('doctor_id'),
      slotId: id('slot_id'),
      patientName: text('patient_name'),
      doctorName: text('doctor_name'),
      specialty: text('specialty'),
      hospital: text('hospital'),
      dayOfWeek: text('day_of_week'),
      appointmentDate: text('appointment_date'),
      appointmentTimestamp: text('appointment_timestamp'),
      time: text('time'),
      mode: text('mode'),
      fee: text('consultation_fee'),
      patientNote: text('patient_note'),
      status: text('status'),
      createdAt: text('created_at'),
      paymentId: text('payment_id'),
      paymentMethod: text('payment_method'),
      paymentStatus: text('payment_status'),
      walletProvider: text('wallet_provider'),
      paymentAmountCollected: text('payment_amount_collected').isEmpty ? '0.00' : text('payment_amount_collected'),
      paymentTestAmount: text('payment_test_amount').isEmpty ? '0.00' : text('payment_test_amount'),
    );
  }
}
