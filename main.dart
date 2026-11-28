import 'package:flutter/material.dart';
import 'call.dart';
import 'screens/auth_screen.dart';
import 'screens/call_overlay.dart';
import 'screens/chats_screen.dart';
import 'state.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  app.call.onNotice = (m) => messengerKey.currentState?.showSnackBar(SnackBar(content: Text(m)));
  runApp(const FriendsChatApp());
}

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6C5CE7), brightness: b),
    );

class FriendsChatApp extends StatefulWidget {
  const FriendsChatApp({super.key});
  @override
  State<FriendsChatApp> createState() => _FriendsChatAppState();
}

class _FriendsChatAppState extends State<FriendsChatApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => app.onLifecycle(state);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp(
        title: 'Friends Chat',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: app.loggedIn ? const ChatsScreen() : const AuthScreen(),
        builder: (context, child) => ListenableBuilder(
          listenable: app.call,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              child ?? const SizedBox.shrink(),
              if (app.call.phase != CallPhase.idle) const Positioned.fill(child: CallOverlay()),
            ],
          ),
        ),
      ),
    );
  }
}
