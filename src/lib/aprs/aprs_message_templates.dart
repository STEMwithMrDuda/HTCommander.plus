/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

/// A short, ready-to-send reply inserted into the existing APRS composer.
/// Quick replies are intentionally lightweight; guided APRS workflows live
/// in the guided template dialog.
class AprsQuickReply {
  final String title;
  final String message;

  const AprsQuickReply(this.title, this.message);

  static const List<AprsQuickReply> standard = [
    AprsQuickReply('I am OK', 'I am OK. No assistance needed.'),
    AprsQuickReply('On my way', 'I am on my way.'),
    AprsQuickReply('Arrived', 'I have arrived.'),
    AprsQuickReply('Thanks', 'Thank you.'),
    AprsQuickReply('Received', 'Message received.'),
    AprsQuickReply('Please repeat', 'Please repeat your last message.'),
    AprsQuickReply('Stand by', 'Please stand by.'),
    AprsQuickReply('Unable to respond', 'I received your message but cannot respond right now.'),
  ];
}
