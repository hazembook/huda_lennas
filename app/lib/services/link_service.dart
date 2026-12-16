import 'package:flutter/services.dart';

class LinkService {
  const LinkService();

  static const _channel = MethodChannel('com.huda.reader/media');
  static const String telegramChannelUrl = 'https://t.me/huda_lennas';

  Future<void> openTelegramChannel() =>
      _channel.invokeMethod<void>('openUrl', {'url': telegramChannelUrl});
}
