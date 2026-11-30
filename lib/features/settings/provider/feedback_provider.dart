import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/datasource/feedback_datasource.dart';
import '../../auth/provider/auth_provider.dart';

final feedbackDataSourceProvider = Provider(
  (ref) => FeedbackDataSource(ref.watch(dioProvider)),
);

final feedbackPageProvider = FutureProvider.autoDispose
    .family<FeedbackPage, int>(
      (ref, offset) =>
          ref.watch(feedbackDataSourceProvider).list(offset: offset),
    );
