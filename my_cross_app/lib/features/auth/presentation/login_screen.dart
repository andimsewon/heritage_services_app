import 'package:flutter/material.dart';
import 'package:my_cross_app/core/ui/widgets/ambient_background.dart';
import 'package:my_cross_app/core/ui/widgets/yellow_nav_button.dart';
import 'package:my_cross_app/features/dashboard/presentation/home_screen.dart';

class LoginScreen extends StatefulWidget {
  static const route = '/login';

  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  static const _devAdminId = 'admin@heritage.local';
  static const _devAdminPw = 'admin123!';

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _tryLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _loading = true);
    final ok = _id.text.trim() == _devAdminId && _pw.text == _devAdminPw;
    await Future.delayed(const Duration(milliseconds: 250));

    if (!mounted) {
      return;
    }

    setState(() => _loading = false);

    if (ok) {
      Navigator.pushReplacementNamed(context, HomeScreen.route);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Login failed. Check the demo administrator account.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goDemo = () => Navigator.pushReplacementNamed(context, HomeScreen.route);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AmbientBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Heritage Monitor', style: theme.textTheme.headlineSmall),
                            const SizedBox(height: 8),
                            Text(
                              'Survey access',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: _id,
                              decoration: const InputDecoration(
                                labelText: 'ID',
                                hintText: 'admin@heritage.local',
                              ),
                              validator: (v) =>
                                  (v == null || v.isEmpty) ? 'Enter your ID.' : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _pw,
                              obscureText: _obscure,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                suffixIcon: IconButton(
                                  tooltip: _obscure ? 'Show' : 'Hide',
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                ),
                              ),
                              validator: (v) => (v == null || v.isEmpty)
                                  ? 'Enter your password.'
                                  : null,
                              onFieldSubmitted: (_) => _tryLogin(),
                            ),
                            const SizedBox(height: 24),
                            if (_loading)
                              const Center(
                                child: SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              YellowNavButton(
                                label: 'Log In',
                                onTap: _tryLogin,
                              ),
                            const SizedBox(height: 12),
                            TextButton.icon(
                              onPressed: goDemo,
                              icon: const Icon(Icons.door_front_door_outlined),
                              label: const Text('Continue without login'),
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4F6FB),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Demo Account', style: theme.textTheme.titleSmall),
                                  const SizedBox(height: 4),
                                  SelectableText(
                                    'ID  admin@heritage.local\nPW  admin123!',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
