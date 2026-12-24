// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import '../client.dart';
import '../print_theme.dart';
import 'policy.dart';

class SignInScreen extends StatelessWidget {
  final Widget child;
  const SignInScreen({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: client.auth.authInfoListenable,
    builder: (_, info, _) => info == null
        ? const Access()
        : KeyedSubtree(key: ValueKey(info.authUserId), child: child),
  );
}

enum _Page { login, create, recover, link }

class Access extends StatefulWidget {
  const Access({super.key});
  @override
  State<Access> createState() => _AccessState();
}

class _AccessState extends State<Access> {
  final user = TextEditingController(),
      pass = TextEditingController(),
      confirm = TextEditingController(),
      name = TextEditingController(),
      email = TextEditingController(),
      code = TextEditingController();
  _Page page = _Page.login;
  bool organizer = true, hidden = true, busy = false;
  String? notice;
  UuidValue? link;
  @override
  void dispose() {
    for (final c in [user, pass, confirm, name, email, code]) {
      c.dispose();
    }
    super.dispose();
  }

  void go(_Page next) => setState(() {
    page = next;
    notice = null;
    link = null;
    hidden = true;
    for (final c in [pass, confirm, code]) {
      c.clear();
    }
  });

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      if (page == _Page.recover) {
        await client.account.requestReset(user.text.trim());
        notice = 'Password recovery email is currently unavailable';
        return;
      }
      if (page == _Page.link && link == null) {
        if (!email.text.contains('@')) {
          notice = 'Enter your original email address.';
          return;
        }
        link = await client.account.startLink(email.text);
        notice = link == null
            ? 'Linking is unavailable.'
            : 'Enter your one-time code if you receive one.';
        return;
      }
      if (page != _Page.login) {
        notice = invalidRegistration(
          name.text,
          user.text,
          email.text,
          pass.text,
          confirm.text,
        );
        if (notice != null) return;
        final ok = await client.account.register(
          name.text,
          user.text,
          email.text,
          pass.text,
          confirm.text,
          link,
          code.text.trim(),
        );
        if (!mounted) return;
        if (!ok) {
          notice =
              'Unable to register. Check your details or try another username.';
          link = null;
          return;
        }
        go(_Page.login);
        notice = 'Account ready. Sign in with your username.';
        return;
      }
      final result = await client.account.login(user.text, pass.text);
      if (result == null) {
        notice =
            'Unable to sign in. Check your credentials or try again later.';
        return;
      }
      await client.auth.updateSignedInUser(result);
    } catch (_) {
      notice =
          'Unable to complete this request. Check your connection and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String label,
    TextEditingController c, {
    bool secret = false,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: c,
      enabled: !busy,
      obscureText: secret && hidden,
      autocorrect: false,
      enableSuggestions: !secret,
      textInputAction: c == pass && page == _Page.login
          ? TextInputAction.done
          : TextInputAction.next,
      onSubmitted: c == pass && page == _Page.login ? (_) => submit() : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: c != pass
            ? null
            : IconButton(
                tooltip: hidden ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
      ),
    ),
  );
  Widget route(String label, _Page target) =>
      TextButton(onPressed: busy ? null : () => go(target), child: Text(label));
  Widget form() {
    final login = page == _Page.login,
        recover = page == _Page.recover,
        linking = page == _Page.link;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(switch (page) {
                _Page.login => 'SIGN IN',
                _Page.create => 'CREATE ACCOUNT',
                _Page.link => 'LINK EXISTING ACCOUNT',
                _Page.recover => 'RESET PASSWORD',
              }, style: title.copyWith(fontSize: 40)),
              gap,
              if (login) ...[
                Row(
                  children: [
                    for (final host in [true, false])
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: organizer == host ? ink : paper,
                            foregroundColor: organizer == host ? paper : ink,
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 3,
                            ),
                          ),
                          onPressed: () => setState(() => organizer = host),
                          child: Text(
                            host ? 'Organizer login' : 'Employee login',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                gap,
                Text(
                  organizer
                      ? 'Manage events you host.'
                      : 'Open your assigned events and tasks.',
                ),
                gap,
              ],
              if (linking) ...[
                const Text(
                  'For accounts previously accessed by email code. Verify your original address to keep your events.',
                ),
                gap,
                if (link == null)
                  field('Original email', email)
                else
                  field('One-time code', code),
              ],
              if (!linking || link != null) ...[
                if (!login && !recover) field('Full name', name),
                field(
                  recover ? 'Username or recovery email' : 'Username',
                  user,
                  hint: login ? 'Username or existing account email' : null,
                ),
                if (page == _Page.create)
                  field('Contact email (optional)', email),
                if (!recover)
                  field(
                    'Password',
                    pass,
                    secret: true,
                    hint: login ? null : '12–256 characters',
                  ),
                if (!recover && !login)
                  field('Confirm password', confirm, secret: true),
              ],
              if (notice != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(notice!, style: const TextStyle(color: alert)),
                ),
                gap,
              ],
              if (busy) const LinearProgressIndicator(),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(switch (page) {
                  _Page.login => 'Sign in',
                  _Page.create => 'Create account',
                  _Page.link =>
                    link == null ? 'Request verification code' : 'Link account',
                  _Page.recover => 'Request password reset',
                }),
              ),
              if (login) ...[
                route('Forgot password?', _Page.recover),
                const Divider(),
                route('Link an existing email-code account', _Page.link),
                route('Create an account', _Page.create),
              ] else
                route('Back to sign in', _Page.login),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      if (box.maxWidth >= 900) {
        return Row(
          children: [
            const Expanded(flex: 11, child: Poster()),
            Expanded(flex: 10, child: form()),
          ],
        );
      }
      return Column(
        children: [
          if (box.maxHeight > 500)
            const SizedBox(height: 128, child: Poster(compact: true)),
          Expanded(child: form()),
        ],
      );
    },
  );
}
