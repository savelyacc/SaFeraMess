import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../state.dart';
import '../theme.dart';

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

  InputDecoration _dec(Pal pal, String label) => InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: pal.textMuted),
        floatingLabelStyle: TextStyle(color: pal.accent),
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.border, width: 2)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.accent, width: 2)),
      );

  @override
  Widget build(BuildContext context) {
    final pal = app.pal;
    final step2 = register && emailVerify && step == 2;
    final btn = !register ? 'Войти' : step2 ? 'Подтвердить' : emailVerify ? 'Получить код' : 'Зарегистрироваться';
    final inputStyle = TextStyle(fontSize: 17, color: pal.text);
    return Scaffold(
      backgroundColor: pal.sidebarBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA78BFA), Color(0xFF6C5CE7)]),
                      ),
                      child: const Icon(Icons.chat_bubble, size: 54, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Friends Chat', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: pal.text)),
                  const SizedBox(height: 18),
                  if (!step2) ...[
                    TextField(controller: name, style: inputStyle, cursorColor: pal.accent, autocorrect: false, decoration: _dec(pal, 'Ник')),
                    const SizedBox(height: 12),
                    TextField(controller: pass, style: inputStyle, cursorColor: pal.accent, obscureText: true, decoration: _dec(pal, 'Пароль')),
                    if (register && emailVerify) ...[
                      const SizedBox(height: 12),
                      TextField(controller: email, style: inputStyle, cursorColor: pal.accent, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: _dec(pal, 'Gmail (name@gmail.com)')),
                    ],
                    if (register && inviteReq) ...[
                      const SizedBox(height: 12),
                      TextField(controller: invite, style: inputStyle, cursorColor: pal.accent, decoration: _dec(pal, 'Код приглашения')),
                    ],
                  ] else ...[
                    Text('Код отправлен на $regEmail.\nПроверь входящие и «Спам».', textAlign: TextAlign.center, style: TextStyle(color: pal.textMuted, fontSize: 14)),
                    const SizedBox(height: 12),
                    TextField(controller: code, style: inputStyle, cursorColor: pal.accent, keyboardType: TextInputType.number, maxLength: 6, autofocus: true, decoration: _dec(pal, 'Код из письма')),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFE53935), fontSize: 14)),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: busy ? null : _submit,
                      style: FilledButton.styleFrom(backgroundColor: pal.accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(btn, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  if (step2)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: GestureDetector(
                        onTap: resend > 0 || busy ? null : _resendCode,
                        child: Text(resend > 0 ? 'Отправить код ещё раз через $resend с' : 'Отправить код ещё раз', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: resend > 0 ? pal.textMuted : pal.accent)),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: GestureDetector(
                      onTap: busy
                          ? null
                          : () => setState(() {
                                register = !register;
                                step = 1;
                                error = '';
                                _t?.cancel();
                              }),
                      child: Text(register ? 'Уже есть аккаунт? Войти' : 'Нет аккаунта? Зарегистрироваться', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: pal.accent)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: GestureDetector(
                      onTap: _editServer,
                      child: Text('Сервер: ${Uri.tryParse(app.api.base)?.host ?? app.api.base}', textAlign: TextAlign.center, style: TextStyle(color: pal.textMuted, fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
