import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/sharing/session_share_service.dart';
import 'package:lastanswer/data_journal/mesh/mesh_storage_service.dart';
import 'package:lastanswer/ui_settings/features/storage_backends_state.dart';
import 'package:lastanswer/ui_settings/features/mesh_qr_scan_page.dart';

/// Guest-side join: scan QR or paste a code/URL; auto-detects mesh vs tunnel.
class JoinSessionPage extends StatefulWidget {
  const JoinSessionPage({super.key, this.initialUrl});

  final String? initialUrl;

  @override
  State<JoinSessionPage> createState() => _JoinSessionPageState();
}

class _JoinSessionPageState extends State<JoinSessionPage> {
  final _codeController = TextEditingController();
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    if (widget.initialUrl != null && widget.initialUrl!.isNotEmpty) {
      _codeController.text = widget.initialUrl!;
      unawaited(_join());
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const MeshQrScanPage()),
    );
    if (value == null || value.isEmpty) return;
    _codeController.text = value;
    await _join();
  }

  Future<void> _join() async {
    final input = _codeController.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (input.startsWith('http')) {
        await _joinTunnel(input);
      } else {
        await _joinMesh(input);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _status = 'failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinMesh(String code) async {
    final service = StorageBackendsNotifier.instance.meshService ??
        await StorageBackendsNotifier.instance.ensureMeshService();
    final peer = await service.acceptPairingCode(code);
    try {
      await service.sync();
    } on Object {
      // best effort
    }
    if (mounted) {
      setState(() => _status = 'paired with ${peer.peerId}');
    }
  }

  Future<void> _joinTunnel(String url) async {
    final uri = Uri.parse(url);
    final token = uri.queryParameters['token'];
    if (token == null || token.isEmpty) {
      throw FormatException('missing token in url');
    }
    // Verify reachability.
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('$url'.split('?').first + '/health?token=$token'),
      );
      final res = await req.close();
      if (res.statusCode != 200) {
        throw StateError('health check failed: ${res.statusCode}');
      }
    } finally {
      client.close();
    }
    if (mounted) setState(() => _status = 'connected: $url');
  }

  @override
  Widget build(final BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join session')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              key: const Key('join.code'),
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Paste code or URL',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: LaButton(key: const Key('join.submit'), onPressed: _busy ? null : _join, child: const Text('Join')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LaButton(key: const Key('join.scan'), onPressed: _busy ? null : _scan, child: const Text('Scan QR')),
                ),
              ],
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              const CircularProgressIndicator(),
            ],
            if (_status != null) ...[
              const SizedBox(height: 12),
              Text(_status!),
            ],
          ],
        ),
      ),
    );
  }
}
