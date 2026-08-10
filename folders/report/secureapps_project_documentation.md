# SecureApps (testTool) — ملف توثيق شامل للمشروع

> آخر تحديث: 10 أغسطس 2026 — مُجمّع من كل جلسات العمل والمراجعات السابقة.
> الهدف من هذا الملف: مرجع واحد شامل لحالة المشروع الحالية، ما تم إنجازه، المشاكل المكتشفة، والقرارات المفتوحة التي تحتاج حسماً.

---

## 1. نظرة عامة على المشروع

**الاسم:** SecureApps (اسم الكود الداخلي: `testTool`)
**النوع:** تطبيق سطح مكتب (Flutter Desktop) لفحص أمان مشاريع Flutter
**المسار المحلي:** `d:/Idea-SAAS/testtool`
**اللغة/الإطار:** Dart / Flutter، مع إدارة حالة عبر Riverpod، وحقن اعتماديات عبر `di.dart`

### الهدف الجوهري (Core Value Proposition)
أداة تفحص مجلد مشروع Flutter أو ملف APK/AAB/IPA وتُخرج تقييماً أمنياً موحّداً وقابلاً للثقة، مع **شفافية كاملة** حول ما تم فحصه فعلياً وما لم يُفحص (بسبب غياب أدوات خارجية).

**القرار الوحيد الذي يجب أن تجيب عنه الشاشة الرئيسية:**
> "هل هذا المشروع آمن وجاهز للنشر (Release-Ready) أم يحتاج مراجعة؟"

### المستخدمون المستهدفون
- مطور Flutter فردي أو فريق صغير يريد فحصاً سريعاً قبل الإصدار.
- مهندس أمان (AppSec) يراجع مشاريع متعددة ويحتاج تقارير قابلة للمشاركة (PDF/SARIF).
- خط أنابيب CI/CD يحتاج قراراً آلياً (fail/pass) دون تدخل بشري.

---

## 2. الأركان الخمسة المغطاة (10 محركات فحص)

الأداة تغطي نظرياً الأركان الخمسة العالمية لأمن التطبيقات: **SAST + SCA + MAST + RASP + DAST**.

| الركن | المحركات | الاعتمادية الخارجية | ملاحظة الدقة |
|---|---|---|---|
| **SCA** | `ScaPubspecScanner`, `LicenseCheckScanner` | صفر (يستعلم من OSV.dev API مباشرة) | يقرأ `pubspec.lock` فعلياً، كاش 24 ساعة |
| **SAST** | `DartAnalyzerScanner` (29+ قاعدة), `SemgrepScanner` | Semgrep يحتاج تثبيت CLI خارجي، ودعمه لـ Dart لسه تجريبي (Experimental) | DartAnalyzerScanner يبني AST حقيقي عبر `package:analyzer` |
| **MAST** | `ProjectManifestScanner`, `PermissionCrossRefScanner`, `ApktoolScanner`, `MobsfScanner` | Apktool/aapt يحتاجان تثبيت يدوي، MobSF يحتاج سيرفر منفصل شغال | يفحص `AndroidManifest.xml`, `Info.plist`, ويطابق الصلاحيات مع الاستخدام الفعلي في كود Dart |
| **RASP** | `RaspAuditRule`, `ScreenPrivacyRule` | صفر | **تدقيق وجود** حزم الحماية (freerasp) فقط، وليس حماية فعلية مباشرة |
| **DAST Lite** | `NetworkSecurityProberScanner` | يحتاج اتصال إنترنت فعلي | **مهم:** يفحص جانب السيرفر (server-side TLS config)، وليس Client-side Certificate Pinning الفعلي للتطبيق وهو شغال |

### قواعد DAST Lite الثلاث (بعد إعادة التسمية للدقة العلمية)
- `VBY-DAST-001`: **Server-Side TLS & Transport Security Configuration Probe** (لا يدّعي فحص client-side pinning)
- `VBY-DAST-002`: Cleartext Traffic Leakage (كشف اتصالات HTTP غير مشفرة فعلياً وقت التشغيل)
- `VBY-DAST-003`: Missing HSTS Header (تدقيق فعلي لاستجابة السيرفر)

### إحصائية مهمة (Dart/Pub ecosystem)
قاعدة بيانات OSV.dev تغطي Dart/Pub كـ ecosystem رسمي، لكن عدد الثغرات المسجلة قليل نسبياً (حوالي 9 من أصل +55,000 حزمة منشورة على pub.dev)، مقارنة بلغات أخرى مثل npm أو PyPI.

---

## 3. سياسة "الفحص الجزئي الشفاف" (Graceful Degradation)

من أهم القرارات المعمارية في المشروع: **إذا غابت أداة خارجية (Semgrep, Apktool, MobSF)، لا يتوقف الفحص بالكامل**، بل:
1. يُسجَّل تحذير شفاف في `ScanLog`.
2. يكمل الفحص بالمحركات المتاحة (الحد الأدنى 7 من أصل 10).
3. تظهر شارة **"Partial (X/10 engines active)"** بوضوح في:
   - الشاشة الرئيسية (HomeScreen) — badge برتقالي.
   - تقرير الـ PDF التنفيذي — قسم `CONDITIONAL / SKIPPED` مع سبب التجاوز الدقيق.
   - (يُنصح بالتأكد من ظهورها أيضاً في SARIF ورد MCP `list_findings`).

**تصنيف الاعتماديات:**
- **7 محركات Zero-Dependency** تعمل دائماً: SCA×2, SAST (DartAnalyzer), Manifest, PermissionCrossRef, HostAudit, DAST Lite.
- **3 محركات Conditional**: Semgrep, Apktool, MobSF — تحتاج تثبيت/تشغيل يدوي على جهاز المستخدم.

---

## 4. طبقة التسليم والتكامل (Delivery Layer)

### التصدير
- **PDF**: تقرير تنفيذي متعدد الصفحات، محصّن من مشاكل الـ deadlock على macOS ومشاكل توزيع الصفحات (MultiPage overflow).
- **HTML / JSON**: تصدير إضافي للنتائج.
- **SARIF**: متوافق مع معايير GitHub Code Scanning:
  - `security-severity` كأرقام معتمدة (Critical=9.0, High=7.5, Medium=5.0, Low=2.0, Info=1.0).
  - مسارات نسبية (`artifactLocation.uri`) وليست مطلقة.
  - قيم `level` محصورة في 3 قيم رسمية (`error`, `warning`, `note`).

### تحذير تقني مهم بخصوص SARIF (منذ 21-22 يوليو 2025)
GitHub CodeQL Action **لا يدعم رفع أكثر من run واحد بنفس `category`** في نفس ملف SARIF — هذا يُفشل خطوة الرفع بالكامل (Hard Failure)، وليس مجرد تجاهل صامت. **الإجراء الوقائي المطلوب:** إضافة `category` صريح في كل خطوة `upload-sarif`:
```yaml
- uses: github/codeql-action/upload-sarif@v3
  with:
    sarif_file: results.sarif
    category: secureapps-unified-scan
```
**حالة التنفيذ:** لم يُؤكَّد بعد أن هذا السطر أُضيف فعلياً لملف `security_scan.yml`.

### CI/CD
- أمر CLI: `dart run bin/secureapps.dart scan --target=. --fail-below=70`
- ملف GitHub Actions workflow جاهز للنسخ المباشر.

### خادم MCP (Model Context Protocol)
- 6 أدوات متخصصة (`run_scan`, `list_findings`, `explain_issue`, `suggest_fix`, `check_dependency`, `check_host` تقريباً) لربط أي AI Agent ببيئة الفحص.
- تكامل حديث مع `mcp_toolkit` (v3.0.0) من Arenukvern لتفعيل أدوات فحص الواجهة الحية (`fmt_get_screenshots`, `fmt_capture_ui_snapshot`, `fmt_navigate`, `fmt_get_app_errors`) — **ملاحظة:** التقاط screenshots PNG الفعلي غير مدعوم على Windows حالياً بدون app permission bridge؛ تم استخدام Semantic Snapshots + Widget Tree كبديل.

---

## 5. مشاكل حقيقية اكتُشفت أثناء الاختبار الفعلي (من فحص حقيقي على مشروع `road_to_gana`)

### 5.1 مشكلة تصنيف النتائج (الأهم على الإطلاق)
فحص حقيقي أظهر **358 finding إجمالي**، لكن:
- 0 Critical, 1 High فقط, والباقي:
- **178 finding من فئة "UI/UX"** (كلها بعنوان متكرر "Tap target too small (height=8)")
- **158 finding من فئة "Dependency CVE"** لكنها كلها فعلياً "Unknown license" (`VBY-LIC-001`) وليست ثغرات CVE حقيقية — **الاسم مضلل**.
- يعني **94% من النتائج ليست أماناً حقيقياً**، وهذا يُغرق النتائج الأمنية الفعلية (9 findings فقط) وسط ضجيج بصري ضخم.

**القرار المطلوب (مفتوح، لم يُحسم بعد):**
- فصل تبويب "Security" عن "Quality & Compliance" بشكل قاطع في `ResultsScreen`.
- إعادة تسمية تصنيف "Dependency CVE" ليصبح تصنيفين منفصلين: "License Issues" و"CVE Vulnerabilities".
- إعادة النظر هل فحص UI/UX (Tap target size) يجب أن يبقى ضمن أداة أمنية أصلاً، أم هذا امتداد بعيد عن الهدف الجوهري (scope creep).

### 5.2 مشكلة Encoding (Mojibake)
نص "em dash" (—) يظهر كـ `â€"` في شاشة Settings (رسائل "Missing — install: ..."). هذا نمط كلاسيكي لمشكلة ترميز UTF-8/Latin-1. **يُنصح بفحص كل الملفات** التي تحتوي حروف Unicode خاصة، وليس فقط شاشة الإعدادات، لأن هذا قد يظهر أيضاً في تقارير PDF/MCP المُصدَّرة للعملاء.

### 5.3 مشكلة OSV Cache Lock (مُصلحة)
```
Unhandled Exception: PathAccessException: Cannot delete file, path = 'osv_cache_v1.hive'
```
**السبب:** Hive يحتفظ بالـ handle رغم محاولة الحذف اليدوي.
**الحل المطبق:** ثلاث طبقات دفاع في `di.dart`: `OsvCache.open()` عادي → `Hive.deleteBoxFromDisk()` → `OsvCache.openFresh()` كـ fallback.

### 5.4 مشاكل واجهة أخرى مكتشفة
- زر Theme toggle بدون `semanticsLabel` (مشكلة accessibility).
- `ScanProgressScreen`, `ResultsScreen`, `InspectorScreen` صعبة الوصول للاختبار المباشر بدون بيانات حقيقية (تحتاج mock data لتسهيل التطوير في Debug mode).
- `InspectorScreen` تبويبات "AI" و"Network" و"HTML Report" تظهر فارغة تماماً بدون توجيه واضح للمستخدم عند عدم الإعداد (لا مزود AI مُهيأ، لا proxy شغال).
- Widget Tree tab يتطلب من المستخدم لصق VM Service URL يدوياً — معقّد لمستخدم غير تقني.

---

## 6. العمل المُنجز على واجهة المستخدم (UI/UX)

### حالة سابقة (قبل المراجعة)
تصميم بسيط وظيفي لكن غير متسق مع معايير SaaS العالمية.

### الفلسفة التصميمية المعتمدة (Linear / Vercel / Stripe style)
1. **Dark-first**: الوضع الداكن هو الافتراضي.
2. **Quiet Chrome, High Density**: أقصى 3 عناصر بصرية رئيسية فوق الطية، تسلسل هرمي بالخط لا بالألوان الزخرفية.
3. **Progressive Disclosure**: ملخص أولاً، تفاصيل عند الطلب (لا تُعرض 358 finding دفعة واحدة).
4. **الألوان للحالة فقط**: أحمر/برتقالي/أخضر تُحجز حصرياً للتنبيهات الأمنية.
5. **تصميم كل الحالات**: فارغة (أول استخدام)، تحميل، جزئية، خطأ — بنفس عناية الحالة المكتملة.

### مخرجات تصميمية أُنتجت (ملفات HTML تفاعلية للمراجعة، خارج الكود الفعلي)
1. **`secureapps_design_plan.md`**: خطة كاملة (رؤية، مستخدمون، أركان، أسئلة مفتوحة، roadmap مصغّر).
2. **`secureapps_mockup.html`**: محاكاة كاملة لكل الشاشات الخمس بنمط SPA (تبديل بين الشاشات بالنقر).
3. **`secureapps_wizard_flow.html`**: نمط مختلف — تجربة **Step Wizard** تفاعلية بـ 5 خطوات فعلية (Choose Target → Configure Scan → Review → Scanning → Result)، مع محاكاة حية لتقدم كل محرك، وتفريق واضح بين النتائج الأمنية والجودة/الترخيص في شاشة النتيجة النهائية.

### أدوات خارجية استُخدمت للمعاينة
- **Google Stitch** (عبر MCP) لتوليد تصاميم UI بالذكاء الاصطناعي، تمت مراجعة عدة شاشات منه (مثل HomeScreen بنمط "ENTERPRISE PRECISION").
- **dart-mcp-server / mcp_toolkit** (Arenukvern) لالتقاط لقطات حية من التطبيق وهو يعمل فعلياً.

---

## 7. القرار الاستراتيجي المفتوح: نطاق المشروع (Scope)

تم رصد نمط **Feature Creep** واضح عبر الجلسات: البداية كانت "فحص مجلد Flutter بسيط"، وتوسعت تدريجياً لتشمل MCP Server، PDF/HTML/SARIF export، CI/CD integration، DAST Lite، وتفاصيل UI متقدمة (Partial Scan badges في 3 أماكن).

**السؤال الأساسي غير المحسوم بعد:**
> هل الهدف النهائي هو "أداة فحص مجلد Flutter بسيطة ودقيقة"، أم "منصة أمان شاملة (Platform)"؟

| لو الهدف "أداة فحص بسيطة" | لو الهدف "منصة شاملة" |
|---|---|
| التركيز على تقليل False Positives وتحسين الـ29 قاعدة الموجودة | الاستمرار في توسيع MCP + CI/CD + DAST + Export |
| تقليل الاعتماديات الخارجية | توسيعها أكثر (المزيد من الأدوات المتكاملة) |
| هدف: دقة أعلى | هدف: تغطية أوسع |

---

## 8. الأسئلة المفتوحة التي تحتاج قراراً صريحاً

- [ ] هل نفصل تبويب "Security" عن "Quality & Compliance" في ResultsScreen؟ (موصى به بشدة)
- [ ] هل يبقى فحص UI/UX (Tap target size) ضمن الأداة، أم يُنقل/يُلغى لأنه خارج نطاق "الأمان"؟
- [ ] هل نطلق مسارين للمنتج: Free/Local (7 محركات بدون اعتماديات) مقابل Pro/Full (مع Semgrep/Apktool/MobSF)؟
- [ ] هل الأولوية القادمة بعد HomeScreen هي ResultsScreen (لحل إغراق النتائج) أم شاشة أخرى؟
- [ ] هل اسم "SecureApps" نهائي؟
- [ ] هل يبقى النطاق Desktop-only، أم يُخطط لاحقاً لنسخة Web/Cloud؟
- [ ] هل تم فعلياً تشغيل اختبار End-to-End حقيقي (PR تجريبي + التأكد من ظهور SARIF في تبويب GitHub Security) للتحقق من كل تكامل CI/CD؟

---

## 9. التوصيات ذات الأولوية (مرتبة)

| الأولوية | البند | السبب |
|---|---|---|
| 🔴 عالية | إصلاح تصنيف النتائج (Security مقابل Quality/License) | يمنع تضليل المستخدم بأرقام مبالغ فيها |
| 🔴 عالية | إصلاح مشكلة الـ Encoding (em dash) في كل الملفات، ليس فقط Settings | قد تظهر في تقارير PDF مُرسلة لعملاء حقيقيين |
| 🟡 متوسطة | إضافة `category` صريح في SARIF upload step (إجراء وقائي بسيط) | يمنع فشل رفع SARIF مستقبلاً عند إضافة خطوات رفع أخرى |
| 🟡 متوسطة | تصميم Empty States بعناية لكل الشاشات (خصوصاً InspectorScreen tabs) | تجربة أول استخدام سيئة تفقد ثقة المستخدم فوراً |
| 🟡 متوسطة | إضافة `semanticsLabel` لعناصر الواجهة (Theme toggle وغيره) | Accessibility أساسي |
| 🟢 منخفضة | mock data وضع Debug لتسهيل اختبار الشاشات التي تحتاج بيانات فحص حقيقية | تسريع دورة التطوير فقط |
| 🟢 منخفضة | تبسيط شاشة Widget Tree (VM Service URL يدوي) | مناسب لمطورين متقدمين فقط حالياً |

---

## 10. حالة النضج الإجمالية للمشروع

| الطبقة | الحالة |
|---|---|
| محركات الفحص (10) | مكتملة وظيفياً، 7 منها إنتاجية بالكامل بدون اعتماديات |
| الشفافية (Partial Scan Visibility) | مُطبّقة في UI + PDF، تحتاج تأكيد ظهورها في SARIF/MCP أيضاً |
| التصدير والتكامل (PDF/SARIF/CI-CD/MCP) | مكتملة تقنياً، تحتاج اختبار End-to-End حقيقي واحد للتأكيد النهائي |
| جودة تصنيف النتائج | تحتاج إعادة هيكلة (المشكلة الأهم حالياً) |
| تصميم UI/UX | في مرحلة إعادة تصميم فعلية بمعايير SaaS عالمية (Linear/Stripe/Vercel)، ملفات مرجعية جاهزة للمراجعة قبل التنفيذ في الكود |
| تحديد النطاق الاستراتيجي (Scope) | غير محسوم بعد — أهم قرار معلّق على مستوى المشروع ككل |
