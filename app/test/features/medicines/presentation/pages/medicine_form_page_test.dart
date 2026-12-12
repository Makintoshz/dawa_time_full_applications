import 'dart:async';
import 'dart:typed_data';

import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:app/src/core/widgets/pill_placeholder.dart';
import 'package:app/src/features/medicines/domain/services/photo_picker.dart';
import 'package:app/src/features/medicines/presentation/bloc/medicine_form_bloc.dart';
import 'package:app/src/features/medicines/presentation/models/medicine_form_result.dart';
import 'package:app/src/features/medicines/presentation/pages/medicine_form_page.dart';
import 'package:app/src/features/medicines/presentation/widgets/medicine_photo_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

void main() {
  late MockSaveMedicine save;
  late MockUploadMedicinePhoto upload;
  late MockSetMedicinePaused setPaused;
  late MockDeleteMedicine delete;
  late FakeConnectivitySource connectivity;
  late MockPhotoPicker picker;
  late MockAppSettingsOpener opener;
  late List<TimeOfDay?> nextTimes;
  late CalendarDate? nextDate;
  MedicinePhotoLoader? photoLoader;

  setUpAll(registerFallbacks);

  setUp(() {
    save = MockSaveMedicine();
    upload = MockUploadMedicinePhoto();
    setPaused = MockSetMedicinePaused();
    delete = MockDeleteMedicine();
    connectivity = FakeConnectivitySource();
    picker = MockPhotoPicker();
    opener = MockAppSettingsOpener();
    nextTimes = [];
    nextDate = null;
    photoLoader = null;
  });

  MedicineFormPage page({Medicine? initial}) => MedicineFormPage(
    profileId: tParentA.id,
    initial: initial,
    bloc: MedicineFormBloc(
      save: save,
      uploadPhoto: upload,
      setPaused: setPaused,
      delete: delete,
      connectivity: connectivity,
      profileId: tParentA.id,
      today: tToday,
      initial: initial,
    ),
    connectivity: connectivity,
    pickTime: (_) async => nextTimes.isEmpty ? null : nextTimes.removeAt(0),
    pickDate: (_, _) async => nextDate,
    photoPicker: picker,
    settingsOpener: opener,
    photoLoader: photoLoader,
  );

  Future<void> pump(WidgetTester tester, {Medicine? initial}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrapWithApp(page(initial: initial)));
  }

  Future<void> addTime(WidgetTester tester, TimeOfDay time) async {
    nextTimes.add(time);
    await tester.tap(find.byKey(const Key('medicine_add_time')));
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('medicine_save')));
    await tester.tap(find.byKey(const Key('medicine_save')));
    await tester.pumpAndSettle();
  }

  testWidgets('new form: title, start today and food «غير مهم»', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('دواء جديد'), findsOneWidget);
    final segmented = tester.widget<SegmentedButton<FoodRelation>>(
      find.byKey(const Key('medicine_food_relation')),
    );
    expect(segmented.selected, {FoodRelation.any});
    expect(find.text('غير مهم'), findsOneWidget);
    final context = tester.element(
      find.byKey(const Key('medicine_start_date')),
    );
    expect(
      find.text(
        MaterialLocalizations.of(context).formatMediumDate(tToday.toDateTime()),
      ),
      findsOneWidget,
    );
  });

  testWidgets('empty form: a message on each field and no API call', (
    tester,
  ) async {
    await pump(tester);

    await tapSave(tester);

    expect(find.text('هذا الحقل مطلوب'), findsNWidgets(2));
    expect(find.text('أضف وقت واحد على الأقل'), findsOneWidget);
    verifyNever(() => save(any()));
  });

  testWidgets(
    '101-char dose, the same time twice, end before start: one message each',
    (tester) async {
      await pump(tester);
      await tester.enterText(
        find.byKey(const Key('medicine_name')),
        'دواء الضغط',
      );
      await tester.enterText(find.byKey(const Key('medicine_dose')), 'x' * 101);
      await addTime(tester, const TimeOfDay(hour: 8, minute: 0));
      await addTime(tester, const TimeOfDay(hour: 8, minute: 0));
      nextDate = const CalendarDate(2026, 12, 1);
      await tester.ensureVisible(find.byKey(const Key('medicine_end_date')));
      await tester.tap(find.byKey(const Key('medicine_end_date')));
      await tester.pumpAndSettle();

      await tapSave(tester);

      expect(find.text('أطول من ١٠٠ حرف'), findsOneWidget);
      expect(find.text('هذا الوقت مكرر'), findsOneWidget);
      expect(find.text('تاريخ النهاية قبل البداية'), findsOneWidget);
      verifyNever(() => save(any()));
    },
  );

  testWidgets('a 13th time is refused with «الحد ١٢ وقت»', (tester) async {
    await pump(tester);
    await tester.enterText(find.byKey(const Key('medicine_name')), 'دواء');
    await tester.enterText(find.byKey(const Key('medicine_dose')), 'حبة');
    for (var hour = 0; hour < 13; hour++) {
      await addTime(tester, TimeOfDay(hour: hour, minute: 0));
    }

    await tapSave(tester);

    expect(find.text('الحد ١٢ وقت'), findsOneWidget);
    verifyNever(() => save(any()));
  });

  testWidgets('a time chip can be removed', (tester) async {
    await pump(tester);
    await addTime(tester, const TimeOfDay(hour: 8, minute: 0));
    expect(find.byKey(const Key('medicine_time_0')), findsOneWidget);

    await tester.tap(find.byTooltip('حذف الوقت'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('medicine_time_0')), findsNothing);
  });

  testWidgets(
    'a failed save keeps every value and shows the neutral retry message',
    (tester) async {
      when(() => save(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      await pump(tester);
      await tester.enterText(
        find.byKey(const Key('medicine_name')),
        'دواء الضغط',
      );
      await tester.enterText(
        find.byKey(const Key('medicine_dose')),
        'حبة واحدة',
      );
      await addTime(tester, const TimeOfDay(hour: 20, minute: 0));
      await addTime(tester, const TimeOfDay(hour: 8, minute: 0));

      await tapSave(tester);

      expect(
        find.text('ما قدرنا نحفظ الدواء. تأكد من الاتصال وحاول مرة ثانية.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextFormField, 'دواء الضغط'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'حبة واحدة'), findsOneWidget);
      expect(find.byKey(const Key('medicine_time_1')), findsOneWidget);
      final sent =
          verify(() => save(captureAny())).captured.single as MedicineDraft;
      expect(sent.doseTimes, ['08:00', '20:00']);
      expect(sent.isNew, isTrue);
    },
  );

  testWidgets('a successful save pops with the stored medicine', (
    tester,
  ) async {
    when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
    MedicineFormResult? popped;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapWithApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => popped = await Navigator.of(context)
                .push<MedicineFormResult>(
                  MaterialPageRoute(builder: (_) => page(initial: tMedicine)),
                ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل الدواء'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'دواء الضغط'), findsOneWidget);

    await tapSave(tester);

    expect(find.byType(MedicineFormPage), findsNothing);
    expect(popped, const MedicineFormSaved(tMedicine));
    final sent =
        verify(() => save(captureAny())).captured.single as MedicineDraft;
    expect(sent.id, tMedicine.id);
  });

  group('photo', () {
    final png = Uint8List.fromList(
      img.encodePng(img.Image(width: 4, height: 4)),
    );

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('medicine_photo_field')));
      await tester.pumpAndSettle();
    }

    Future<void> fillValid(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const Key('medicine_name')),
        'دواء الضغط',
      );
      await tester.enterText(
        find.byKey(const Key('medicine_dose')),
        'حبة واحدة',
      );
      await addTime(tester, const TimeOfDay(hour: 8, minute: 0));
    }

    testWidgets(
      'a new form shows the placeholder and «إضافة صورة»; a tap offers camera and gallery',
      (tester) async {
        await pump(tester);

        expect(find.text('صورة علبة الدواء'), findsOneWidget);
        expect(find.text('إضافة صورة'), findsOneWidget);
        expect(find.byType(PillPlaceholder), findsOneWidget);

        await openSheet(tester);

        expect(find.text('تصوير'), findsOneWidget);
        expect(find.text('من المعرض'), findsOneWidget);
      },
    );

    testWidgets('closing the sheet picks nothing', (tester) async {
      await pump(tester);
      await openSheet(tester);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      verifyNever(() => picker.pick(any()));
      expect(find.text('إضافة صورة'), findsOneWidget);
    });

    testWidgets('a picked photo shows in the field with «تغيير الصورة»', (
      tester,
    ) async {
      when(() => picker.pick(PhotoSource.gallery))
          .thenAnswer((_) async => PhotoPicked(png));
      await pump(tester);
      await openSheet(tester);

      await tester.tap(find.text('من المعرض'));
      await tester.pumpAndSettle();

      verify(() => picker.pick(PhotoSource.gallery)).called(1);
      expect(find.byKey(const Key('medicine_photo_image')), findsOneWidget);
      expect(find.text('تغيير الصورة'), findsOneWidget);
      final image = tester.widget<Image>(
        find.byKey(const Key('medicine_photo_image')),
      );
      expect((image.image as MemoryImage).bytes, same(png));
    });

    testWidgets('a cancelled camera changes nothing', (tester) async {
      when(() => picker.pick(PhotoSource.camera))
          .thenAnswer((_) async => const PhotoPickCancelled());
      await pump(tester);
      await openSheet(tester);

      await tester.tap(find.text('تصوير'));
      await tester.pumpAndSettle();

      expect(find.byType(PillPlaceholder), findsOneWidget);
      expect(find.byKey(const Key('photo_camera_denied_reason')), findsNothing);
    });

    testWidgets(
      'camera denied: one-sentence reason and «افتح الإعدادات» opens the settings',
      (tester) async {
        when(() => picker.pick(PhotoSource.camera))
            .thenAnswer((_) async => const PhotoCameraDenied());
        when(() => opener.open()).thenAnswer((_) async {});
        await pump(tester);
        await openSheet(tester);

        await tester.tap(find.text('تصوير'));
        await tester.pumpAndSettle();

        expect(
          find.text('نحتاج الكاميرا عشان تصوّر علبة الدواء.'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'افتح الإعدادات'));
        verify(() => opener.open()).called(1);
      },
    );

    testWidgets('an unreadable photo shows the message and sets no photo', (
      tester,
    ) async {
      when(() => picker.pick(PhotoSource.gallery))
          .thenAnswer((_) async => const PhotoUnreadable());
      await pump(tester);
      await openSheet(tester);

      await tester.tap(find.text('من المعرض'));
      await tester.pumpAndSettle();

      expect(
        find.text('ما قدرنا نقرأ الصورة. جرّب صورة ثانية.'),
        findsOneWidget,
      );
      expect(find.byType(PillPlaceholder), findsOneWidget);
    });

    testWidgets(
      'the edit form shows the stored photo; a failed fetch shows the placeholder',
      (tester) async {
        final loads = <(String, String)>[];
        photoLoader = (medicineId, photoId) async {
          loads.add((medicineId, photoId));
          return Ok(png);
        };
        await pump(tester, initial: tMedicineWithPhoto);
        await tester.pumpAndSettle();

        expect(loads, [(tMedicineWithPhoto.id, tPhotoId)]);
        expect(find.byKey(const Key('medicine_photo_image')), findsOneWidget);
        expect(find.text('تغيير الصورة'), findsOneWidget);

        photoLoader = (_, _) async => const Err(NetworkFailure());
        await tester.pumpWidget(const SizedBox());
        await pump(tester, initial: tMedicineWithPhoto);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('medicine_photo_image')), findsNothing);
        expect(find.byType(PillPlaceholder), findsOneWidget);
      },
    );

    testWidgets(
      'upload fails after the save: neutral message with retry; back pops with the saved medicine',
      (tester) async {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));
        when(() => picker.pick(PhotoSource.camera))
            .thenAnswer((_) async => PhotoPicked(png));
        MedicineFormResult? popped;
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          wrapWithApp(
            Builder(
              builder: (context) => TextButton(
                onPressed: () async => popped = await Navigator.of(context)
                    .push<MedicineFormResult>(
                      MaterialPageRoute(builder: (_) => page()),
                    ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await fillValid(tester);
        await openSheet(tester);
        await tester.tap(find.text('تصوير'));
        await tester.pumpAndSettle();

        await tapSave(tester);

        expect(find.byType(MedicineFormPage), findsOneWidget);
        expect(
          find.text('انحفظ الدواء، بس ما قدرنا نرفع الصورة. حاول مرة ثانية.'),
          findsOneWidget,
        );
        final message = tester.widget<Text>(
          find.byKey(const Key('medicine_photo_upload_failed')),
        );
        expect(message.style?.color, isNot(const Color(0xFFB42318)));
        expect(find.text('تعديل الدواء'), findsNothing);

        await tester.tap(find.byKey(const Key('medicine_photo_retry')));
        await tester.pumpAndSettle();
        verify(() => save(any())).called(1);
        verify(() => upload(any())).called(2);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        expect(find.byType(MedicineFormPage), findsNothing);
        expect(popped, const MedicineFormSaved(tMedicine));
      },
    );

    testWidgets(
      'leaving during the upload pops the form once; the finished upload never closes the page beneath',
      (tester) async {
        final uploaded = Completer<Result<Medicine>>();
        photoLoader = (_, _) async => const Err(NetworkFailure());
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any())).thenAnswer((_) => uploaded.future);
        when(() => picker.pick(PhotoSource.camera))
            .thenAnswer((_) async => PhotoPicked(png));
        MedicineFormResult? popped;
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          wrapWithApp(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) => Scaffold(
                      body: TextButton(
                        onPressed: () async =>
                            popped = await Navigator.of(context)
                                .push<MedicineFormResult>(
                                  MaterialPageRoute(builder: (_) => page()),
                                ),
                        child: const Text('open form'),
                      ),
                    ),
                  ),
                ),
                child: const Text('open detail'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open detail'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('open form'));
        await tester.pumpAndSettle();
        await fillValid(tester);
        await openSheet(tester);
        await tester.tap(find.text('تصوير'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('medicine_save')));
        await tester.tap(find.byKey(const Key('medicine_save')));
        await tester.pump();
        verify(() => upload(any())).called(1);

        await tester.tap(find.byType(BackButton));
        await tester.pump();
        uploaded.complete(const Ok(tMedicineWithPhoto));
        await tester.pumpAndSettle();

        expect(popped, const MedicineFormSaved(tMedicine));
        expect(find.byType(MedicineFormPage), findsNothing);
        expect(find.text('open form'), findsOneWidget);
      },
    );

    testWidgets('a successful retry pops with the medicine and its photo', (
      tester,
    ) async {
      when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
      var uploads = 0;
      when(() => upload(any())).thenAnswer(
        (_) async => uploads++ == 0
            ? const Err<Medicine>(NetworkFailure())
            : const Ok(tMedicineWithPhoto),
      );
      when(() => picker.pick(PhotoSource.gallery))
          .thenAnswer((_) async => PhotoPicked(png));
      MedicineFormResult? popped;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => popped = await Navigator.of(context)
                  .push<MedicineFormResult>(
                    MaterialPageRoute(builder: (_) => page()),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await fillValid(tester);
      await openSheet(tester);
      await tester.tap(find.text('من المعرض'));
      await tester.pumpAndSettle();
      await tapSave(tester);

      await tester.tap(find.byKey(const Key('medicine_photo_retry')));
      await tester.pumpAndSettle();

      expect(popped, const MedicineFormSaved(tMedicineWithPhoto));
    });
  });

  group('menu, offline, lost link', () {
    const paused = Medicine(
      id: '01JMEDICINE1',
      profileId: '01JPROFILEA',
      name: 'دواء الضغط',
      dose: 'حبة واحدة',
      foodRelation: FoodRelation.any,
      startDate: tToday,
      doseTimes: ['08:00', '20:00'],
      paused: true,
    );

    Future<void> open(
      WidgetTester tester,
      Medicine initial,
      List<MedicineFormResult?> results,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await Navigator.of(context).push<MedicineFormResult>(
                  MaterialPageRoute(builder: (_) => page(initial: initial)),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('medicine_menu')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'edit form of an active medicine: «إيقاف مؤقت» and «احذف الدواء»; new form: no menu',
      (tester) async {
        await pump(tester, initial: tMedicine);
        await openMenu(tester);
        expect(find.text('إيقاف مؤقت'), findsOneWidget);
        expect(find.text('احذف الدواء'), findsOneWidget);
        expect(find.text('استئناف'), findsNothing);

        await pump(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('medicine_menu')), findsNothing);
      },
    );

    testWidgets('edit form of a paused medicine offers «استئناف»', (
      tester,
    ) async {
      await pump(tester, initial: paused);
      await openMenu(tester);
      expect(find.text('استئناف'), findsOneWidget);
      expect(find.text('إيقاف مؤقت'), findsNothing);
    });

    testWidgets(
      'pause online: one call, the form pops with the paused medicine',
      (tester) async {
        when(() => setPaused(any())).thenAnswer((_) async => const Ok(paused));
        final results = <MedicineFormResult?>[];
        await open(tester, tMedicine, results);

        await openMenu(tester);
        await tester.tap(find.byKey(const Key('medicine_pause_toggle')));
        await tester.pumpAndSettle();

        expect(find.byType(MedicineFormPage), findsNothing);
        expect(results, [const MedicineFormSaved(paused)]);
        verify(() => setPaused((medicineId: tMedicine.id, paused: true)))
            .called(1);
      },
    );

    testWidgets('a failed pause keeps the form with the neutral message', (
      tester,
    ) async {
      when(() => setPaused(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      await pump(tester, initial: tMedicine);

      await openMenu(tester);
      await tester.tap(find.byKey(const Key('medicine_pause_toggle')));
      await tester.pumpAndSettle();

      expect(find.byType(MedicineFormPage), findsOneWidget);
      final message = tester.widget<Text>(
        find.byKey(const Key('medicine_action_failed')),
      );
      expect(message.data, 'ما قدرنا نكمل. تأكد من الاتصال وحاول مرة ثانية.');
      expect(message.style?.color, AppColors.inkPrimary);
    });

    testWidgets(
      'delete: red confirm naming the action; cancel calls nothing; confirm deletes and pops',
      (tester) async {
        when(() => delete(any())).thenAnswer((_) async => const Ok(null));
        final results = <MedicineFormResult?>[];
        await open(tester, tMedicine, results);

        await openMenu(tester);
        await tester.tap(find.byKey(const Key('medicine_delete')));
        await tester.pumpAndSettle();
        expect(find.byType(DeleteMedicineDialog), findsOneWidget);
        expect(find.text('تحذف دواء الضغط؟'), findsOneWidget);
        final confirm = tester.widget<FilledButton>(
          find.byKey(const Key('delete_medicine_confirm')),
        );
        expect(confirm.style?.backgroundColor?.resolve({}), AppColors.danger);
        expect(
          find.descendant(
            of: find.byKey(const Key('delete_medicine_confirm')),
            matching: find.text('احذف الدواء'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('delete_medicine_cancel')));
        await tester.pumpAndSettle();
        expect(find.byType(DeleteMedicineDialog), findsNothing);
        verifyNever(() => delete(any()));

        await openMenu(tester);
        await tester.tap(find.byKey(const Key('medicine_delete')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('delete_medicine_confirm')));
        await tester.pumpAndSettle();

        verify(() => delete(tMedicine.id)).called(1);
        expect(find.byType(MedicineFormPage), findsNothing);
        expect(results, [const MedicineFormDeleted()]);
      },
    );

    testWidgets(
      'offline: banner on top, save, pause, delete and retry blocked with zero calls; back online saves',
      (tester) async {
        connectivity.online = false;
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        final results = <MedicineFormResult?>[];
        await open(tester, tMedicine, results);

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(find.text('ما فيه اتصال'), findsOneWidget);

        await tapSave(tester);
        expect(
          find.text('ما فيه اتصال. الحفظ والتعديل يحتاجون إنترنت.'),
          findsOneWidget,
        );

        await openMenu(tester);
        await tester.tap(find.byKey(const Key('medicine_pause_toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('medicine_offline_blocked')),
          findsOneWidget,
        );

        await openMenu(tester);
        await tester.tap(find.byKey(const Key('medicine_delete')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('delete_medicine_confirm')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('medicine_offline_blocked')),
          findsOneWidget,
        );

        verifyNever(() => save(any()));
        verifyNever(() => setPaused(any()));
        verifyNever(() => delete(any()));
        expect(find.byType(MedicineFormPage), findsOneWidget);

        connectivity.set(true);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_banner')), findsNothing);
        await tapSave(tester);
        verify(() => save(any())).called(1);
        expect(results, [const MedicineFormSaved(tMedicine)]);
      },
    );

    testWidgets('a 404 from pause pops with link lost', (tester) async {
      when(() => setPaused(any()))
          .thenAnswer((_) async => const Err(NotFoundFailure()));
      final results = <MedicineFormResult?>[];
      await open(tester, tMedicine, results);

      await openMenu(tester);
      await tester.tap(find.byKey(const Key('medicine_pause_toggle')));
      await tester.pumpAndSettle();

      expect(find.byType(MedicineFormPage), findsNothing);
      expect(results, [const MedicineFormLinkLost()]);
    });
  });
}
