import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/permissions/permission_rule_store_holder.dart';
import 'package:lastanswer/data_agents/sharing/session_share_service.dart';
import 'package:lastanswer/data_journal/mesh/mesh_storage_service.dart';
import 'package:lastanswer/ui_settings/features/storage_backends_state.dart';
import 'package:lastanswer/ui_settings/features/mesh_qr_scan_page.dart';

/// Host-side sharing sheet: two buttons — "Share over wifi" (mesh, LAN)
/// and "Share remotely" (OpenTunnel). allowWrites defaults to the host's
/// effective write permission (non-ask stance).
class ShareSessionSheet extends StatefulWidget {
  const ShareSessionSheet({
    super.key,
    required this.sessionId,
    required this.snapshotProvider,
    required this.hostAllowsWrites,
    this.meshService,
  });

  final String sessionId;
  final Future<Map<String, dynamic>> Function() snapshotProvider;
  final bool hostAllowsWrites;
  final MeshStorageService? meshService;

  @override
  State<ShareSessionSheet> createState() => _ShareSessionSheetState();
}

class _ShareSessionSheetState extends State<ShareSessionSheet> {
  String? _wifiCode;
  ShareSession? _remoteSession;
  bool _busy = false;
  bool _allowWrites = false;

  @override
  void initState() {
    super.initState();
    _allowWrites = widget.hostAllowsWrites;
  }

  Future<void> _shareWifi() async {
    final service = widget.meshService ??
        StorageBackendsNotifier.instance.meshService;
    if (service == null) {
      _toast('mesh service not available');
      return;
    }
    setState(() => _busy = true);
    try {
      await StorageBackendsNotifier.instance.becomeMainDevice();
      final code = await service.createPairingCode();
      if (!mounted) return;
      setState(() => _wifiCode = code);
    } on Object catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareRemote() async {
    setState(() => _busy = true);
    try {
      final svc = SessionShareService(allowWrites: _allowWrites);
      final session = await svc.start(
        sessionId: widget.sessionId,
        snapshotProvider: widget.snapshotProvider,
      );
      if (!mounted) {
        await svc.stop(session);
        return;
      }
      setState(() => _remoteSession = session);
    } on Object catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRemote() async {
    final s = _remoteSession;
    if (s == null) return;
    final svc = SessionShareService(allowWrites: _allowWrites);
    await svc.stop(s);
    if (mounted) setState(() => _remoteSession = null);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(final BuildContext context) {
    final theme = context.laUi;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Share session', style: _titleStyle(theme)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: LaButton(
                  key: const Key('share.wifi'),
                  onPressed: _busy ? null : _shareWifi,
                  child: const Text('Share over wifi'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LaButton(
                  key: const Key('share.remote'),
                  onPressed: _busy ? null : _shareRemote,
                  child: const Text('Share remotely'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            key: const Key('share.allowWrites'),
            children: [
              Checkbox(
                value: _allowWrites,
                onChanged: _remoteSession == null
                    ? (v) => setState(() => _allowWrites = v ?? false)
                    : null,
              ),
              const Text('Allow writes (inherit host)'),
            ],
          ),
          if (_wifiCode != null) ...[
            const SizedBox(height: 12),
            Text('Pairing code (scan on the other device):',
                style: _monoStyle),
            SelectableText(_wifiCode!, key: const Key('share.wifiCode'), style: _monoStyle),
          ],
          if (_remoteSession != null) ...[
            const SizedBox(height: 12),
            Text('Remote URL:', style: _monoStyle),
            SelectableText(_remoteSession!.url, key: const Key('share.remoteUrl'), style: _monoStyle),
            const SizedBox(height: 8),
            LaButton(
              key: const Key('share.stop'),
              onPressed: _stopRemote,
              child: const Text('Stop sharing'),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 12),
            const CircularProgressIndicator(),
          ],
        ],
      ),
    );
  }

  static const _monoStyle = TextStyle(fontFamily: 'monospace', fontSize: 12);
  TextStyle _titleStyle(dynamic t) =>
      const TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
}
