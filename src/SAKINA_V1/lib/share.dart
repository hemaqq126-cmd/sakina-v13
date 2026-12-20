import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

/// Where a friend can get the app. This is the release page, so the link keeps
/// working for every version after this one.
const String appDownloadLink =
    'https://github.com/hemaqq126-cmd/sakina-v13/releases/latest';

/// Short, in his own voice: what it is, that it costs nothing, and the link.
const String appShareMessage = 'سبحة — تسبيح وأذكار ومصحف كامل، '
    'بيشتغل من غير نت ولا إعلانات.\n'
    'نزّلها من هنا:\n'
    '$appDownloadLink';

/// Opens the phone's own share sheet, so he can send it to a friend on
/// WhatsApp, Telegram, or anywhere else he already talks to them.
Future<void> shareSakina(BuildContext context) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: appShareMessage, subject: 'سبحة — سكينة'),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF17352B),
        content: Text('المشاركة مش متاحة على الجهاز ده',
            textAlign: TextAlign.right,
            style: TextStyle(color: Color(0xFFF3EEDF))),
      ),
    );
  }
}
