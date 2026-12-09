# نسخة الآيفون (iOS) — دليل البناء والنشر

لا يوجد Mac هنا، فالبناء كله في السحابة:
- **GitHub Actions** (`.github/workflows/ios.yml`): بناء غير موقّع للتحقق فقط. مجاني لأن الريبو عام.
- **Codemagic** (`codemagic.yaml`): مساران — `ios-unsigned` للتحقق، و`ios-testflight` للتوقيع والرفع إلى TestFlight.

## ما يلزم صاحب التطبيق
1. **حساب Apple Developer** — 99 دولارًا سنويًا، من developer.apple.com/programs (فردي، بالهوية؛ التفعيل قد يأخذ من يوم إلى يومين).
2. **التطبيق في App Store Connect**: My Apps ← «+» ← New App، المنصة iOS، الاسم «حدق»، اللغة العربية، معرّف الحزمة `dev.waal.hadaq` (يُسجَّل أولًا في Certificates, Identifiers & Profiles ← Identifiers).
3. **مفتاح App Store Connect API**: Users and Access ← Integrations ← App Store Connect API ← «+»، الصلاحية App Manager. احفظ Issuer ID وKey ID وملف `.p8` (يُنزَّل مرة واحدة فقط).
4. **حساب Codemagic** (مجاني، بالدخول عبر GitHub) وربط الريبو `YounisDany/hadaq`.

## الربط في Codemagic
1. Teams ← Integrations ← Developer Portal ← Manage keys ← أضف المفتاح باسم **`hadaq-asc`** (Issuer ID وKey ID وملف p8).
2. Teams ← Code signing identities:
   - iOS certificates ← Generate certificate (نوع Apple Distribution) — يولّده Codemagic بالمفتاح نفسه.
   - iOS provisioning profiles ← Fetch profiles ← App Store لـ `dev.waal.hadaq` (أو أنشئه من بوابة Apple).
3. في `codemagic.yaml` غيّر `APP_STORE_APPLE_ID: 0000000000` إلى رقم «Apple ID» للتطبيق (App Store Connect ← App Information).

## البناء الأول
1. للتحقق بلا حساب Apple: GitHub ← Actions ← «iOS build» ← Run workflow، أو في Codemagic شغّل `ios-unsigned`. الناتج `hadaq-unsigned.ipa` — يثبت أن الكود يُبنى، ولا يُثبَّت على آيفون بلا توقيع.
2. بعد الحساب والربط: Codemagic ← Start new build ← `ios-testflight`. يبني ويوقّع ويرفع، ورقم البناء = آخر رقم في TestFlight + 1، والإصدار من `pubspec.yaml`.
3. بعد دقائق تظهر النسخة في App Store Connect ← TestFlight (قد تطلب «Export Compliance»: أُجيب عنه مسبقًا بـ `ITSAppUsesNonExemptEncryption = false`).
4. الاختبار الداخلي: أضف نفسك ومن تريد (حتى 100 من فريق الحساب) — يصلهم فورًا عبر تطبيق TestFlight.
5. الاختبار الخارجي (حتى 10,000 برابط عام): أنشئ مجموعة، وأضف النسخة، واملأ «What to Test» ومعلومات المراجعة — أول نسخة تمر بمراجعة Beta من Apple (عادة أقل من يوم).

## نقاط تُذكر لمراجعة Apple
- حدق تطبيق صوتي لذوي الإعاقة البصرية؛ الاتصال والرسائل وواتساب تفتح شاشات النظام والمستخدم يؤكد بنفسه.
- الموقع «أثناء الاستخدام» فقط، والبيانات لا تُشارك إلا بموافقة داخل التطبيق.
- يلزم حساب تجريبي؟ لا — لا يوجد تسجيل دخول.
- سياسة الخصوصية: https://hadaq.waal.dev/privacy
