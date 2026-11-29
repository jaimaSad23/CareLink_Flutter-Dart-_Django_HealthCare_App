// ==================================================
// WIDGET: VerificationBadge
// PURPOSE: Shows the catalogue check result using clean, professional tags:
//
//   - matched: 🟢 Name matched in catalogue
//   - possible_match: ⚪ Not in Catalogue + 🟡 Similar Brand Found
//   - no_match:       ⚪ Not in Catalogue + ⚪ No catalogue match found
//   - lookup_unavailable: ⚪ Catalogue Unavailable
//   - name_missing:       🟡 Name Unreadable
//
// NOTE: Wording is deliberate: "Not in Catalogue" never claims the medicine doesn't exist.
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class BadgeTag {
  final String label;
  final Color textColor;
  final Color background;

  const BadgeTag(this.label, this.textColor, this.background);
}

class VerificationBadge extends StatelessWidget {
  final String status;
  final String? reason;

  const VerificationBadge({super.key, required this.status, this.reason});

  /// Returns clean, professional tag badges for a given status and reason.
  static List<BadgeTag> tagsFor(String status, String? reason) {
    if (status == 'matched') {
      return const [BadgeTag('Name matched in catalogue', green, mint)];
    }
    if (status == 'possible_match' || reason == 'similar_names_found') {
      return const [
        BadgeTag('Not in Catalogue', muted, Color(0xFFF3F4F6)),
        BadgeTag('Similar Brand Found', danger, mint),
      ];
    }
    if (reason == 'lookup_unavailable') {
      return const [
        BadgeTag('Catalogue Unavailable', muted, Color(0xFFF3F4F6)),
      ];
    }
    if (reason == 'name_missing') {
      return const [
        BadgeTag('Name Unreadable', danger, mint),
      ];
    }
    // no_match / unlisted medicine
    return const [
      BadgeTag('Not in Catalogue', muted, Color(0xFFF3F4F6)),
      BadgeTag('No catalogue match found', muted, Color(0xFFF3F4F6)),
    ];
  }

  /// Legacy helper returning primary label, text colour, and background.
  static (String, Color, Color) styleFor(String status, String? reason) {
    final tags = tagsFor(status, reason);
    final primary = tags.first;
    return (primary.label, primary.textColor, primary.background);
  }

  @override
  Widget build(BuildContext context) {
    final tags = tagsFor(status, reason);

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final tag in tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tag.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              tag.label,
              style: TextStyle(
                color: tag.textColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
