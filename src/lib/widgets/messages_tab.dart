/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0

A native launcher for HTCommander's existing APRS, beacon and Winlink services.
*/
import 'dart:convert';

import 'package:flutter/material.dart';

import '../aprs/aprs_events.dart';
import '../aprs/aprs_link_policy.dart';
import '../dialogs/aprs_outbox_dialog.dart';
import '../dialogs/edit_beacon_settings_dialog.dart';
import '../dialogs/software_beacon_dialog.dart';
import '../services/data_broker_client.dart';

class MessagesTab extends StatefulWidget {
  const MessagesTab({super.key});

  @override
  State<MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<MessagesTab> {
  final DataBrokerClient _broker = DataBrokerClient();

  bool get _allowTransmit =>
      (_broker.getValue<int>(0, 'AllowTransmit', 1) ?? 1) != 0;

  @override
  void dispose() {
    _broker.dispose();
    super.dispose();
  }

  void _openTab(String tab) {
    _broker.dispatch(
      deviceId: 0,
      name: 'MainSelectTab',
      data: tab,
      store: false,
    );
  }

  void _openDraft({String? text, String? policy}) {
    _openTab('APRS');
    _broker.dispatch(
      deviceId: 0,
      name: 'AprsMessageDraft',
      data: <String, Object?>{
        'text': text ?? '',
        'policy': policy ?? '',
      },
      store: true,
    );
  }

  void _sendPositionNow() {
    if (!_allowTransmit) {
      _showMessage('Transmission is disabled in Settings.');
      return;
    }
    _broker.dispatch(
      deviceId: 0,
      name: 'SendSoftwareBeacon',
      data: true,
      store: false,
    );
    _showMessage('Position beacon request submitted. Check APRS activity for the transmitted packet.');
  }

  Future<void> _composeEmail() async {
    if (!_allowTransmit) {
      _showMessage('Transmission is disabled in Settings.');
      return;
    }
    final address = TextEditingController();
    final message = TextEditingController();
    String? error;
    final result = await showDialog<({String address, String message})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final draft = '${address.text.trim()} ${message.text.trim()}'.trim();
          final bytes = utf8.encode(draft).length;
          return AlertDialog(
            title: const Text('Email via APRS-IS'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Uses the EMAIL-2 APRS-IS gateway. This is an Internet-only APRS message, not an RF email service. Gateway availability depends on your APRS-IS network.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: address,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Recipient email address',
                      hintText: 'name@example.com',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() => error = null),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: message,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Short email message',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() => error = null),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$bytes / 67 APRS message bytes',
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      ),
                      if (error != null)
                        Flexible(
                          child: Text(
                            error!,
                            style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final email = address.text.trim();
                  final body = message.text.trim();
                  final validEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
                  if (!validEmail) {
                    setDialogState(() => error = 'Enter a valid email address.');
                    return;
                  }
                  if (body.isEmpty) {
                    setDialogState(() => error = 'Enter a short message.');
                    return;
                  }
                  if (utf8.encode('$email $body').length > 67) {
                    setDialogState(() => error = 'The email and message must fit within 67 bytes.');
                    return;
                  }
                  Navigator.of(dialogContext).pop((address: email, message: body));
                },
                child: const Text('Send email'),
              ),
            ],
          );
        },
      ),
    );
    address.dispose();
    message.dispose();
    if (result == null || !mounted) return;
    _broker.dispatch(
      deviceId: 1,
      name: 'SendAprsMessage',
      data: AprsSendMessageData(
        destination: 'EMAIL-2',
        message: '${result.address} ${result.message}',
        radioDeviceId: -1,
        policy: AprsLinkPolicy.internetOnly,
      ),
      store: false,
    );
    _showMessage('Email request submitted to the APRS-IS messaging service. Check the APRS outbox for status.');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String description,
    required List<Widget> actions,
  }) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final templates = <(String, String)>[
      ('Test message', 'Testing APRS messaging. Please acknowledge.'),
      ('I am safe', 'I am safe and operating normally.'),
      ('Need assistance', 'I need assistance. Please contact me.'),
      ('On my way', 'I am on my way. ETA: '),
      ('Arrived', 'I have arrived at: '),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Messages and services', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Choose a task. HTCommander handles APRS packet formatting, acknowledgements, routing and delivery tracking.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        _actionCard(
          icon: Icons.chat_bubble_outline,
          title: 'APRS messaging',
          description: 'Start a station-to-station conversation or use a short message template.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openDraft(),
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Compose message'),
            ),
            OutlinedButton.icon(
              onPressed: () => showAprsOutboxDialog(context),
              icon: const Icon(Icons.outbox_outlined, size: 18),
              label: const Text('Outbox and delivery'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openTab('APRS'),
              icon: const Icon(Icons.history, size: 18),
              label: const Text('Message history'),
            ),
          ],
        ),
        _actionCard(
          icon: Icons.bolt_outlined,
          title: 'Quick message templates',
          description: 'Choose a starting point, then add the recipient and edit the text before sending.',
          actions: [
            for (final template in templates)
              OutlinedButton(
                onPressed: () => _openDraft(text: template.$2),
                child: Text(template.$1),
              ),
          ],
        ),
        _actionCard(
          icon: Icons.my_location,
          title: 'Share your position',
          description: 'Send a one-time beacon using your saved software-beacon configuration, or adjust the settings first.',
          actions: [
            FilledButton.icon(
              onPressed: _allowTransmit ? _sendPositionNow : null,
              icon: const Icon(Icons.near_me, size: 18),
              label: const Text('Send my position'),
            ),
            OutlinedButton(
              onPressed: () => showSoftwareBeaconDialog(context),
              child: const Text('Configure software beacon'),
            ),
            OutlinedButton(
              onPressed: () => showEditBeaconSettingsDialog(context),
              child: const Text('Radio beacon settings'),
            ),
          ],
        ),
        _actionCard(
          icon: Icons.alternate_email,
          title: 'Email and Internet messaging',
          description: 'Send a short email through the EMAIL-2 APRS-IS gateway, or compose an ordinary APRS message using Internet-only routing.',
          actions: [
            FilledButton.icon(
              onPressed: _allowTransmit ? _composeEmail : null,
              icon: const Icon(Icons.mail_outline, size: 18),
              label: const Text('Email via APRS-IS'),
            ),
            OutlinedButton(
              onPressed: () => _openDraft(policy: AprsLinkPolicy.internetOnly.name),
              child: const Text('Internet-only APRS message'),
            ),
          ],
        ),
        _actionCard(
          icon: Icons.mark_email_unread_outlined,
          title: 'Winlink email',
          description: 'Open the native Winlink mailbox to compose, transfer and manage radio email.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openTab('Mail'),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Open Winlink Mail'),
            ),
          ],
        ),
        _actionCard(
          icon: Icons.cloud_outlined,
          title: 'Weather, queries and bulletins',
          description: 'Open APRS activity for received weather reports, supported query services and bulletin traffic.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openTab('APRS'),
              icon: const Icon(Icons.cloud_queue, size: 18),
              label: const Text('APRS activity and weather'),
            ),
          ],
        ),
      ],
    );
  }
}
