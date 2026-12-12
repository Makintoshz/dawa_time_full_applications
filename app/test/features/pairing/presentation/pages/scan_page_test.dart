import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/pairing/domain/entities/claim_intent.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:app/src/features/pairing/domain/usecases/claim_pairing_code.dart';
import 'package:app/src/features/pairing/presentation/bloc/claim_bloc.dart';
import 'package:app/src/features/pairing/presentation/pages/scan_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

Widget Function(BuildContext, ValueChanged<String>, VoidCallback) fakeScanner(
  String raw,
) {
  return (context, onCode, onCameraDenied) => Column(
    children: [
      TextButton(
        key: const Key('fake_scan'),
        onPressed: () => onCode(raw),
        child: const SizedBox.shrink(),
      ),
      TextButton(
        key: const Key('fake_deny'),
        onPressed: onCameraDenied,
        child: const SizedBox.shrink(),
      ),
    ],
  );
}

void main() {
  late MockInspectPairingCode inspect;
  late MockClaimPairingCode claim;
  late MockGetLinkedParents getLinkedParents;
  late MockAppSettingsOpener opener;

  final code = 'c' * 43;
  final qr = 'dawatime:pair:$code';

  setUpAll(registerFallbacks);

  setUp(() {
    inspect = MockInspectPairingCode();
    claim = MockClaimPairingCode();
    getLinkedParents = MockGetLinkedParents();
    opener = MockAppSettingsOpener();
    when(() => opener.open()).thenAnswer((_) async {});
  });

  ScanPage page({String? raw}) => ScanPage(
    bloc: ClaimBloc(
      inspect: inspect,
      claim: claim,
      getLinkedParents: getLinkedParents,
    ),
    scanner: fakeScanner(raw ?? qr),
    settingsOpener: opener,
  );

  Future<void> scan(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('fake_scan')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'camera denied: one-sentence reason and a button to the settings',
    (tester) async {
      await tester.pumpWidget(wrapWithApp(page()));
      await tester.tap(find.byKey(const Key('fake_deny')));
      await tester.pumpAndSettle();

      expect(
        find.text('نحتاج الكاميرا عشان نمسح الكود من جهاز الوالد.'),
        findsOneWidget,
      );
      await tester.tap(find.text('افتح الإعدادات'));
      verify(() => opener.open()).called(1);
    },
  );

  testWidgets('type the number: «ربط» waits for 8 digits, then inspects them', (
    tester,
  ) async {
    when(() => inspect('04827316')).thenAnswer((_) async => const Ok(false));
    when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
    await tester.pumpWidget(wrapWithApp(page()));

    await tester.tap(find.text('اكتب الرقم بدل التصوير'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('scan_type_code_field')),
      '0482',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('scan_type_code_submit')))
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.byKey(const Key('scan_type_code_field')),
      '04827316',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('scan_type_code_submit')));
    await tester.pumpAndSettle();

    verify(() => inspect('04827316')).called(1);
    expect(find.text('والد جديد'), findsOneWidget);
  });

  testWidgets('camera denied: the number can still be typed', (tester) async {
    await tester.pumpWidget(wrapWithApp(page()));
    await tester.tap(find.byKey(const Key('fake_deny')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('scan_type_code')), findsOneWidget);
  });

  testWidgets(
    'a foreign QR shows not-our-code and keeps scanning, no API call',
    (tester) async {
      await tester.pumpWidget(wrapWithApp(page(raw: 'https://example.com')));
      await scan(tester);

      expect(find.text('هذا الكود مو من وقت الدواء.'), findsOneWidget);
      expect(find.byKey(const Key('fake_scan')), findsOneWidget);
      verifyNever(() => inspect(any()));
    },
  );

  testWidgets('unattached with no linked parents: «والد جديد» only', (
    tester,
  ) async {
    when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
    when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
    await tester.pumpWidget(wrapWithApp(page()));
    await scan(tester);

    expect(find.text('لمين هذا الجهاز؟'), findsOneWidget);
    expect(find.text('والد جديد'), findsOneWidget);
    expect(find.textContaining('جهاز جديد لـ'), findsNothing);
  });

  testWidgets(
    'unattached with two linked parents: two enabled «جهاز جديد لـ …»',
    (tester) async {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA, tParentB]));
      await tester.pumpWidget(wrapWithApp(page()));
      await scan(tester);

      expect(find.text('والد جديد'), findsOneWidget);
      for (final parent in [tParentA, tParentB]) {
        final button = tester.widget<OutlinedButton>(
          find.byKey(Key('claim_replace_${parent.id}')),
        );
        expect(button.onPressed, isNotNull);
        expect(find.text('جهاز جديد لـ ${parent.displayName}'), findsOneWidget);
      }
    },
  );

  testWidgets(
    '«جهاز جديد لـ الوالدة» claims replace_device with her id and pops with her',
    (tester) async {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA, tParentB]));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
      ParentProfileSummary? result;
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => TextButton(
              key: const Key('open_scan'),
              onPressed: () async => result = await Navigator.of(context)
                  .push<ParentProfileSummary>(
                    MaterialPageRoute(builder: (_) => page()),
                  ),
              child: const SizedBox.square(dimension: 48),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open_scan')));
      await tester.pumpAndSettle();
      await scan(tester);

      await tester.tap(find.text('جهاز جديد لـ الوالدة'));
      await tester.pumpAndSettle();

      verify(
        () => claim(
          ClaimParams(
            code: code,
            intent: ClaimIntent.replaceDevice,
            parentProfileId: tParentA.id,
          ),
        ),
      ).called(1);
      expect(find.byType(ScanPage), findsNothing);
      expect(result, tParentA);
    },
  );

  testWidgets('a refused replace (404) shows the neutral retry message', (
    tester,
  ) async {
    when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
    when(() => getLinkedParents(any()))
        .thenAnswer((_) async => const Ok([tParentA]));
    when(() => claim(any()))
        .thenAnswer((_) async => const Err(NotFoundFailure()));
    await tester.pumpWidget(wrapWithApp(page()));
    await scan(tester);
    await tester.tap(find.byKey(Key('claim_replace_${tParentA.id}')));
    await tester.pumpAndSettle();

    expect(
      find.text('ما قدرنا نكمل الربط. تأكد من الاتصال وحاول مرة ثانية.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'name rule: empty and 51 characters are blocked without an API call',
    (tester) async {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
      await tester.pumpWidget(wrapWithApp(page()));
      await scan(tester);
      await tester.tap(find.text('والد جديد'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('parent_name_save')));
      await tester.pumpAndSettle();
      expect(find.text('اكتب الاسم'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('parent_name_field')),
        'ب' * 51,
      );
      await tester.tap(find.byKey(const Key('parent_name_save')));
      await tester.pumpAndSettle();
      expect(find.text('الاسم أطول من ٥٠ حرف'), findsOneWidget);

      verifyNever(() => claim(any()));
    },
  );

  testWidgets('expired code: the message, then retry returns to scanning', (
    tester,
  ) async {
    when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
    when(() => claim(any()))
        .thenAnswer((_) async => const Err(PairingCodeInvalidFailure()));
    await tester.pumpWidget(wrapWithApp(page()));
    await scan(tester);

    expect(
      find.text('الكود انتهى. اطلب من جهاز الوالد كود جديد.'),
      findsOneWidget,
    );
    await tester.tap(find.text('حاول مرة ثانية'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fake_scan')), findsOneWidget);
  });

  testWidgets('network failure: the neutral retry message', (tester) async {
    when(() => inspect(code))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await tester.pumpWidget(wrapWithApp(page()));
    await scan(tester);

    expect(
      find.text('ما قدرنا نكمل الربط. تأكد من الاتصال وحاول مرة ثانية.'),
      findsOneWidget,
    );
  });

  testWidgets('a successful claim pops with the linked parent', (tester) async {
    when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
    when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    ParentProfileSummary? result;
    await tester.pumpWidget(
      wrapWithApp(
        Builder(
          builder: (context) => TextButton(
            key: const Key('open_scan'),
            onPressed: () async => result = await Navigator.of(context)
                .push<ParentProfileSummary>(
                  MaterialPageRoute(builder: (_) => page()),
                ),
            child: const SizedBox.square(dimension: 48),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_scan')));
    await tester.pumpAndSettle();
    await scan(tester);

    expect(find.byType(ScanPage), findsNothing);
    expect(result, tParentA);
  });
}
