import 'package:flutter/material.dart';

import 'main.dart' show paperAlt;
import 'package:share_plus/share_plus.dart';

import 'ayat_data.dart';

/// Where a friend can get the app. The landing page, not the GitHub release
/// page: a release link previews as GitHub chrome (and a "create an account"
/// line) inside WhatsApp, which is not the first impression of a Quran app.
const String appDownloadLink =
    'https://hemaqq126-cmd.github.io/sakina-v13/';

/// Short, in his own voice: what it is, that it costs nothing, and the link.
const String appShareMessage = 'ذكر — تسبيح وأذكار ومصحف كامل، '
    'بيشتغل من غير نت ولا إعلانات.\n'
    'نزّلها من هنا:\n'
    '$appDownloadLink';

/// Opens the phone's own share sheet, so he can send it to a friend on
/// WhatsApp, Telegram, or anywhere else he already talks to them.
Future<void> shareSakina(BuildContext context) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: appShareMessage, subject: 'ذكر — تسبيح وأذكار ومصحف كامل'),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: const Color(0xFF14261C),
        content: Text('المشاركة مش متاحة على الجهاز ده',
            textAlign: TextAlign.right,
            style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

/// Shares one ayah as text: the words exactly as the bundled mushaf has them,
/// with the reference under them. Nothing is added to the Quran text itself.
Future<void> shareAyah(Ayah ayah) async {
  final text = '${ayah.text}\n\n${ayah.reference}';
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: ayah.reference),
    );
  } catch (_) {
    // no share sheet on this device: the caller's screen stays as it was
  }
}
