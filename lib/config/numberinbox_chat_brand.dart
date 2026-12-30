import 'package:flutter/material.dart';

/// Branding for Chat's identity, actions, and component accents.
abstract final class NumberInboxChatBrand {
  static const displayName = 'NumberInbox Chat';
  static const markAsset = 'assets/images/numberinbox_chat_mark.svg';
  static const sendGlyphAsset = 'assets/images/numberinbox_chat_send.svg';

  static const _lightAccent = Color(0xFF932878);
  static const _lightTint = Color(0xFFFCE5F5);
  static const _darkAccent = Color(0xFFFF9FDA);
  static const _darkTint = Color(0xFF522240);

  static const actionForeground = Colors.white;
  static const actionGradient = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [Color(0xFFC12692), Color(0xFFB82CA9), Color(0xFF9D3BC1)],
  );

  static (Color foreground, Color background) selectedTab(
    Brightness brightness,
  ) => accentColors(brightness);

  static (Color accent, Color tint) accentColors(Brightness brightness) =>
      brightness == Brightness.dark
      ? (_darkAccent, _darkTint)
      : (_lightAccent, _lightTint);

  static ({Color background, Color foreground}) unreadBadge(
    Brightness brightness,
  ) => brightness == Brightness.dark
      ? (background: _darkAccent, foreground: _darkTint)
      : (background: _lightAccent, foreground: Colors.white);
}
