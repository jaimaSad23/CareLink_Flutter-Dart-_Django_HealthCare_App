import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/auth_actions.dart';
import '../../../../core/network/auth_session.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/theme/medication_feature_theme.dart';
import '../../../../core/widgets/patient_header.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../data/patient_account_service.dart';
import '../../domain/patient_account.dart';
import '../../../labs/presentation/pages/lab_results_page.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import 'patient_profile_page.dart';
import 'profile_support_pages.dart';

class PatientProfileHub extends StatefulWidget {
  const PatientProfileHub({super.key});
  @override
  State<PatientProfileHub> createState() => _PatientProfileHubState();
}

class _PatientProfileHubState extends State<PatientProfileHub> {
  final _api = ApiClient();
  PatientAccount? _account;
  Uint8List? _photo;
  bool _loading = true, _photoBusy = false;
  String? _error, _photoError;
  int _revision = 0;
  static const _photoPath = '/api/patient/profile/photo/';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final revision = ++_revision;
    setState(() { _loading = true; _error = null; _photoError = null; });
    try {
      final account = await PatientAccountService.fetchAccount();
      if (!mounted || revision != _revision) return;
      setState(() => _account = account);
      try {
        final data = await _api.get(_photoPath) as Map<String, dynamic>;
        if (!mounted || revision != _revision) return;
        setState(() => _photo = _decodePhoto(data));
      } catch (e) {
        if (mounted && revision == _revision) setState(() => _photoError = e.toString());
      }
    } catch (e) {
      if (mounted && revision == _revision) setState(() => _error = e.toString());
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  Uint8List? _decodePhoto(Map<String,dynamic> data) => data['photo'] is String ? base64Decode(data['photo'] as String) : null;

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const PatientProfilePage(showLogout: false)));
    if (mounted && updated == true) await _load();
  }

  Future<void> _changePhoto() async {
    if (_photoBusy || _loading) return;
    final choice = await showModalBottomSheet<String>(context: context, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, 'camera')),
      ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(ctx, 'gallery')),
      if (_photo != null) ListTile(leading: const Icon(Icons.delete_outline, color: danger), title: const Text('Remove photo'), onTap: () => Navigator.pop(ctx, 'remove')),
    ])));
    if (!mounted || choice == null) return;
    setState(() { _photoBusy = true; _photoError = null; });
    try {
      if (choice == 'remove') {
        await _api.delete(_photoPath);
        if (mounted) setState(() => _photo = null);
      } else {
        final image = await ImagePicker().pickImage(source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 800, maxHeight: 800, imageQuality: 85);
        if (!mounted || image == null) return;
        final data = await _api.postFile(_photoPath, 'photo', File(image.path)) as Map<String, dynamic>;
        if (mounted) setState(() => _photo = _decodePhoto(data));
      }
    } catch (e) {
      if (mounted) setState(() => _photoError = e.toString());
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _tile(IconData icon, String title, String subtitle, VoidCallback action, {bool logout = false}) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(color: logout ? const Color(0xFFFFF0EF) : Colors.white.withValues(alpha: .93), borderRadius: BorderRadius.circular(17),
      boxShadow: [BoxShadow(color: green.withValues(alpha: .035), blurRadius: 10, offset: const Offset(0, 3))]),
    child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(17), onTap: action,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11), child: Row(children: [
        CircleAvatar(radius: 23, backgroundColor: logout ? const Color(0xFFFFE0DF) : mint, child: Icon(icon, color: logout ? danger : green, size: 25)),
        const SizedBox(width: 15),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(color: logout ? danger : navy, fontSize: 15.5, fontWeight: FontWeight.w800)),
          if (subtitle.isNotEmpty) ...[const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: muted, fontSize: 12.5, height: 1.2))],
        ])),
        Icon(Icons.chevron_right_rounded, size: 22, color: logout ? danger : muted),
      ])),
    )),
  );

  Widget _identity(PatientAccount? account) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Stack(clipBehavior: Clip.none, children: [
        CircleAvatar(radius: 43, backgroundColor: mint, foregroundImage: _photo == null ? null : MemoryImage(_photo!),
          child: _photo == null ? const Icon(Icons.person_rounded, color: green, size: 47) : null),
        Positioned(bottom: -1, right: -1, child: Material(color: Colors.white, shape: const CircleBorder(), child: Padding(padding: const EdgeInsets.all(3), child: CircleAvatar(radius: 17, backgroundColor: green,
          child: IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(), tooltip: 'Change profile photo', onPressed: _photoBusy || _loading ? null : _changePhoto,
            icon: _photoBusy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18)),
        )))),
      ]),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(account?.displayName ?? AuthSession.username ?? 'Patient', style: const TextStyle(color: navy, fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('@${account?.username ?? AuthSession.username ?? ''}', style: const TextStyle(color: muted, fontSize: 13)),
        if (account?.email.isNotEmpty == true) Text(account!.email, style: const TextStyle(color: muted, fontSize: 13)),
        if (account?.phoneNumber.isNotEmpty == true) Text(account!.phoneNumber, style: const TextStyle(color: muted, fontSize: 13)),
        const SizedBox(height: 5),
        TextButton.icon(style: TextButton.styleFrom(backgroundColor: mint, foregroundColor: green, padding: const EdgeInsets.symmetric(horizontal: 12), minimumSize: const Size(0, 34)),
          onPressed: _edit, icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit Profile', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: pageBackground,
    body: DecoratedBox(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF5FFFC),Color(0xFFE4F9F4),Color(0xFFF0FFF9)])),
      child: SafeArea(bottom: false, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 700), child: RefreshIndicator(
        onRefresh: () async { if (!_photoBusy) await _load(); }, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 18), children: [
          PatientHeader(onProfilePage: true, profilePhoto: _photo == null ? null : MemoryImage(_photo!)),
          const SizedBox(height: 12),
          _identity(_account),
          if (_loading) const Padding(padding: EdgeInsets.symmetric(vertical: 5), child: LinearProgressIndicator(minHeight: 2)),
          if (_error != null || _photoError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Expanded(child: Text(_error ?? _photoError!, style: const TextStyle(color: danger))), TextButton(onPressed: _photoBusy ? null : _load, child: const Text('Retry'))])),
          const SizedBox(height: 12),
          _tile(Icons.person_outline, 'Personal Information', 'View and update your personal details', _edit),
          _tile(Icons.groups_rounded, 'Family Care Hub', 'Manage family members and their health profiles', () => _open(const FamilyCarePage())),
          _tile(Icons.medical_information_outlined, 'Health Records', 'View and manage your medical records', () => _open(const LabResultsPage())),
          _tile(Icons.calendar_month_outlined, 'Appointments', 'View upcoming and past appointments', () => _open(const ProfileHistoryPage(prescriptions: false))),
          _tile(Icons.medication_outlined, 'My Medicines', 'Track and manage your medicines', () => _open(const MedicationFeatureTheme(child: MyMedicationPage()))),
          _tile(Icons.receipt_long_outlined, 'Prescriptions', 'View and manage your prescriptions', () => _open(const ProfileHistoryPage(prescriptions: true))),
          _tile(Icons.verified_user_outlined, 'Account and Security', 'Change password and manage your account', () => _open(const AccountSecurityPage())),
          _tile(Icons.help_outline, 'Help and Support', 'FAQs and app guidance', () => _open(const ProfileInformationPage(about: false))),
          _tile(Icons.info_outline, 'About', 'Learn more about CareLink', () => _open(const ProfileInformationPage(about: true))),
          _tile(Icons.logout_rounded, 'Log Out', '', () => signOut(context), logout: true),
        ]),
      )))),
    ),
    bottomNavigationBar: const SafeArea(top: false, child: PatientBottomNavigation(selectedTab: 'Profile', showProfile: true)),
  );
}
