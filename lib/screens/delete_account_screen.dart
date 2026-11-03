import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../wallet/dex_wallet.dart';
import '../widgets/common.dart';

/// Permanently deletes the account after the person re-enters their password
/// and confirms they understand it can't be undone. Required by the App Store
/// and Google Play for any app that lets people create an account.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _understood = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_form.currentState!.validate() || !_understood) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthController>();
    final wallet = context.read<DexWallet>();
    try {
      await auth.deleteAccount(_password.text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e) {
          ApiException(status: 403) => 'That password is incorrect.',
          ApiException(status: 404 || 405) =>
            'Account deletion isn\'t available yet. Please try again later '
                'or contact support.',
          _ => errorMessage(e),
        };
      });
      return;
    }
    // The account is gone and the app is already heading back to log in.
    // Wiping the wallet keys is best effort: a storage hiccup here must not
    // read as "deletion failed".
    try {
      await wallet.disconnect();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final email = context.select<AuthController, String?>((a) => a.user?.email);
    final hasWallet = context.select<DexWallet, bool>((w) => w.isConnected);

    Widget lost(IconData icon, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.error),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: Space.page,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: scheme.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_remove_rounded,
                    size: 34,
                    color: scheme.error,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'This permanently deletes your account',
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              if (email != null) ...[
                const SizedBox(height: 6),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 28),
              const SectionLabel('You will lose'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                  child: Column(
                    children: [
                      lost(
                        Icons.description_outlined,
                        'All your scripts and chats',
                      ),
                      lost(Icons.movie_outlined, 'Every video you generated'),
                      lost(
                        Icons.workspace_premium_outlined,
                        'Your plan and any videos left on it, with no refund',
                      ),
                      lost(Icons.tune_rounded, 'Your creative preferences'),
                    ],
                  ),
                ),
              ),
              if (hasWallet) ...[
                const SizedBox(height: 16),
                const Notice(
                  tone: Tone.warning,
                  title: 'Save your wallet recovery phrase first',
                  message:
                      'Your Solana wallet will be removed from this phone. '
                      'Without its recovery phrase, any SOL in it is lost for good.',
                ),
              ],
              const SizedBox(height: 24),
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _password,
                obscureText: _hidden,
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Enter your password to confirm'
                    : null,
                onFieldSubmitted: (_) => _delete(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _understood,
                onChanged: (v) => setState(() => _understood = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                activeColor: scheme.error,
                title: const Text(
                  'I understand my account and data can\'t be recovered.',
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: _understood && !_busy ? _delete : null,
                child: _busy
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: scheme.onError,
                        ),
                      )
                    : const Text('Delete my account'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: const Text('Keep my account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
