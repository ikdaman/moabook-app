import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moabook/app/router/app_router.dart';
import 'package:moabook/app/router/routes.dart';
import 'package:moabook/data/datasource/feedback_datasource.dart';
import 'package:moabook/shared/widgets/bottom_nav_bar.dart';
import 'package:moabook/features/notification/provider/push_settings_provider.dart';
import 'package:moabook/features/settings/provider/feedback_provider.dart';
import 'package:moabook/features/settings/screen/settings_screen.dart';
import 'package:mocktail/mocktail.dart';

class LocalPushSettings extends PushSettingsNotifier {
  @override
  Future<bool> build() async => true;
}

class MockFeedbackDataSource extends Mock implements FeedbackDataSource {}

void main() {
  testWidgets('settings route has no bottom navigation tabs', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'nickname': '모아북'});
    appRouter.go(Routes.setting);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pushSettingsProvider.overrideWith(LocalPushSettings.new)],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(BottomNavBar), findsNothing);
    for (final label in ['읽고 싶은 책', '책 추가', '히스토리', '기본 서가', '주제 서가']) {
      expect(find.text(label), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'feedback keeps the draft and request ID when sending fails and retries',
    (tester) async {
      final dataSource = MockFeedbackDataSource();
      final requestIds = <String>[];
      when(
        () => dataSource.submit(
          requestId: any(named: 'requestId'),
          body: '책 검색을 개선해주세요.',
        ),
      ).thenAnswer((invocation) async {
        requestIds.add(invocation.namedArguments[#requestId] as String);
        if (requestIds.length == 1) throw StateError('Network unavailable');
      });
      FlutterSecureStorage.setMockInitialValues({'nickname': '모아북'});
      appRouter.go(Routes.setting);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pushSettingsProvider.overrideWith(LocalPushSettings.new),
            feedbackDataSourceProvider.overrideWithValue(dataSource),
          ],
          child: MaterialApp.router(routerConfig: appRouter),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('건의사항 보내기'));
      await tester.tap(find.text('건의사항 보내기'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomNavBar), findsNothing);

      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(find.text('건의사항을 입력해주세요.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  책 검색을 개선해주세요.  ');
      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(find.text('건의사항을 보내지 못했어요. 다시 시도해주세요.'), findsOneWidget);
      expect(find.text('  책 검색을 개선해주세요.  '), findsOneWidget);

      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(requestIds, hasLength(2));
      expect(requestIds.last, requestIds.first);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('건의사항을 보냈어요.'), findsOneWidget);
    },
  );

  testWidgets('feedback inbox shows replies and pending submissions', (
    tester,
  ) async {
    final dataSource = MockFeedbackDataSource();
    when(() => dataSource.list(offset: 0)).thenAnswer(
      (_) async => FeedbackPage(
        items: [
          FeedbackEntry(
            body: '책 검색 건의',
            createdAt: DateTime(2026, 11, 30),
            reply: '다음 업데이트에 반영할게요.',
          ),
          FeedbackEntry(
            body: '서가 건의',
            createdAt: DateTime(2026, 11, 29),
            reply: null,
          ),
        ],
        hasMore: false,
      ),
    );
    FlutterSecureStorage.setMockInitialValues({'nickname': '모아북'});
    appRouter.go(Routes.setting);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushSettingsProvider.overrideWith(LocalPushSettings.new),
          feedbackDataSourceProvider.overrideWithValue(dataSource),
        ],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('내 건의사항'));
    await tester.tap(find.text('내 건의사항'));
    await tester.pumpAndSettle();

    expect(find.text('답변 완료'), findsOneWidget);
    expect(find.text('다음 업데이트에 반영할게요.'), findsOneWidget);
    expect(find.text('답변 대기'), findsOneWidget);
    expect(find.byType(BottomNavBar), findsNothing);
  });

  testWidgets(
    'nickname editing remains usable on a narrow screen with keyboard',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'nickname': '모아북'});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [pushSettingsProvider.overrideWith(LocalPushSettings.new)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('모아북님, 안녕하세요!'), findsOneWidget);
      await tester.tap(find.text('수정'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('닉네임을 입력해주세요.'), findsOneWidget);
      await tester.ensureVisible(find.text('취소'));
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('모아북'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
