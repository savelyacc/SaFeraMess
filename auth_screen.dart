import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../state.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController();
  final pass = TextEditingController();
  final invite = TextEditingController();
  final email = TextEditingController();
  final code = TextEditingController();
  bool register = false;
  int step = 1;
  bool busy = false;
  String error = '';
  bool emailVerify = false;
  bool inviteReq = true;
  String regEmail = '';
  int resend = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    try {
      final c = await app.fetchConfig();
      if (!mounted) return;
      setState(() {
        emailVerify = c['emailVerify'] == true;
        inviteReq = c['invite'] != false;
      });
    } catch (_) {}
  }

  void _startResend(int sec) {
    _t?.cancel();
    setState(() => resend = sec);
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => resend = resend > 0 ? resend - 1 : 0);
      if (resend == 0) t.cancel();
    });
  }

  Future<void> _submit() async {
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (!register) {
        await app.login(name.text.trim(), pass.text);
      } else if (!emailVerify) {
        await app.registerPlain(name.text.trim(), pass.text, invite.text.trim());
      } else if (step == 1) {
        final s = await app.registerStart(name.text.trim(), pass.text, invite.text.trim(), email.text.trim());
        regEmail = email.text.trim();
        code.clear();
        if (mounted) setState(() => step = 2);
        _startResend(s);
      } else {
        await app.registerVerify(regEmail, code.text.trim());
      }
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Ошибка. Попробуй ещё раз';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _resendCode() async {
    if (resend > 0 || busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final s = await app.registerStart(name.text.trim(), pass.text, invite.text.trim(), regEmail);
      _startResend(s);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Ошибка';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _editServer() async {
    final c = TextEditingController(text: app.api.base);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Адрес сервера'),
        content: TextField(controller: c, keyboardType: TextInputType.url, autocorrect: false),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Сохранить')),
        ],
      ),
    );
    if (r != null) {
      await app.setServer(r);
      _loadConfig();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final step2 = register && emailVerify && step == 2;
    final btn = !register ? 'Войти' : step2 ? 'Подтвердить' : emailVerify ? 'Получить код' : 'Зарегистрироваться';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.chat_bubble_rounded, size: 72, color: cs.primary),
                  const SizedBox(height: 8),
                  Text('Friends Chat', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 24),
                  if (!step2) ...[
                    TextField(controller: name, decoration: const InputDecoration(labelText: 'Ник', border: OutlineInputBorder()), autocorrect: false),
                    const SizedBox(height: 12),
                    TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль', border: OutlineInputBorder())),
                    if (register && emailVerify) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: 'Gmail (name@gmail.com)', border: OutlineInputBorder()),
                      ),
                    ],
                    if (register && inviteReq) ...[
                      const SizedBox(height: 12),
                      TextField(controller: invite, decoration: const InputDecoration(labelText: 'Код приглашения', border: OutlineInputBorder())),
                    ],
                  ] else ...[
                    Text('Код отправлен на $regEmail.\nПроверь входящие и «Спам».', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      autofocus: true,
                      decoration: const InputDecoration(labelText: 'Код из письма', border: OutlineInputBorder()),
                    ),
                  ],
                  if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error, style: TextStyle(color: cs.error), textAlign: TextAlign.center)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(btn),
                  ),
                  if (step2)
                    TextButton(
                      onPressed: resend > 0 || busy ? null : _resendCode,
                      child: Text(resend > 0 ? 'Отправить код ещё раз через $resend с' : 'Отправить код ещё раз'),
                    ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              register = !register;
                              step = 1;
                              error = '';
                              _t?.cancel();
                            }),
                    child: Text(register ? 'Уже есть аккаунт? Войти' : 'Нет аккаунта? Зарегистрироваться'),
                  ),
                  TextButton(onPressed: _editServer, child: Text('Сервер: ${Uri.tryParse(app.api.base)?.host ?? app.api.base}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
