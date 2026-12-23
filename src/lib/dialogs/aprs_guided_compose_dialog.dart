/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'dart:convert';

import 'package:flutter/material.dart';

import '../aprs/aprs_link_policy.dart';
import '../gps/gps_data.dart';
import '../services/data_broker_client.dart';
import '../utils/callsign_input_formatter.dart';

enum GuidedAprsMessageType {
  direct,
  email,
  location,
  announcement,
  weather,
}

class AprsGuidedComposeResult {
  final String destination;
  final String message;
  final AprsLinkPolicy policy;
  final bool requestWeather;

  const AprsGuidedComposeResult({
    this.destination = '',
    this.message = '',
    this.policy = AprsLinkPolicy.automatic,
    this.requestWeather = false,
  });
}

Future<AprsGuidedComposeResult?> showAprsGuidedComposeDialog(
  BuildContext context, {
  String initialDestination = '',
  AprsLinkPolicy initialPolicy = AprsLinkPolicy.automatic,
  GpsData? gps,
  double? manualLatitude,
  double? manualLongitude,
  int? batteryPercent,
}) {
  return showDialog<AprsGuidedComposeResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _AprsGuidedComposeDialog(
      initialDestination: initialDestination,
      initialPolicy: initialPolicy,
      gps: gps,
      manualLatitude: manualLatitude,
      manualLongitude: manualLongitude,
      batteryPercent: batteryPercent,
    ),
  );
}

class _AprsGuidedComposeDialog extends StatefulWidget {
  const _AprsGuidedComposeDialog({
    required this.initialDestination,
    required this.initialPolicy,
    required this.gps,
    required this.manualLatitude,
    required this.manualLongitude,
    required this.batteryPercent,
  });

  final String initialDestination;
  final AprsLinkPolicy initialPolicy;
  final GpsData? gps;
  final double? manualLatitude;
  final double? manualLongitude;
  final int? batteryPercent;

  @override
  State<_AprsGuidedComposeDialog> createState() =>
      _AprsGuidedComposeDialogState();
}

class _AprsGuidedComposeDialogState extends State<_AprsGuidedComposeDialog> {
  final DataBrokerClient _broker = DataBrokerClient();
  late final TextEditingController _destinationController;
  late final TextEditingController _emailController;
  late final TextEditingController _messageController;

  GuidedAprsMessageType _type = GuidedAprsMessageType.direct;
  bool _includeLocation = false;
  bool _includeBattery = false;
  bool _includeAltitude = false;
  bool _includeSpeedCourse = false;
  bool _includeHeading = false;
  bool _includeTimestamp = false;
  String? _template;

  double? get _latitude => widget.gps?.isFixed == true
      ? widget.gps!.latitude
      : widget.manualLatitude;
  double? get _longitude => widget.gps?.isFixed == true
      ? widget.gps!.longitude
      : widget.manualLongitude;
  bool get _hasLocation => _latitude != null && _longitude != null;
  bool get _hasAltitude =>
      widget.gps?.isFixed == true && widget.gps!.fixQuality > 0;
  bool get _hasSpeed =>
      widget.gps?.isFixed == true && widget.gps!.speed >= 0;
  bool get _hasHeading =>
      widget.gps?.isFixed == true && widget.gps!.heading >= 0;
  bool get _hasBattery =>
      widget.batteryPercent != null &&
      widget.batteryPercent! >= 0 &&
      widget.batteryPercent! <= 100;

  @override
  void initState() {
    super.initState();
    _destinationController = TextEditingController(
      text: widget.initialDestination.isNotEmpty
          ? widget.initialDestination
          : '',
    );
    _emailController = TextEditingController();
    _messageController = TextEditingController();
    _includeLocation =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeLocation', false) ?? false;
    _includeBattery =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeBattery', false) ?? false;
    _includeAltitude =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeAltitude', false) ?? false;
    _includeSpeedCourse =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeSpeedCourse', false) ?? false;
    _includeHeading =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeHeading', false) ?? false;
    _includeTimestamp =
        _broker.getValue<bool>(0, 'AprsGuidedIncludeTimestamp', false) ?? false;
  }

  @override
  void dispose() {
    _destinationController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    _broker.dispose();
    super.dispose();
  }

  String get _destination => switch (_type) {
        GuidedAprsMessageType.email => 'EMAIL-2',
        GuidedAprsMessageType.announcement => 'QST',
        GuidedAprsMessageType.weather => 'WXBOT',
        _ => _destinationController.text.trim().toUpperCase(),
      };

  String get _message {
    final parts = <String>[];
    final detailed = _type == GuidedAprsMessageType.direct ||
        _type == GuidedAprsMessageType.location;
    final body = _messageController.text.trim();
    if (body.isNotEmpty) parts.add(body);
    if (_includeLocation && _hasLocation) {
      parts.add(
        'Coordinates ${_latitude!.toStringAsFixed(4)},${_longitude!.toStringAsFixed(4)}',
      );
    }
    if (detailed && _includeBattery && _hasBattery) {
      parts.add('Radio battery ${widget.batteryPercent}%');
    }
    if (detailed && _includeAltitude && _hasAltitude) {
      parts.add('Altitude ${widget.gps!.altitude.toStringAsFixed(0)} m');
    }
    if (detailed && _includeSpeedCourse && _hasSpeed) {
      parts.add('Speed ${widget.gps!.speed.toStringAsFixed(1)} knots');
    }
    if (detailed && _includeHeading && _hasHeading) {
      parts.add('Heading ${widget.gps!.heading.toStringAsFixed(0)}°');
    }
    if (_includeTimestamp) {
      final now = DateTime.now().toUtc();
      parts.add(
        'Time ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} UTC',
      );
    }
    final details = parts.join(' | ');
    if (_type == GuidedAprsMessageType.email) {
      final email = _emailController.text.trim();
      return details.isEmpty ? email : '$email $details';
    }
    return details;
  }

  bool get _isValid {
    if (_type == GuidedAprsMessageType.weather) return true;
    if (_messageController.text.trim().isEmpty) return false;
    if (_type == GuidedAprsMessageType.email) {
      return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
          .hasMatch(_emailController.text.trim());
    }
    if (_type == GuidedAprsMessageType.announcement) return true;
    return _destinationController.text.trim().isNotEmpty;
  }

  String get _typeHelp => switch (_type) {
        GuidedAprsMessageType.direct =>
          'Send a normal APRS message to one station.',
        GuidedAprsMessageType.email =>
          'Send a short email through the APRS-IS EMAIL-2 gateway. This requires an Internet/APRS-IS route and the normal numbered-message acknowledgement exchange.',
        GuidedAprsMessageType.location =>
          'Send a location or travel update to another station. Current coordinates and available radio/GPS readings are optional.',
        GuidedAprsMessageType.announcement =>
          'Send an APRS announcement addressed to QST. This is a broadcast-style APRS message, not a private conversation.',
        GuidedAprsMessageType.weather =>
          'Continue to Classic’s existing WXBOT request form. Its saved location, forecast, and report settings remain in use.',
      };

  List<String> get _templates => switch (_type) {
        GuidedAprsMessageType.direct => const [
            'Custom message',
            'Check-in',
            'On my way',
            'Signal report request',
          ],
        GuidedAprsMessageType.location => const [
            'Custom message',
            'Location update',
            'ETA update',
            'Request location',
            'Request assistance',
          ],
        _ => const [],
      };

  void _applyTemplate(String? value) {
    if (value == null) return;
    setState(() {
      _template = value;
      _messageController.text = switch (value) {
        'Check-in' => 'Checking in.',
        'On my way' => 'I am on my way.',
        'Signal report request' => 'Please send a signal report.',
        'Location update' => 'Location update.',
        'ETA update' => 'ETA: ',
        'Request location' => 'Please send your current location.',
        'Request assistance' => 'Requesting assistance.',
        _ => _messageController.text,
      };
      _messageController.selection = TextSelection.collapsed(
        offset: _messageController.text.length,
      );
    });
  }

  void _savePreferences() {
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeLocation',
      data: _includeLocation,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeBattery',
      data: _includeBattery,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeAltitude',
      data: _includeAltitude,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeSpeedCourse',
      data: _includeSpeedCourse,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeHeading',
      data: _includeHeading,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsGuidedIncludeTimestamp',
      data: _includeTimestamp,
    );
  }

  void _onContinue() {
    if (_type == GuidedAprsMessageType.weather) {
      Navigator.of(context).pop(
        const AprsGuidedComposeResult(requestWeather: true),
      );
      return;
    }
    _savePreferences();
    Navigator.of(context).pop(
      AprsGuidedComposeResult(
        destination: _destination,
        message: _message,
        policy: _type == GuidedAprsMessageType.email
            ? AprsLinkPolicy.internetOnly
            : widget.initialPolicy,
      ),
    );
  }

  Widget _optionalInformation() {
    final detailed = _type == GuidedAprsMessageType.direct ||
        _type == GuidedAprsMessageType.location;
    final options = <Widget>[];
    if (_hasLocation) {
      options.add(CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _includeLocation,
        title: Text(widget.gps?.isFixed == true
            ? 'GPS coordinates'
            : 'Saved station coordinates'),
        onChanged: (value) =>
            setState(() => _includeLocation = value ?? false),
      ));
    }
    if (detailed && _hasBattery) {
      options.add(CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _includeBattery,
        title: Text('Radio battery: ${widget.batteryPercent}%'),
        onChanged: (value) =>
            setState(() => _includeBattery = value ?? false),
      ));
    }
    if (detailed && _hasAltitude) {
      options.add(CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _includeAltitude,
        title: Text('GPS altitude: ${widget.gps!.altitude.toStringAsFixed(0)} m'),
        onChanged: (value) =>
            setState(() => _includeAltitude = value ?? false),
      ));
    }
    if (detailed && _hasSpeed) {
      options.add(CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _includeSpeedCourse,
        title: Text('GPS speed: ${widget.gps!.speed.toStringAsFixed(1)} knots'),
        onChanged: (value) =>
            setState(() => _includeSpeedCourse = value ?? false),
      ));
    }
    if (detailed && _hasHeading) {
      options.add(CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _includeHeading,
        title: Text('GPS heading: ${widget.gps!.heading.toStringAsFixed(0)}°'),
        onChanged: (value) =>
            setState(() => _includeHeading = value ?? false),
      ));
    }
    options.add(CheckboxListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      value: _includeTimestamp,
      title: const Text('Current UTC time'),
      onChanged: (value) =>
          setState(() => _includeTimestamp = value ?? false),
    ));
    if (options.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Text('Optional information'),
        ...options,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _type == GuidedAprsMessageType.weather
        ? 'Uses the existing WXBOT request form.'
        : _message;
    final previewBytes = utf8.encode(preview).length;
    return AlertDialog(
      title: const Text('Guided APRS message'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<GuidedAprsMessageType>(
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'What are you trying to do?',
                ),
                items: const [
                  DropdownMenuItem(
                    value: GuidedAprsMessageType.direct,
                    child: Text('Message a station'),
                  ),
                  DropdownMenuItem(
                    value: GuidedAprsMessageType.email,
                    child: Text('Send an email'),
                  ),
                  DropdownMenuItem(
                    value: GuidedAprsMessageType.location,
                    child: Text('Send location / ETA update'),
                  ),
                  DropdownMenuItem(
                    value: GuidedAprsMessageType.announcement,
                    child: Text('Send an announcement'),
                  ),
                  DropdownMenuItem(
                    value: GuidedAprsMessageType.weather,
                    child: Text('Request WXBOT weather'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _type = value;
                      _template = null;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(_typeHelp, style: theme.textTheme.bodySmall),
              if (_type == GuidedAprsMessageType.weather) ...[
                const SizedBox(height: 12),
                const Text(
                  'The existing WXBOT request form retains its saved location, forecast, and report settings.',
                ),
              ] else ...[
                if (_type == GuidedAprsMessageType.email) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Winlink remains available in its existing WLNK conversation; its authentication and message workflow are unchanged.',
                    style: TextStyle(fontSize: 12),
                  ),
                ] else if (_type != GuidedAprsMessageType.announcement) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _destinationController,
                    inputFormatters: const [CallsignInputFormatter()],
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Send to callsign',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                if (_templates.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _template,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Message template'),
                    items: [
                      for (final template in _templates)
                        DropdownMenuItem(
                          value: template,
                          child: Text(template),
                        ),
                    ],
                    onChanged: _applyTemplate,
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _messageController,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: _type == GuidedAprsMessageType.email ? 50 : 180,
                  decoration: InputDecoration(
                    labelText: _type == GuidedAprsMessageType.location
                        ? 'Location, ETA, or assistance message'
                        : _type == GuidedAprsMessageType.announcement
                            ? 'Announcement'
                            : 'Message',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                _optionalInformation(),
                const SizedBox(height: 12),
                const Text('Preview'),
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'To: $_destination\n${_message.isEmpty ? 'Your message will appear here.' : _message}',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$previewBytes UTF-8 bytes in the message body.',
                  style: theme.textTheme.bodySmall,
                ),
                if (_type == GuidedAprsMessageType.email && previewBytes > 67)
                  Text(
                    'Email gateway messages are limited to one short APRS message (67 characters/bytes depending on content). Shorten this message before sending.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isValid &&
                  !(_type == GuidedAprsMessageType.email && previewBytes > 67)
              ? _onContinue
              : null,
          child: Text(
            _type == GuidedAprsMessageType.weather ? 'Continue' : 'Review and send',
          ),
        ),
      ],
    );
  }
}
