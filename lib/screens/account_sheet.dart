import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../state/providers.dart';

Future<void> showAccountSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _AccountSheet(),
  );
}

class _AccountSheet extends ConsumerStatefulWidget {
  const _AccountSheet();

  @override
  ConsumerState<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<_AccountSheet> {
  bool _isWorking = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: user == null
          ? Text(appText(context, 'Sign in to manage your CostPilot account.'))
          : SingleChildScrollView(
              child: _buildAccount(user.email),
            ),
    );
  }

  Widget _buildAccount(String? email) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          appText(context, 'Account'),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(email ?? appText(context, 'Signed in')),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isWorking ? null : _syncNow,
          icon: const Icon(Icons.sync_rounded),
          label: Text(appText(context, 'Sync now')),
        ),
        OutlinedButton.icon(
          onPressed: _isWorking ? null : _importDeviceData,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: Text(appText(context, 'Import device data')),
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            appText(context, _message!),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: _isWorking ? null : _signOut,
          child: Text(appText(context, 'Sign out')),
        ),
      ],
    );
  }

  Future<bool> _confirmImport(int transactionCount) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(appText(context, 'Import device data?')),
            content: Text(
              appText(
                context,
                'Upload {count} locally saved transactions and this device’s budget limits to your account? Matching records will be updated. This may include demo entries from an older app version; only import if these records belong to you.',
                values: {'count': transactionCount},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(appText(context, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(appText(context, 'Import and sync')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _syncNow() async {
    setState(() {
      _isWorking = true;
      _message = null;
    });
    try {
      await ref.read(financeProvider.notifier).refreshCloud();
      if (mounted) setState(() => _message = 'Cloud data is up to date.');
    } catch (error) {
      if (mounted) setState(() => _message = _displayError(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _importDeviceData() async {
    final localState = ref.read(financeProvider.notifier).guestSnapshot();
    final shouldImport = await _confirmImport(localState.transactions.length);
    if (!shouldImport) return;

    setState(() {
      _isWorking = true;
      _message = null;
    });
    try {
      await ref.read(financeProvider.notifier).importGuestData();
      if (mounted) setState(() => _message = 'Device data imported.');
    } catch (error) {
      if (mounted) setState(() => _message = _displayError(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _isWorking = true;
      _message = null;
    });
    try {
      await ref.read(supabaseClientProvider).auth.signOut();
      await ref.read(financeProvider.notifier).switchToGuest();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _message = _displayError(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _displayError(Object error) =>
      error.toString().replaceFirst('Bad state: ', '');
}
