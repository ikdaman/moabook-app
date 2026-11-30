import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/env/env.dart';

class FeedbackEntry {
  const FeedbackEntry({
    required this.body,
    required this.createdAt,
    required this.reply,
  });

  factory FeedbackEntry.fromJson(Map<String, dynamic> json) => FeedbackEntry(
    body: json['body'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    reply: json['reply'] as String?,
  );

  final String body;
  final DateTime createdAt;
  final String? reply;
}

class FeedbackPage {
  const FeedbackPage({required this.items, required this.hasMore});

  final List<FeedbackEntry> items;
  final bool hasMore;
}

class FeedbackDataSource {
  FeedbackDataSource(this._dio);

  final Dio _dio;
  final _url = Uri.parse(
    Env.supabaseUrl,
  ).resolve('/functions/v1/feedback').toString();

  Options get _options => Options(
    followRedirects: false,
    headers: {'apikey': Env.supabasePublishableKey},
    receiveTimeout: const Duration(seconds: 15),
  );

  Future<void> submit({required String requestId, required String body}) async {
    final package = await PackageInfo.fromPlatform();
    await _dio.post<void>(
      _url,
      options: _options,
      data: {
        'request_id': requestId,
        'body': body,
        'app_version': '${package.version}+${package.buildNumber}',
      },
    );
  }

  Future<FeedbackPage> list({required int offset}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      _url,
      options: _options,
      queryParameters: {'offset': offset},
    );
    final result = response.data!;
    return FeedbackPage(
      items: (result['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(FeedbackEntry.fromJson)
          .toList(),
      hasMore: result['has_more'] as bool,
    );
  }
}
