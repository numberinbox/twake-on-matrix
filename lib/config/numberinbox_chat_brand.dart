import 'package:flutter/material.dart';

/// Branding for Chat's identity, selected tab and explicitly branded actions.
abstract final class NumberInboxChatBrand {
  static const displayName = 'NumberInbox Chat';
  static const markAsset = 'assets/images/numberinbox_chat_mark.svg';
  static const sendGlyphAsset = 'assets/images/numberinbox_chat_send.svg';

  static const actionForeground = Colors.white;
  static const actionGradient = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [Color(0xFFC12692), Color(0xFFB82CA9), Color(0xFF9D3BC1)],
  );

  static (Color foreground, Color background) selectedTab(
    Brightness brightness,
  ) => brightness == Brightness.dark
      ? (const Color(0xFFFF9FDA), const Color(0xFF522240))
      : (const Color(0xFF932878), const Color(0xFFFCE5F5));
}
