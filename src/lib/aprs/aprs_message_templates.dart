/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

/// A ready-to-edit APRS message starter. Templates are inserted into the
/// existing composer; they never transmit automatically.
class AprsMessageTemplate {
  final String title;
  final String message;

  const AprsMessageTemplate(this.title, this.message);

  static const List<AprsMessageTemplate> standard = [
    AprsMessageTemplate('All is well', 'I am OK. No assistance needed.'),
    AprsMessageTemplate('On my way', 'I am on my way. ETA: [time].'),
    AprsMessageTemplate('Arrived', 'I have arrived at [location].'),
    AprsMessageTemplate(
      'Need assistance',
      'I need assistance at [location]. Assistance needed: [details].',
    ),
    AprsMessageTemplate(
      'Weather update',
      'Weather at [location]: [conditions]. Temperature: [temperature].',
    ),
    AprsMessageTemplate(
      'Position check',
      'Please send your current position when able.',
    ),
    AprsMessageTemplate(
      'Message test',
      'Testing APRS messaging from [callsign]. Please acknowledge.',
    ),
  ];
}
