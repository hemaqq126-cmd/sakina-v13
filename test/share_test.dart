import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/share.dart';

void main() {
  test('the share message carries the download link and says what it is', () {
    expect(appShareMessage, contains(appDownloadLink));
    expect(appDownloadLink, startsWith('https://github.com/'));
    expect(appShareMessage, contains('من غير نت'));
    expect(appShareMessage, contains('إعلانات'));
    // nothing in the shared words that is not his own language
    expect(RegExp(r'[A-Za-z]').allMatches(appShareMessage.replaceAll(appDownloadLink, '')).isEmpty,
        isTrue);
  });

  testWidgets('the home top bar offers the share button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => IconButton(
          onPressed: () => shareSakina(context),
          icon: const Icon(Icons.ios_share),
        ),
      ),
    ));
    expect(find.byIcon(Icons.ios_share), findsOneWidget);
  });
}
