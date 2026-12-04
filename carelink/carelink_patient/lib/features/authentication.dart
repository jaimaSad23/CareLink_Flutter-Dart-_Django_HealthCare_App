// The authentication UI follows the four supplied CareLink design references.
import 'dart:ui' show MaskFilter, BlurStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/network/api_config.dart';
import '../core/network/auth_session.dart';
import '../core/network/auth_actions.dart';
import '../core/network/medication_api_client.dart';
import '../core/theme/carelink_colors.dart';
import 'home/data/patient_account_service.dart';
import 'home/domain/patient_account.dart';
import 'home/presentation/pages/patient_profile_page.dart';

part 'authentication/auth_widgets.dart';
part 'authentication/login_page.dart';
part 'authentication/registration_details_page.dart';
part 'authentication/registration_credentials_page.dart';
part 'authentication/registration_success_page.dart';
part 'authentication/recovery_page.dart';
part 'authentication/admin_home_page.dart';

const _deep = Color(0xFF005D55);
const _soft = Color(0xFFE7FAF4);
final _api = ApiClient();
