import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lecture_lens/models/lecture.dart';
import 'package:lecture_lens/screens/flashcards_screen.dart';
import 'package:lecture_lens/screens/home_screen.dart';
import 'package:lecture_lens/screens/lecture_detail_screen.dart';
import 'package:lecture_lens/screens/onboarding_screen.dart';
import 'package:lecture_lens/screens/record_screen.dart';
import 'package:lecture_lens/screens/settings_screen.dart';
import 'package:lecture_lens/services/database_helper.dart';
import 'package:lecture_lens/widgets/animated_pressable.dart';
import 'package:lecture_lens/widgets/pulsing_record_button.dart';
import 'package:lecture_lens/widgets/skeleton_loader.dart';
import 'package:lecture_lens/widgets/waveform_bars.dart';
import 'package:material_ui/material_ui.dart';

import 'test_setup.dart';

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(
      () async => await Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(setupTestDb);
  // Open the database here, in real time: inside a testWidgets body the
  // fake-async zone can stall the path_provider method-channel call that
  // resolves the database path. With the database already open, the
  // screens' queries complete with ordinary pumps.
  setUpAll(() async {
    await DatabaseHelper.instance.database;
  });

  testWidgets('onboarding explains the flow and advances pages',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );

    expect(find.text('Record the lecture'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Read it back, add your notes'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(
      find.text('Summarise with your own Gemini key'),
      findsOneWidget,
    );
    expect(find.text('Start recording'), findsOneWidget);
  });

  testWidgets('home screen starts empty with a record call to action',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen()),
    );
    // The lecture list loads from a real SQLite database; let that I/O
    // finish in real time, then rebuild.
    await _waitFor(tester, find.text('No lectures yet'));

    expect(find.text('LectureLens'), findsOneWidget);
    expect(find.text('No lectures yet'), findsOneWidget);
    expect(find.text('Record lecture'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
  });

  testWidgets('home screen renders lecture cards, search, and filter pills',
      (tester) async {
    final db = DatabaseHelper.instance;
    late int id1;
    late int id2;
    await tester.runAsync(() async {
      id1 = await db.insertLecture(
        Lecture(
          title: 'DBMS — Normalization',
          createdAt: DateTime(2026, 12, 10, 10, 0),
          durationSeconds: 180,
          audioPath: '',
          transcript: 'Third normal form removes transitive dependencies.',
          summary: 'Normalization overview.',
          keyPoints: const ['1NF', '2NF', '3NF'],
        ),
      );
      await db.replaceFlashcards(id1, [
        Flashcard(
          lectureId: id1,
          question: 'What is 3NF?',
          answer: 'No transitive deps.',
        ),
      ]);
      id2 = await db.insertLecture(
        Lecture(
          title: 'Linear Algebra — Eigenvalues',
          createdAt: DateTime(2026, 12, 9, 9, 0),
          durationSeconds: 120,
          audioPath: '',
          transcript: 'Characteristic polynomial determines eigenvalues.',
        ),
      );
    });

    try {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await _waitFor(tester, find.text('Recent Lectures'));

      expect(find.text('Recent Lectures'), findsOneWidget);
      expect(find.text('2 recordings'), findsOneWidget);
      expect(find.text('DBMS — Normalization'), findsOneWidget);
      expect(find.text('Linear Algebra — Eigenvalues'), findsOneWidget);
      expect(find.text('1 flashcard'), findsOneWidget);
      expect(find.text('0 flashcards'), findsOneWidget);

      await tester.tap(find.text('With Summary'));
      await tester.pumpAndSettle();
      expect(find.text('DBMS — Normalization'), findsOneWidget);
      expect(find.text('Linear Algebra — Eigenvalues'), findsNothing);
      expect(find.text('1 recording'), findsOneWidget);

      await tester.tap(find.text('All Lectures'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Eigenvalues');
      await _waitFor(tester, find.text('1 recording'));
      expect(find.text('Linear Algebra — Eigenvalues'), findsOneWidget);
      expect(find.text('DBMS — Normalization'), findsNothing);
    } finally {
      await tester.runAsync(() async {
        final l1 = await db.getLecture(id1);
        final l2 = await db.getLecture(id2);
        if (l1 != null) await db.deleteLecture(l1);
        if (l2 != null) await db.deleteLecture(l2);
      });
    }
  });

  testWidgets('record screen shows title field and transcript toggle',
      (tester) async {
    const permChannel =
        MethodChannel('flutter.baseflow.com/permissions/methods');
    const recordChannel = MethodChannel('com.llfbandit.record/messages');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(permChannel, (call) async {
      if (call.method == 'requestPermissions') {
        return <int, int>{7: 0}; // microphone denied
      }
      if (call.method == 'checkPermissionStatus') {
        return 0;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(recordChannel, (call) async => null);

    try {
      await tester.pumpWidget(const MaterialApp(home: RecordScreen()));
      await _waitFor(tester, find.text('Not recording'));
      // Let the permission snackbar dismiss so bottom controls are unobstructed.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(find.text('Lecture title'), findsOneWidget);
      expect(find.text('Live transcript'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
      expect(find.text('Stop & save lecture'), findsOneWidget);

      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      expect(find.text('Live transcript'), findsNothing);
      expect(find.text('Transcript'), findsOneWidget);

      await tester.tap(find.text('Transcript'));
      await tester.pumpAndSettle();
      expect(find.text('Live transcript'), findsOneWidget);
    } finally {
      messenger.setMockMethodCallHandler(permChannel, null);
      messenger.setMockMethodCallHandler(recordChannel, null);
    }
  });

  testWidgets(
      'lecture detail screen switches tabs, saves notes, and opens flashcards',
      (tester) async {
    final db = DatabaseHelper.instance;
    late int lectureId;
    await tester.runAsync(() async {
      lectureId = await db.insertLecture(
        Lecture(
          title: 'Operating Systems — Deadlocks',
          createdAt: DateTime(2026, 12, 11, 14, 0),
          durationSeconds: 300,
          audioPath: '',
          transcript: 'Coffman conditions define deadlock.',
          notes: 'Initial note',
          summary: 'Four conditions are required for deadlock.',
          keyPoints: const ['Mutual exclusion', 'Hold and wait'],
        ),
      );
      await db.replaceFlashcards(lectureId, [
        Flashcard(
          lectureId: lectureId,
          question: 'How many Coffman conditions?',
          answer: 'Four.',
        ),
      ]);
    });

    try {
      await tester.pumpWidget(
        MaterialApp(home: LectureDetailScreen(lectureId: lectureId)),
      );
      await _waitFor(tester, find.text('Operating Systems — Deadlocks'));

      expect(find.text('Operating Systems — Deadlocks'), findsOneWidget);
      expect(find.text('Summary ready'), findsOneWidget);
      expect(find.text('1 flashcard'), findsOneWidget);

      // Edit and save notes
      await tester.enterText(find.byType(TextField), 'Updated OS notes');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save notes'));
      await _waitFor(tester, find.text('Notes saved'));
      expect(find.text('Notes saved'), findsAtLeastNWidgets(1));

      // Switch to Transcript tab
      await tester.tap(find.text('Transcript'));
      await tester.pumpAndSettle();
      expect(find.text('Coffman conditions define deadlock.'), findsOneWidget);

      // Switch to Summary tab
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();
      expect(
        find.text('Four conditions are required for deadlock.'),
        findsOneWidget,
      );
      expect(find.text('Mutual exclusion'), findsOneWidget);

      // Open flashcards from Study CTA
      await tester.ensureVisible(find.text('Study'));
      await tester.tap(find.text('Study'));
      await _waitFor(tester, find.text('1 / 1'));
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('How many Coffman conditions?'), findsOneWidget);
    } finally {
      await tester.runAsync(() async {
        final l = await db.getLecture(lectureId);
        if (l != null) await db.deleteLecture(l);
      });
    }
  });

  testWidgets('flashcards screen flips card and marks know/dont know',
      (tester) async {
    final db = DatabaseHelper.instance;
    late int lectureId;
    await tester.runAsync(() async {
      lectureId = await db.insertLecture(
        Lecture(
          title: 'Algorithms',
          createdAt: DateTime(2026, 12, 12, 9, 0),
          durationSeconds: 90,
          audioPath: '',
          transcript: 'Merge sort is O(n log n).',
        ),
      );
      await db.replaceFlashcards(lectureId, [
        Flashcard(
          lectureId: lectureId,
          question: 'Merge sort complexity?',
          answer: 'O(n log n)',
        ),
        Flashcard(
          lectureId: lectureId,
          question: 'Quick sort worst case?',
          answer: 'O(n^2)',
        ),
      ]);
    });

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: FlashcardsScreen(lectureId: lectureId, title: 'Algorithms'),
        ),
      );
      await _waitFor(tester, find.text('1 / 2'));

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('0 known'), findsOneWidget);
      expect(find.text('QUESTION'), findsOneWidget);
      expect(find.text('Merge sort complexity?'), findsOneWidget);

      // Tap card to flip
      await tester.tap(find.text('Merge sort complexity?'));
      await tester.pumpAndSettle();
      expect(find.text('ANSWER'), findsOneWidget);
      expect(find.text('O(n log n)'), findsOneWidget);

      // Mark Know -> advances to card 2/2
      await tester.tap(find.text('Know'));
      await _waitFor(tester, find.text('2 / 2'));
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('1 known'), findsOneWidget);
      expect(find.text('Quick sort worst case?'), findsOneWidget);
    } finally {
      await tester.runAsync(() async {
        final l = await db.getLecture(lectureId);
        if (l != null) await db.deleteLecture(l);
      });
    }
  });

  testWidgets('settings screen loads storage and saves Gemini API key',
      (tester) async {
    final db = DatabaseHelper.instance;
    try {
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await _waitFor(tester, find.text('GEMINI AI'));

      expect(find.text('GEMINI AI'), findsOneWidget);
      expect(find.text('STORAGE & DATA'), findsOneWidget);
      expect(find.text('DANGER ZONE'), findsOneWidget);
      expect(find.text('Not set — tap to add your own key'), findsOneWidget);

      await tester.tap(find.text('Gemini API key'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'AIza-widget-test');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save key'));
      await _waitFor(tester, find.text('Configured — summaries enabled'));

      expect(find.text('Configured — summaries enabled'), findsOneWidget);
    } finally {
      await tester.runAsync(() async {
        await db.deleteSetting(DatabaseHelper.settingGeminiKey);
      });
    }
  });

  testWidgets('animated widgets settle cleanly without hanging tests',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PulsingRecordButton(onTap: () => tapped = true),
              const WaveformBars(animate: true),
              const Expanded(child: LectureListSkeleton(itemCount: 2)),
              AnimatedPressable(
                onTap: () {},
                child: const Text('Press me'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byType(PulsingRecordButton));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });
}
