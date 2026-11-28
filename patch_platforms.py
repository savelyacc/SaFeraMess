"""Прописывает разрешения Android/iOS после `flutter create`. Запускается в CI."""
import pathlib, re

# ---------- Android ----------
m = pathlib.Path('android/app/src/main/AndroidManifest.xml')
if m.exists():
    s = m.read_text(encoding='utf-8')
    perms = ['INTERNET', 'CAMERA', 'RECORD_AUDIO', 'MODIFY_AUDIO_SETTINGS', 'WAKE_LOCK',
             'BLUETOOTH', 'BLUETOOTH_CONNECT', 'VIBRATE', 'POST_NOTIFICATIONS']
    add = ''.join(f'    <uses-permission android:name="android.permission.{p}"/>\n'
                  for p in perms if f'android.permission.{p}"' not in s)
    feat = ('    <uses-feature android:name="android.hardware.camera" android:required="false"/>\n'
            '    <uses-feature android:name="android.hardware.camera.autofocus" android:required="false"/>\n')
    if '<application' in s:
        s = s.replace('<application', add + feat + '    <application', 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="Friends Chat"', s, count=1)
    m.write_text(s, encoding='utf-8')
    print('AndroidManifest patched')

for g in ('android/app/build.gradle', 'android/app/build.gradle.kts'):
    gp = pathlib.Path(g)
    if gp.exists():
        t = gp.read_text(encoding='utf-8')
        t2 = t.replace('flutter.minSdkVersion', '24')   # record/camera/webrtc требуют >= 23
        if t2 != t:
            gp.write_text(t2, encoding='utf-8'); print(g, 'minSdk=24')

# ---------- iOS ----------
p = pathlib.Path('ios/Runner/Info.plist')
if p.exists():
    s = p.read_text(encoding='utf-8')
    keys = {
        'NSCameraUsageDescription': 'Камера нужна для видеозвонков и кружков',
        'NSMicrophoneUsageDescription': 'Микрофон нужен для звонков и голосовых сообщений',
        'NSPhotoLibraryUsageDescription': 'Доступ к фото нужен для выбора аватарки',
    }
    add = ''.join(f'\t<key>{k}</key>\n\t<string>{v}</string>\n' for k, v in keys.items() if k not in s)
    i = s.rindex('</dict>')
    s = s[:i] + add + s[i:]
    s = re.sub(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)', r'\1Friends Chat\2', s)
    p.write_text(s, encoding='utf-8')
    print('Info.plist patched')

pod = pathlib.Path('ios/Podfile')
if pod.exists():
    t = pod.read_text(encoding='utf-8')
    t = re.sub(r"^#?\s*platform :ios, '[0-9.]+'", "platform :ios, '14.0'", t, flags=re.M)
    pod.write_text(t, encoding='utf-8'); print('Podfile iOS 14')
proj = pathlib.Path('ios/Runner.xcodeproj/project.pbxproj')
if proj.exists():
    t = proj.read_text(encoding='utf-8')
    t = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 14.0;', t)
    proj.write_text(t, encoding='utf-8'); print('pbxproj iOS 14')
