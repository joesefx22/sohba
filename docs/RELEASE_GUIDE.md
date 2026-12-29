# دليل الإصدار والتحديثات التلقائية — Sohba Release Guide

تطبيق **صحبة** (`com.sohba.app`) يبني ملفات الـ APK الموقّعة تلقائيًا عبر **GitHub Actions**، ينشرها على **GitHub Releases**، ويسجّل الإصدار الجديد في جدول `public.app_versions` على **Supabase** ليظهر إشعار التحديث داخل التطبيق فورًا للمستخدمين.

---

## 1. إعداد مفتاح التوقيع مرة واحدة فقط (One-Time Keystore Setup — Windows PowerShell)

> ⚠️ **تحذير أمني مهم جدًا:**
> - احتفظ بنسخة احتياطية آمنة من `upload-keystore.jks` وكلمات المرور (فقدان المفتاح يمنع تثبيت أي تحديث مستقبلي فوق التطبيق المثبت).
> - **لا تقم أبدًا** برفع `upload-keystore.jks` أو `android/key.properties` إلى Git (تمت إضافتهما بالفعل إلى `.gitignore`).

نفّذ الأمرين التاليين في **PowerShell** (استبدل كلمات المرور القوية بقيمك الخاصة، وتجنب استخدام `\` داخل كلمة المرور):

```powershell
# 1) إنشاء مفتاح التوقيع (مرة واحدة فقط)
keytool -genkeypair -v `
  -keystore "$HOME\sohba-upload-keystore.jks" `
  -storetype JKS `
  -keyalg RSA -keysize 2048 -validity 10000 `
  -alias upload `
  -storepass "CHANGE_ME_STORE_PASSWORD" `
  -keypass "CHANGE_ME_KEY_PASSWORD" `
  -dname "CN=Sohba App, OU=Mobile, O=Sohba, L=Cairo, S=Cairo, C=EG"

# 2) تحويل المفتاح إلى Base64 ونسخه مباشرة إلى الحافظة (Clipboard)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\sohba-upload-keystore.jks")) | Set-Clipboard
Write-Host "Copied ANDROID_KEYSTORE_BASE64 to clipboard!"
```

*(اختياري للبناء المحلي الموقّع)*: لا تحتاج `android/key.properties` للتطوير المحلي — أوامر `flutter run` و `flutter build apk` تعمل تلقائيًا بتوقيع Debug محليًا مع طباعة تحذير Gradle واضح، بينما يرفض GitHub Actions البناء أو النشر بدون أسرار التوقيع الحقيقية.

---

## 2. أسرار GitHub المطلوبة (GitHub Repository Secrets)

اذهب إلى: **GitHub Repository → Settings → Secrets and variables → Actions → New repository secret** وأضف الأسرار التالية:

| Secret Name | Required | Description / الوصف |
| --- | :---: | --- |
| `ANDROID_KEYSTORE_BASE64` | ✅ | محتوى ملف `upload-keystore.jks` مشفّرًا بـ Base64 (من الأمر أعلاه) |
| `KEYSTORE_PASSWORD` | ✅ | كلمة مرور الـ Keystore (`-storepass`) |
| `KEY_PASSWORD` | ✅ | كلمة مرور المفتاح (`-keypass`) |
| `KEY_ALIAS` | ✅ | اسم الـ Alias المستخدم عند الإنشاء (مثل `upload`) |
| `SUPABASE_URL` | ✅ | رابط مشروع Supabase (مثل `https://updsclkuglvdxllhptru.supabase.co`) |
| `SUPABASE_SERVICE_ROLE_KEY` | ✅ | مفتاح `service_role` السري من Supabase (للإدراج في `public.app_versions`) |
| `SUPABASE_ANON_KEY` | اختياري | مفتاح `sb_publishable_*` / `anon` (لتجاوز القيمة الافتراضية في `EnvConfig` إن رغبت) |

---

## 3. نشر تحديث جديد (How to Publish a New Release)

### الطريقة الأولى: عبر Git Tag (أمران فقط)

```powershell
git tag -a v1.0.1 -m "تحسين الأداء وإصلاح إشعارات الأذان"
git push origin v1.0.1
```

- يمكنك أيضًا استخدام Tag بسيط بدون رسالة:
  ```powershell
  git tag v1.0.1
  git push origin v1.0.1
  ```
- لإجبار المستخدمين على التحديث عبر Tag، أضف `[force]` داخل رسالة الـ Tag:
  ```powershell
  git tag -a v1.0.2 -m "[force] تحديث مهم لمزامنة البيانات"
  git push origin v1.0.2
  ```

### الطريقة الثانية: يدويًا من واجهة GitHub Actions

1. افتح تبويب **Actions** في المستودع.
2. اختر **Release Signed Android APK** ثم اضغط **Run workflow**.
3. أدخل:
   - `version`: رقم الإصدار بدون `v` (مثل `1.0.1`)
   - `release_notes`: ملاحظات التحديث بالعربية التي ستظهر للمستخدم
   - `force_update`: `true` للتحديث الإلزامي أو `false` للتحديث الاختياري

---

## 4. ما يحدث تلقائيًا عند كل إصدار

1. فحص الكود والاختبارات (`flutter pub get`, `flutter analyze`, `flutter test`).
2. فك تشفير الـ Keystore والتحقق من صحته وتوليد `android/key.properties`.
3. بناء APK موقّع (`sohba-v<VERSION>.apk`) مع التحقق من عدم استخدام شهادة Debug.
4. إنشاء **GitHub Release** وإرفاق `sohba-v<VERSION>.apk`.
5. تسجيل/تحديث سجل الإصدار في `public.app_versions` على Supabase بالأعمدة التالية:
   - `platform`: `"android"`
   - `version`: `"<VERSION>"`
   - `version_code`: رقم البناء التصاعدي (`int`)
   - `download_url`: `https://github.com/<owner>/<repo>/releases/download/v<VERSION>/sohba-v<VERSION>.apk`
   - `release_notes`: ملاحظات الإصدار (JSON مشفّر بأمان عبر `jq`)
   - `force_update`: `true` / `false`
