/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0

A native gallery for received and transmitted SSTV pictures. Image decoding,
history, storage and RF transmission remain owned by HTCommander's existing
voice/SSTV services.
*/
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../services/data_broker_client.dart';

class SstvTab extends StatefulWidget {
  const SstvTab({super.key});

  @override
  State<SstvTab> createState() => _SstvTabState();
}

class _SstvTabState extends State<SstvTab>
    with AutomaticKeepAliveClientMixin<SstvTab> {
  final DataBrokerClient _broker = DataBrokerClient();
  List<_SstvGalleryImage> _images = const [];
  bool _loading = true;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _broker.subscribe(
      deviceId: 1,
      name: 'DecodedTextHistory',
      callback: (_, _, _) => _loadGallery(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'VoiceTextHistoryLoaded',
      callback: (_, _, _) => _loadGallery(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'VoiceTextCleared',
      callback: (_, _, _) => _loadGallery(),
    );
    _loadGallery();
  }

  @override
  void dispose() {
    _broker.unsubscribe(1, 'DecodedTextHistory');
    _broker.unsubscribe(1, 'VoiceTextHistoryLoaded');
    _broker.unsubscribe(1, 'VoiceTextCleared');
    _broker.dispose();
    super.dispose();
  }

  Future<void> _loadGallery() async {
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'SSTV image storage is not available in the web version.';
          _images = const [];
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final support = await getApplicationSupportDirectory();
      final directory = Directory('${support.path}${Platform.pathSeparator}SSTV');
      final history = _broker.getValueDynamic(1, 'DecodedTextHistory');
      final entries = <_SstvGalleryImage>[];
      if (history is List) {
        for (final raw in history) {
          if (raw is! Map || raw['encoding'] != 'Picture' || raw['isReceived'] == false) continue;
          final filename = raw['filename'];
          if (filename is! String || filename.isEmpty) continue;
          // Do not accept path components from radio history as file paths.
          if (filename.contains('/') || filename.contains('\\') || filename == '.' || filename == '..') continue;
          final file = File('${directory.path}${Platform.pathSeparator}$filename');
          if (!await file.exists()) continue;
          final rawTime = raw['time'];
          final time = rawTime is int
              ? DateTime.fromMillisecondsSinceEpoch(rawTime)
              : rawTime is String
                  ? DateTime.tryParse(rawTime) ?? DateTime.fromMillisecondsSinceEpoch(0)
                  : DateTime.fromMillisecondsSinceEpoch(0);
          entries.add(_SstvGalleryImage(
            file: file,
            label: (raw['text'] as String?)?.trim().isNotEmpty == true
                ? (raw['text'] as String).trim()
                : 'SSTV image',
            source: (raw['source'] as String?)?.trim() ?? '',
            received: raw['isReceived'] != false,
            time: time,
          ));
        }
      }
      entries.sort((a, b) => b.time.compareTo(a.time));
      if (!mounted) return;
      setState(() {
        _images = entries;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load saved SSTV images: $error';
        _loading = false;
      });
    }
  }

  void _requestSend() {
    final allowed = (_broker.getValue<int>(0, 'AllowTransmit', 1) ?? 1) != 0;
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transmission is disabled in Settings.')),
      );
      return;
    }
    _broker.dispatch(
      deviceId: 0,
      name: 'MainSelectTab',
      data: 'Comms',
      store: false,
    );
    _broker.dispatch(
      deviceId: 0,
      name: 'RequestSstvSendFromPlus',
      data: true,
      store: false,
    );
  }

  void _showImage(_SstvGalleryImage image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(image.label, style: Theme.of(context).textTheme.titleMedium),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5,
                child: Image.file(
                  image.file,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(Icons.broken_image_outlined, size: 48),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${image.received ? 'Received' : 'Sent'} · ${image.time.toLocal()}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadGallery,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Slow-scan television', style: theme.textTheme.headlineSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Send pictures over radio and browse images decoded by your station.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh received images',
                      onPressed: _loading ? null : _loadGallery,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.image_outlined, size: 30, color: theme.colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Send an SSTV image', style: theme.textTheme.titleMedium),
                              const SizedBox(height: 3),
                              Text(
                                'Choose a picture, preview the selected SSTV mode, and transmit using the existing Comms audio pipeline.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _requestSend,
                          icon: const Icon(Icons.send, size: 18),
                          label: const Text('Send image'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(child: Text('Received images', style: theme.textTheme.titleLarge)),
                    Text('${_images.length}', style: theme.textTheme.labelLarge),
                  ],
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                ),
              )
            else if (_images.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.photo_library_outlined, size: 52, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        Text('No SSTV images yet', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          'When your radio decodes an SSTV picture, it will appear here. Pull down to refresh.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: _images.length,
                  itemBuilder: (context, index) {
                    final image = _images[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _showImage(image),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Image.file(
                  image.file,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(Icons.broken_image_outlined),
                  ),
                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                              child: Text(
                                image.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
                              child: Text(
                                '${image.received ? 'Received' : 'Sent'} · ${image.source.isEmpty ? image.time.toLocal().toString().split('.').first : image.source}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SstvGalleryImage {
  final File file;
  final String label;
  final String source;
  final bool received;
  final DateTime time;

  const _SstvGalleryImage({
    required this.file,
    required this.label,
    required this.source,
    required this.received,
    required this.time,
  });
}
