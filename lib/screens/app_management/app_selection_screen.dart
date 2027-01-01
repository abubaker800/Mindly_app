import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/monitored_app.dart';
import '../../providers/monitoring_provider.dart';
import '../../services/usage_tracking/usage_service.dart';
import '../../core/utils/format.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_limit_sheet.dart';

/// Lets the user pick which installed apps Mindly should monitor.
class AppSelectionScreen extends StatefulWidget {
  const AppSelectionScreen({super.key});

  @override
  State<AppSelectionScreen> createState() => _AppSelectionScreenState();
}

class _AppSelectionScreenState extends State<AppSelectionScreen> {
  List<InstalledApp> _apps = const <InstalledApp>[];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final MonitoringProvider provider = context.read<MonitoringProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<InstalledApp> apps = await provider.loadInstalledApps();
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _loading = false;
      });
    } on UsageServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your apps.';
        _loading = false;
      });
    }
  }

  /// Adds or removes an app. A newly added app asks for its own limit.
  Future<void> _toggle(InstalledApp app) async {
    final MonitoringProvider monitoring = context.read<MonitoringProvider>();
    final bool wasMonitored = monitoring.isMonitored(app.packageName);
    await monitoring.toggleApp(app);
    if (!mounted || wasMonitored) return;
    await showAppLimitSheet(context, app.packageName);
  }

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final TextTheme text = Theme.of(context).textTheme;
    final String q = _query.trim().toLowerCase();
    final List<InstalledApp> visible = q.isEmpty
        ? _apps
        : _apps.where((a) => a.name.toLowerCase().contains(q)).toList();

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: AppColors.danger,
              ),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    } else if (visible.isEmpty) {
      body = Center(
        child: Text(
          _apps.isEmpty ? 'No apps found.' : 'No apps match your search.',
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      );
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: visible.length,
        itemBuilder: (context, i) {
          final InstalledApp app = visible[i];
          final bool selected = monitoring.isMonitored(app.packageName);
          final MonitoredApp? chosen = monitoring.appFor(app.packageName);
          return ListTile(
            leading: AppIcon(name: app.name, bytes: app.icon),
            title: Text(app.name),
            subtitle: chosen == null
                ? null
                : Text(
                    'Limit: ${formatMinutes(chosen.dailyLimitMinutes)} per day · tap to change',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.deepPurple,
                    ),
                  ),
            trailing: Checkbox(
              value: selected,
              activeColor: AppColors.primary,
              onChanged: (_) => _toggle(app),
            ),
            onTap: () => selected
                ? showAppLimitSheet(context, app.packageName)
                : _toggle(app),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose apps'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${monitoring.apps.length} selected',
                style: text.bodyMedium?.copyWith(
                  color: AppColors.deepPurple,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search apps',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
