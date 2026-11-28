/// PAGE: AuthPage
/// Sign-in / create-account form wired to AuthController.
/// Used by app.dart whenever no player is signed in.
library;

import 'package:material_ui/material_ui.dart';

import '../../controllers/auth_controller.dart';
import '../templates/auth_template.dart';

/// Owns the three text fields and the inline validation messages.
class AuthPage extends StatefulWidget {
  /// Creates the form around the shared auth controller.
  const AuthPage({super.key, required this.controller});

  /// Key for the email field.
  static const Key emailKey = Key('auth-email');

  /// Key for the password field.
  static const Key passwordKey = Key('auth-password');

  /// Key for the username field, only shown when creating an account.
  static const Key usernameKey = Key('auth-username');

  /// Key for the single primary button.
  static const Key submitKey = Key('auth-submit');

  /// Key for the Sign In / Create Account switch.
  static const Key switchModeKey = Key('auth-switch-mode');

  /// Key for the server error line.
  static const Key errorKey = Key('auth-error');

  /// Controller that owns the session and the friendly error message.
  final AuthController controller;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

/// Holds the typed values, the mode toggle and the field errors.
class _AuthPageState extends State<AuthPage> {
  /// Usernames are 3-20 letters, numbers or underscores (PRD rule).
  static final RegExp _usernamePattern = RegExp(r'^[A-Za-z0-9_]{3,20}$');

  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _username = TextEditingController();

  bool _isCreatingAccount = false;
  bool _isPasswordHidden = true;
  String? _emailError;
  String? _passwordError;
  String? _usernameError;

  @override
  void dispose() {
    // 1. Every controller must be released with the page.
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Listening to the controller repaints the busy and error states.
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? child) => AuthTemplate(
        form: _buildForm(context),
        footer: _buildFooter(context),
      ),
    );
  }

  /// Email, password, the optional username, the error and the submit button.
  Widget _buildForm(BuildContext context) {
    final AuthController controller = widget.controller;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String? error = controller.errorMessage;

    // 1. Email and password exist in both modes.
    // 2. Create Account adds the username the database trigger copies.
    // 3. The server error line and the single primary action close the card.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: AuthPage.emailKey,
          controller: _email,
          enabled: !controller.isBusy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Email',
            errorText: _emailError,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: AuthPage.passwordKey,
          controller: _password,
          enabled: !controller.isBusy,
          obscureText: _isPasswordHidden,
          textInputAction: TextInputAction.done,
          onSubmitted: (String value) => _submit(),
          decoration: InputDecoration(
            labelText: 'Password',
            errorText: _passwordError,
            suffixIcon: IconButton(
              tooltip: _isPasswordHidden ? 'Show password' : 'Hide password',
              onPressed: () =>
                  setState(() => _isPasswordHidden = !_isPasswordHidden),
              icon: Icon(
                _isPasswordHidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        if (_isCreatingAccount) ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            key: AuthPage.usernameKey,
            controller: _username,
            enabled: !controller.isBusy,
            maxLength: 20,
            decoration: InputDecoration(
              labelText: 'Username',
              hintText: '3-20 letters, numbers or _',
              counterText: '',
              errorText: _usernameError,
            ),
          ),
        ],
        if (error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            error,
            key: AuthPage.errorKey,
            softWrap: true,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: scheme.error,
            ),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          key: AuthPage.submitKey,
          onPressed: controller.isBusy ? null : _submit,
          child: controller.isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_isCreatingAccount ? 'Create account' : 'Sign in'),
        ),
      ],
    );
  }

  /// The mode switch plus one sentence about the username.
  Widget _buildFooter(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // 1. One tap swaps between signing in and creating an account.
    final String label = _isCreatingAccount
        ? 'Already have an account? Sign in'
        : 'New here? Create an account';

    // 2. Clearing the errors keeps a stale message off the new mode.
    return Column(
      children: <Widget>[
        TextButton(
          key: AuthPage.switchModeKey,
          onPressed: widget.controller.isBusy
              ? null
              : () => setState(() {
                  _isCreatingAccount = !_isCreatingAccount;
                  _clearErrors();
                }),
          child: Text(label),
        ),
        Text(
          'Your username is shown to your opponent on every lobby card.',
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: 11.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Validates every field, then calls the matching controller method.
  Future<void> _submit() async {
    // 1. Nothing leaves the device until the fields are legal.
    if (!_validate()) {
      return;
    }

    // 2. A previous server error must not survive a new attempt.
    widget.controller.clearError();

    // 3. Create Account adds the username; Sign In only needs the password.
    if (_isCreatingAccount) {
      await widget.controller.signUp(
        email: _email.text,
        password: _password.text,
        username: _username.text,
      );
    } else {
      await widget.controller.signIn(
        email: _email.text,
        password: _password.text,
      );
    }
  }

  /// Checks the three fields and stores the messages shown under them.
  bool _validate() {
    // 1. Trim first so stray spaces never decide a validation result.
    final String email = _email.text.trim();
    final String password = _password.text;
    final String username = _username.text.trim();

    // 2. The email needs an @ with something on both sides.
    String? emailError;
    if (email.isEmpty) {
      emailError = 'Enter your email address.';
    } else if (!email.contains('@') ||
        email.startsWith('@') ||
        email.endsWith('@')) {
      emailError = 'Enter a valid email such as soldier@example.com.';
    }

    // 3. Supabase rejects anything shorter than six characters.
    String? passwordError;
    if (password.length < 6) {
      passwordError = 'Passwords need at least 6 characters.';
    }

    // 4. The PRD username rule only applies while creating an account.
    String? usernameError;
    if (_isCreatingAccount && !_usernamePattern.hasMatch(username)) {
      usernameError = 'Use 3-20 letters, numbers or underscores.';
    }

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _usernameError = usernameError;
    });
    return emailError == null && passwordError == null && usernameError == null;
  }

  /// Clears the three inline messages when the mode changes.
  void _clearErrors() {
    _emailError = null;
    _passwordError = null;
    _usernameError = null;
  }
}
