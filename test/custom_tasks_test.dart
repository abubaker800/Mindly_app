import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/custom_task.dart';

import 'helpers/memory_store.dart';
import 'helpers/pump_app.dart';

const Map<String, Object> _prefs = <String, Object>{
  'onboarding_complete': true,
  'selected_categories': <String>['fitness'],
};

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Finder _key(String k) => find.byKey(ValueKey<String>(k));

void main() {
  testWidgets('add, edit and delete a task', (tester) async {
    final MemoryStore store = MemoryStore();
    await pumpApp(tester, _prefs, store: store);
    await _tap(tester, find.text('Tasks'));

    await _tap(tester, _key('add-task'));
    await tester.enterText(_key('task-title'), 'Practise guitar');
    await tester.enterText(_key('task-minutes'), '2');
    await tester.pump();
    expect(find.text('Enter 5 to 180 minutes'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(_key('save-task')).onPressed,
      isNull,
    );
    await tester.enterText(_key('task-minutes'), '20');
    await tester.pump();
    await _tap(tester, _key('save-task'));
    expect(find.text('Practise guitar'), findsOneWidget);
    expect(store.tasks.values.single.minutes, 20);

    await _tap(tester, find.text('Practise guitar'));
    await tester.enterText(_key('task-title'), 'Practise piano');
    await tester.pump();
    await _tap(tester, _key('save-task'));
    expect(find.text('Practise piano'), findsOneWidget);
    expect(find.text('Practise guitar'), findsNothing);
    expect(store.tasks, hasLength(1));

    await _tap(tester, find.byTooltip('Delete Practise piano'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.text('Practise piano'), findsNothing);
    expect(store.tasks, isEmpty);
  });

  testWidgets('do a custom task, add a note, delete the entry', (tester) async {
    DateTime now = DateTime(2026, 12, 17, 10);
    final MemoryStore store = MemoryStore(
      initialTasks: <CustomTask>[
        CustomTask(
          id: 'custom_1',
          title: 'Tidy my room',
          categoryId: 'healthy_habits',
          createdAt: now,
        ),
      ],
    );
    await pumpApp(tester, _prefs, store: store, clock: () => now);
    await _tap(tester, find.text('Tasks'));
    await _tap(tester, find.text('Do a task now'));
    await _tap(tester, _key('practice-custom_1'));

    // While it runs it can't be changed.
    await tester.pageBack();
    await _settle(tester);
    await _tap(tester, _key('my-custom_1'));
    expect(
      find.text('This task is running. Finish or stop it first.'),
      findsOneWidget,
    );
    await tester.drag(_key('my-custom_1'), const Offset(0, 600));
    await _settle(tester);
    await _tap(tester, find.text('Task in progress'));

    now = now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 1));
    await _tap(tester, find.text('I did it'));
    await _tap(tester, find.text('Yes, I did it'));
    expect(store.records.values.single.title, 'Tidy my room');
    expect(store.records.values.single.coins, 3);

    await tester.drag(_key('my-custom_1'), const Offset(0, 600));
    await _settle(tester);
    await _tap(tester, _key('open-history'));
    await _tap(tester, _key('history-1'));
    await tester.enterText(_key('note-field'), 'Looks great');
    await _tap(tester, find.text('Save note'));
    expect(find.textContaining('Looks great'), findsOneWidget);

    await _tap(tester, find.byTooltip('Options'));
    await _tap(tester, find.text('Delete'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(_key('history-1'), findsNothing);
    expect(store.records.values.single.hidden, isTrue);
    expect(store.records.values.single.coins, 3);
  });
}
