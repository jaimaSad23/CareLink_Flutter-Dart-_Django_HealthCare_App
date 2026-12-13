import '../../../my_medication/data/reminder_service.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/auth_actions.dart';
import '../../../../core/network/auth_session.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/theme/medication_feature_theme.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../../../core/widgets/patient_header.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../../../labs/presentation/pages/lab_results_page.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../data/patient_account_service.dart';
import '../../domain/patient_account.dart';
import 'patient_profile_page.dart';
import 'profile_support_pages.dart';
import '../../../../core/network/session_http.dart';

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
    setState(() {
      _loading = true;
      _error = null;
      _photoError = null;
    });
    try {
      final account = await PatientAccountService.fetchAccount();
      if (!mounted || revision != _revision) return;
      setState(() => _account = account);
      try {
        final data = await _api.get(_photoPath) as Map<String, dynamic>;
        if (!mounted || revision != _revision) return;
        setState(() => _photo = _decodePhoto(data));
      } catch (e) {
        if (mounted && revision == _revision) {
          setState(() => _photoError = e.toString());
        }
      }
    } catch (e) {
      if (mounted && revision == _revision)
        setState(() => _error = e.toString());
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  Uint8List? _decodePhoto(Map<String, dynamic> data) =>
      data['photo'] is String ? base64Decode(data['photo'] as String) : null;

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const PatientProfilePage(showLogout: false),
      ),
    );
    if (mounted && updated == true) await _load();
  }

  Future<void> _changePhoto() async {
    if (_photoBusy || _loading) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (_photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: danger),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() {
      _photoBusy = true;
      _photoError = null;
    });
    try {
      if (choice == 'remove') {
        await _api.delete(_photoPath);
        if (mounted) setState(() => _photo = null);
      } else {
        final image = await ImagePicker().pickImage(
          source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 85,
        );
        if (!mounted || image == null) return;
        final data = await _api.postFile(
          _photoPath,
          'photo',
          File(image.path),
        ) as Map<String, dynamic>;
        if (mounted) setState(() => _photo = _decodePhoto(data));
      }
    } catch (e) {
      if (mounted) setState(() => _photoError = e.toString());
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  bool _returning = false;
  Future<void> _returnToMain() async {
    if (_returning) return;
    setState(() => _returning = true);
    final epoch = AuthSession.generation;
    try {
      await _api.postJson('/api/patient/profile/family/return/', {});
      await ReminderService.clearAccountReminders();
      if (epoch == AuthSession.generation) AuthSession.returnToOwner();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _returning = false);
    }
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _glassCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: glassMint.withValues(alpha: 0.87),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.88)),
            boxShadow: [
              BoxShadow(
                color: green.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _menuTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback action, {
    bool logout = false,
  }) {
    final accent = logout ? danger : green;
    final bg = logout
        ? const Color(0xFFFFF0EF)
        : glassMint.withValues(alpha: 0.90);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: bg,
            child: InkWell(
              onTap: action,
              splashColor: mintPressed.withValues(alpha: .30),
              highlightColor: mintPressed.withValues(alpha: .24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: logout ? const Color(0xFFFFE0DF) : mint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(icon, color: accent, size: 31),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: logout ? danger : navy,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: muted,
                              fontSize: 13.2,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: logout ? danger : muted,
                      size: 28,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _identity(PatientAccount? account) {
    return _glassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: mint,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: green.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  backgroundColor: Colors.transparent,
                  foregroundImage: _photo == null ? null : MemoryImage(_photo!),
                  child: _photo == null
                      ? const Icon(Icons.person_rounded, color: green, size: 58)
                      : null,
                ),
              ),
              Positioned(
                right: -2,
                bottom: 8,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: CircleAvatar(
                    radius: 19,
                    backgroundColor: green,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: _photoBusy || _loading ? null : _changePhoto,
                      icon: _photoBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account?.displayName ?? AuthSession.username ?? 'Patient',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AuthSession.familyMode ? 'Family profile' : '@${account?.username ?? AuthSession.username ?? ''}',
                  style: const TextStyle(color: muted, fontSize: 14.2),
                ),
                if (account?.email.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      account!.email,
                      style: const TextStyle(color: muted, fontSize: 14.2),
                    ),
                  ),
                if (account?.phoneNumber.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      account!.phoneNumber,
                      style: const TextStyle(color: muted, fontSize: 14.2),
                    ),
                  ),
                const SizedBox(height: 14),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    backgroundColor: mint,
                    foregroundColor: green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: _edit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text(
                    'Edit Profile',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PostLoginBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () async {
              SessionHttp.invalidate();
              if (!_photoBusy) await _load();
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              children: [
                PatientHeader(
                  onProfilePage: true,
                  profilePhoto: _photo == null ? null : MemoryImage(_photo!),
                ),
                const SizedBox(height: 16),
                _identity(_account),
                const SizedBox(height: 16),
                if (_loading)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: const LinearProgressIndicator(minHeight: 4),
                  ),
                if (_error != null || _photoError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error ?? _photoError!,
                            style: const TextStyle(color: navy),
                          ),
                        ),
                        TextButton(
                          onPressed: _photoBusy ? null : _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                _menuTile(
                  Icons.person_outline,
                  'Personal Information',
                  'View and update your personal details',
                  _edit,
                ),
                if (AuthSession.familyMode)
                  _menuTile(Icons.switch_account_outlined, 'Return to main profile', 'Currently managing ${AuthSession.familyName}', _returnToMain)
                else
                  _menuTile(Icons.groups_rounded, 'Family Care Hub & Switch Profile', 'Add, edit or switch to a family profile', () => _open(const FamilyCarePage())),
                _menuTile(
                  Icons.medical_information_outlined,
                  'Health Records',
                  'View and manage your medical records',
                  () => _open(const LabResultsPage()),
                ),
                _menuTile(
                  Icons.calendar_month_outlined,
                  'Appointments',
                  'View upcoming and past appointments',
                  () => _open(const ProfileHistoryPage(prescriptions: false)),
                ),
                _menuTile(
                  Icons.medication_outlined,
                  'My Medicines',
                  'Track and manage your medicines',
                  () => _open(
                    const MedicationFeatureTheme(child: MyMedicationPage()),
                  ),
                ),
                _menuTile(
                  Icons.receipt_long_outlined,
                  'My Prescriptions',
                  'View and manage your prescriptions',
                  () => _open(const ProfileHistoryPage(prescriptions: true)),
                ),
                if (!AuthSession.familyMode)
                _menuTile(
                  Icons.verified_user_outlined,
                  'Account and Security',
                  'Change password, security settings and more',
                  () => _open(const AccountSecurityPage()),
                ),
                _menuTile(
                  Icons.help_outline,
                  'Help and Support',
                  'FAQs, contact support and app guidance',
                  () => _open(const ProfileInformationPage(about: false)),
                ),
                _menuTile(
                  Icons.info_outline,
                  'About',
                  'Learn more about CareLink',
                  () => _open(const ProfileInformationPage(about: true)),
                ),
                _menuTile(
                  Icons.logout_rounded,
                  'Log Out',
                  'Sign out from your account',
                  () => signOut(context),
                  logout: true,
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const SafeArea(
        top: false,
        child: PatientBottomNavigation(selectedTab: ''),
      ),
    );
  }
}
