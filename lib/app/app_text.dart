import 'package:flutter/material.dart';

/// Text widget that translates known, fixed interface strings for Arabic.
/// User supplied or AI generated text falls back to its original content.
class AppText extends StatelessWidget {
  const AppText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final String? semanticsIdentifier;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) {
    final text = localizeUiText(data);
    return Text(
      text,
      key: key,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}

Locale currentAppLocale = const Locale('en');

String localizeUiText(String text) {
  if (currentAppLocale.languageCode != 'ar') return text;
  final exact = _arabicTranslations[text];
  if (exact != null) return exact;

  final patterns = <(RegExp, String Function(Match))>[
    (
      RegExp(r'^(\d+) of (\d+) tasks completed$'),
      (m) => 'اكتملت ${m[1]} من ${m[2]} مهمة'
    ),
    (RegExp(r'^(\d+) total$'), (m) => 'الإجمالي: ${m[1]}'),
    (RegExp(r'^(\d+) courses?$'), (m) => '${m[1]} مقرر'),
    (RegExp(r'^(\d+) tasks?$'), (m) => '${m[1]} مهمة'),
    (RegExp(r'^(\d+) lessons?$'), (m) => '${m[1]} درس'),
    (RegExp(r'^(\d+) members?$'), (m) => '${m[1]} عضو'),
    (RegExp(r'^(\d+) completed$'), (m) => '${m[1]} مكتمل'),
    (RegExp(r'^(\d+) open$'), (m) => '${m[1]} مفتوح'),
    (RegExp(r'^(\d+) scheduled$'), (m) => 'مجدول: ${m[1]}'),
    (RegExp(r'^(\d+) questions$'), (m) => '${m[1]} سؤال'),
    (RegExp(r'^(\d+) days$'), (m) => '${m[1]} أيام'),
    (RegExp(r'^(\d+) hours$'), (m) => '${m[1]} ساعات'),
    (RegExp(r'^1 hour$'), (_) => 'ساعة واحدة'),
    (RegExp(r'^Question (\d+) of (\d+)$'), (m) => 'السؤال ${m[1]} من ${m[2]}'),
    (
      RegExp(r'^(\d+) scheduled (lesson|lessons) this week$'),
      (m) => '${m[1]} ${m[1] == '1' ? 'درس مجدول' : 'دروس مجدولة'} هذا الأسبوع'
    ),
    (RegExp(r'^Question (\d+): (.+)$'), (m) => 'السؤال ${m[1]}: ${m[2]}'),
    (
      RegExp(r'^(.+) / (\d+) • (\d+)%$'),
      (m) => 'النتيجة ${m[1]} من ${m[2]} • ${m[3]}٪'
    ),
    (RegExp(r'^Correct answer: (.+)$'), (m) => 'الإجابة الصحيحة: ${m[1]}'),
    (
      RegExp(
          r'^Check your internet connection and Firestore rules, then try again\.(?:\n(.+))?$'),
      (m) =>
          'تحقق من اتصال الإنترنت وقواعد Firestore، ثم حاول مرة أخرى.${m[1] == null ? '' : '\n${m[1]}'}'
    ),
    (
      RegExp(
          r'^Could not load lesson dates\. Open Lesson Schedule to try again\.(?:\n(.+))?$'),
      (m) =>
          'تعذر تحميل تواريخ الدروس. افتح جدول الدروس وحاول مرة أخرى.${m[1] == null ? '' : '\n${m[1]}'}'
    ),
    (
      RegExp(r'^Test Premium is active through (.+)\.$'),
      (m) => 'اشتراك Premium التجريبي فعال حتى ${m[1]}.'
    ),
    (
      RegExp(
          r'^Unlock "(.+)" for (.+)\? This is a test purchase\. No money will be charged\.$'),
      (m) =>
          'فتح «${m[1]}» مقابل ${m[2]}؟ هذه عملية شراء تجريبية ولن يتم تحصيل أي أموال.'
    ),
    (
      RegExp(
          r'^Are you sure you want to delete "(.+)"\? This action cannot be undone\.$'),
      (m) => 'هل أنت متأكد من حذف «${m[1]}»؟ لا يمكن التراجع عن هذا الإجراء.'
    ),
    (
      RegExp(
          r'^Premium includes published teacher PDFs while (.+) membership is active\. PDFs bought (.+) by one stay yours after it ends\.$'),
      (m) =>
          'تتضمن Premium ملفات PDF المنشورة من المعلمين طوال فترة عضويتك. وتظل ملفات PDF التي تشتريها بشكل فردي ملكًا لك بعد انتهائها.'
    ),
    (RegExp(r'^(\d+) selected$'), (m) => 'تم تحديد ${m[1]}'),
    (
      RegExp(r'^(\d+) of (\d+) selected$'),
      (m) => 'تم تحديد ${m[1]} من ${m[2]}'
    ),
    (
      RegExp(r'^(\d+) open · (\d+) completed$'),
      (m) => '${m[1]} مفتوحة · ${m[2]} مكتملة'
    ),
    (
      RegExp(r'^Found (\d+) associated tasks?\.$'),
      (m) => 'تم العثور على ${m[1]} مهمة مرتبطة.'
    ),
    (
      RegExp(r'^(.+) is ready\. Share this code with your students\.$'),
      (m) => '${m[1]} جاهز. شارك هذا الرمز مع طلابك.'
    ),
    (
      RegExp(r'^(Approve|Reject) teacher\?$'),
      (m) => m[1] == 'Approve' ? 'الموافقة على المعلم؟' : 'رفض المعلم؟'
    ),
    (RegExp(r'^Review (.+)$'), (m) => 'مراجعة ${m[1]}'),
    (RegExp(r'^Submitted (.+)$'), (m) => 'تاريخ التقديم: ${m[1]}'),
    (
      RegExp(
          r'^Added (\d+) courses? and saved (\d+) weekly class sessions? to your timetable\.(?: Skipped (\d+) duplicate or unreadable schedule entr(?:y|ies)\.)?$'),
      (m) =>
          'أُضيف ${m[1]} مقرر وحُفظ ${m[2]} موعدًا أسبوعيًا في جدولك.${m[3] == null ? '' : ' تم تجاوز ${m[3]} من المواعيد المكررة أو غير المقروءة.'}'
    ),
    (
      RegExp(r'^Could not clear timetable: (.+)$'),
      (m) => 'تعذر مسح الجدول: ${m[1]}'
    ),
    (
      RegExp(r'^Could not save class session: (.+)$'),
      (m) => 'تعذر حفظ موعد المحاضرة: ${m[1]}'
    ),
    (
      RegExp(r'^Could not delete class session: (.+)$'),
      (m) => 'تعذر حذف موعد المحاضرة: ${m[1]}'
    ),
    (
      RegExp(r'^Could not save class reminder: (.+)$'),
      (m) => 'تعذر حفظ تذكير المحاضرة: ${m[1]}'
    ),
    (
      RegExp(r'^No grades yet · (\d+) assignments$'),
      (m) => 'لا توجد درجات بعد · ${m[1]} واجبات'
    ),
    (
      RegExp(r'^Average ([\d.,]+) / 100 · (\d+) graded$'),
      (m) => 'المتوسط ${m[1]} من ١٠٠ · تم تقييم ${m[2]}'
    ),
    (RegExp(r'^Feedback: (.+)$'), (m) => 'ملاحظات المعلم: ${m[1]}'),
    (
      RegExp(r'^Reminder (\d+) minutes before$'),
      (m) => 'تذكير قبل ${m[1]} دقيقة'
    ),
    (RegExp(r'^Starts (.+)$'), (m) => 'يبدأ ${m[1]}'),
    (RegExp(r'^Ends (.+)$'), (m) => 'ينتهي ${m[1]}'),
    (RegExp(r'^Choose end time: (.+)$'), (m) => 'اختر وقت الانتهاء: ${m[1]}'),
    (
      RegExp(r'^Graded · ([\d.,]+) / 100$'),
      (m) => 'تم التقييم · ${m[1]} من ١٠٠'
    ),
    (RegExp(r'^Deadline passed · (.+)$'), (m) => 'انتهى الموعد · ${m[1]}'),
    (RegExp(r'^Joined on (.+)$'), (m) => 'انضم في ${m[1]}'),
    (
      RegExp(r'^Allow notifications to receive assignment reminders\.$'),
      (_) => 'اسمح بالإشعارات لاستلام تذكيرات الواجبات.'
    ),
    (
      RegExp(r'^Open Lesson Schedule to try again\.(?:\n(.+))?$'),
      (m) =>
          'افتح جدول الدروس وحاول مرة أخرى.${m[1] == null ? '' : '\n${m[1]}'}'
    ),
    (
      RegExp(r'^The lesson reminder starts in (.+)$'),
      (m) => 'يبدأ تذكير الدرس بعد ${m[1]}'
    ),
    (RegExp(r'^Saving\.\.\.$'), (_) => 'جارٍ الحفظ...'),
    (RegExp(r'^Starting trial…$'), (_) => 'جارٍ بدء الفترة التجريبية…'),
    (
      RegExp(r'^You are about to (.+?) (.+)\.$'),
      (m) => 'أنت على وشك ${localizeUiText(m[1]!)} ${m[2]}.'
    ),
    (RegExp(r'^Question (\d+):?$'), (m) => 'السؤال ${m[1]}:'),
    (RegExp(r'^Difficulty: (.+)$'), (m) => 'الصعوبة: ${localizeUiText(m[1]!)}'),
    (RegExp(r'^Due: (.+)$'), (m) => 'موعد الاستحقاق: ${m[1]}'),
    (RegExp(r'^Due (.+)$'), (m) => 'موعد التسليم: ${m[1]}'),
    (
      RegExp(r'^(.+) · Due (.+)$'),
      (m) => 'الفصل: ${m[1]} · موعد التسليم: ${m[2]}'
    ),
    (RegExp(r'^Submitted late$'), (_) => 'تم التسليم متأخرًا'),
    (RegExp(r'^Past due$'), (_) => 'انتهى موعد التسليم'),
    (RegExp(r'^Submitted$'), (_) => 'تم التسليم'),
    (RegExp(r'^Delete "(.+)"\?$'), (m) => 'حذف «${m[1]}»؟'),
    (
      RegExp(
          r'^Delete "(.+)" from your Question Bank\? This cannot be undone\.$'),
      (m) => 'حذف «${m[1]}» من بنك الأسئلة؟ لا يمكن التراجع عن هذا الإجراء.'
    ),
    (
      RegExp(r'^Are you sure you want to delete "(.+)"\?$'),
      (m) => 'هل أنت متأكد من حذف «${m[1]}»؟'
    ),
    (
      RegExp(r'^Unlock "(.+)" for (.+)\?$'),
      (m) => 'فتح «${m[1]}» مقابل ${m[2]}؟'
    ),
    (
      RegExp(r'^No course matches "(.+)"\. Try another name\.$'),
      (m) => 'لا يوجد مقرر باسم «${m[1]}». جرّب اسمًا آخر.'
    ),
    (
      RegExp(r'^Uploaded Files \((\d+)\)$'),
      (m) => 'الملفات المرفوعة (${m[1]})'
    ),
    (RegExp(r'^Your answer: (.+)$'), (m) => 'إجابتك: ${m[1]}'),
    (
      RegExp(r'^(Student|Teacher|Personal) workspace$'),
      (m) => '${localizeUiText(m[1]!)} مساحة العمل'
    ),
    (RegExp(r'^(.+) \((\d+)\)$'), (m) => '${localizeUiText(m[1]!)} (${m[2]})'),
    (
      RegExp(r'^Could not sign out: (.+)$'),
      (m) => 'تعذر تسجيل الخروج: ${m[1]}'
    ),
    (
      RegExp(r'^Could not start test trial: (.+)$'),
      (m) => 'تعذر بدء الفترة التجريبية: ${m[1]}'
    ),
    (
      RegExp(r'^Could not update application: (.+)$'),
      (m) => 'تعذر تحديث الطلب: ${m[1]}'
    ),
    (
      RegExp(r'^Your account is registered as: (.+)$'),
      (m) => 'حسابك مسجل بصفة: ${localizeUiText(m[1]!)}'
    ),
    (
      RegExp(r'^Test Premium is active through (.+)$'),
      (m) => 'اشتراك Premium التجريبي فعال حتى ${m[1]}'
    ),
    (
      RegExp(r'^Course price: EGP ([\d.,]+)$'),
      (m) => 'سعر المقرر: ${m[1]} جنيه مصري'
    ),
    (RegExp(r'^EGP ([\d.,]+)$'), (m) => '${m[1]} جنيه مصري'),
    (
      RegExp(r'^Test purchase • EGP ([\d.,]+)$'),
      (m) => 'شراء تجريبي • ${m[1]} جنيه مصري'
    ),
    (
      RegExp(r'^(Good morning|Good afternoon|Good evening)(!)? 👋$'),
      (m) => '${localizeUiText(m[1]!)}${m[2] ?? ''} 👋'
    ),
    (
      RegExp(r'^Grade: ([\d.,]+)(?: / ([\d.,]+))?$'),
      (m) => m[2] == null ? 'الدرجة: ${m[1]}' : 'الدرجة: ${m[1]} من ${m[2]}'
    ),
    (RegExp(r'^Student (.{1,12})$'), (m) => 'الطالب ${m[1]}'),
    (RegExp(r'^Teacher feedback: (.+)$'), (m) => 'ملاحظات المعلم: ${m[1]}'),
    (RegExp(r'^Submissions · (.+)$'), (m) => 'التسليمات · ${m[1]}'),
  ];
  for (final (pattern, translate) in patterns) {
    final match = pattern.firstMatch(text);
    if (match != null) return translate(match);
  }
  return text;
}

const Map<String, String> _arabicTranslations = {
  'Teacher verification details': 'بيانات التحقق من صفة المدرس',
  'Provide your workplace details. An administrator will review them. Do not enter a national ID number here.':
      'اكتب بيانات جهة عملك لمراجعتها من المسؤول. لا تدخل رقم بطاقتك الشخصية هنا.',
  'University or institution': 'الجامعة أو المؤسسة',
  'Faculty or school': 'الكلية أو المدرسة',
  'Department or subject': 'القسم أو المادة',
  'Job title (for example, lecturer)': 'المسمى الوظيفي (مثال: محاضر)',
  'Institutional email': 'البريد الإلكتروني الجامعي أو المؤسسي',
  'Official staff profile URL (optional)': 'رابط الصفحة الرسمية للموظف (اختياري)',
  'Before approving, verify the institutional email or official staff profile with the university.':
      'قبل الموافقة، تحقق من البريد المؤسسي أو صفحة الموظف الرسمية من خلال الجامعة.',
  'AI-assisted evidence review': 'مراجعة الإثبات بمساعدة الذكاء الاصطناعي',
  'Open the claimed staff page yourself, then paste only relevant public text. The application details and pasted text will be sent to Gemini for comparison. Do not paste private records or ID numbers. AI cannot verify the page or approve the teacher.':
      'افتح صفحة الموظف بنفسك ثم الصق النص العام ذي الصلة فقط. ستُرسل بيانات الطلب والنص الملصق إلى Gemini للمقارنة. لا تلصق مستندات خاصة أو أرقام هوية. الذكاء الاصطناعي لا يستطيع توثيق الصفحة أو اعتماد المدرس.',
  'Public staff page text': 'نص صفحة الموظف العامة',
  'Send to Gemini': 'إرسال إلى Gemini',
  'Paste relevant public page text first.': 'الصق نصًا مناسبًا من الصفحة العامة أولًا.',
  'AI review failed. Check AI setup and try again.': 'تعذرت مراجعة الذكاء الاصطناعي. تحقق من الإعدادات وحاول مجددًا.',
  'AI comparison (not verification)': 'مقارنة بالذكاء الاصطناعي (ليست توثيقًا)',
  'Compare official page with AI': 'قارن الصفحة الرسمية بالذكاء الاصطناعي',
  'Institution:': 'المؤسسة:',
  'Faculty:': 'الكلية:',
  'Department:': 'القسم:',
  'Title:': 'المسمى الوظيفي:',
  'Institutional email:': 'البريد المؤسسي:',
  'Official profile:': 'الصفحة الرسمية:',
  'Required': 'هذا الحقل مطلوب',
  'Enter a valid email address': 'أدخل بريدًا إلكترونيًا صحيحًا',
  'Enter a valid URL': 'أدخل رابطًا صحيحًا يبدأ بـ https://',
  'approved': 'تمت الموافقة',
  'Teacher approved.': 'تمت الموافقة على المعلم.',
  'Teacher application rejected.': 'تم رفض طلب المعلم.',
  'Teacher application': 'طلب معلم',
  'Appwrite session. Check your connection and try again.':
      'جلسة Appwrite. تحقق من اتصالك وحاول مرة أخرى.',
  'Check your internet connection and try again.':
      'تحقق من اتصال الإنترنت وحاول مرة أخرى.',
  'Days, times, and locations are shown for checking only; they are not added to Calendar yet.':
      'تُعرض الأيام والأوقات والمواقع للمراجعة فقط، ولن تُضاف إلى التقويم الآن.',
  'Firebase AI Logic is supported here on Android and iOS. The native Windows build cannot run this AI plugin. Open Nexora on a supported target to test chat and timetable scanning.':
      'يدعم Firebase AI Logic هذه الميزة على Android وiOS. إصدار Windows لا يدعم إضافة الذكاء الاصطناعي؛ افتح Nexora على جهاز مدعوم لاختبار المحادثة ومسح الجدول.',
  'Firebase AI Logic is not available for this app target. Run Nexora on Android or iOS to test the AI feature.':
      'ميزة Firebase AI Logic غير متاحة على هذه المنصة. افتح Nexora على Android أو iOS لتجربة الذكاء الاصطناعي.',
  'Timetable scanning requires Firebase AI Logic on Android or iOS.':
      'يتطلب مسح الجدول Firebase AI Logic على Android أو iOS.',
  'File analysis requires Firebase AI Logic on Android or iOS.':
      'يتطلب تحليل الملفات Firebase AI Logic على Android أو iOS.',
  'Open Lesson Schedule to try again.': 'افتح جدول الدروس وحاول مرة أخرى.',
  'Starting trial…': 'جارٍ بدء الفترة التجريبية…',
  'Saving...': 'جارٍ الحفظ...',
  'The lesson reminder starts in': 'يبدأ تذكير الدرس بعد',
  'Unable to check your account. Please restart the app.':
      'تعذر التحقق من حسابك. يرجى إعادة تشغيل التطبيق.',
  'Nexora could not prepare your secure Appwrite session. Check your connection and try again.':
      'تعذر على Nexora تجهيز جلسة Appwrite الآمنة. تحقق من اتصالك وحاول مرة أخرى.',
  'Your planning features remain available, but course PDF operations may not work until file storage reconnects.':
      'ستظل ميزات التخطيط متاحة، لكن قد لا تعمل ملفات المقررات حتى يعاود تخزين الملفات الاتصال.',
  'Correct any names before saving. Course names will be added to Courses. Days, times, and locations are shown for checking only; they are not added to Calendar yet.':
      'صحح الأسماء قبل الحفظ. ستُضاف أسماء المقررات إلى المقررات. تُعرض الأيام والأوقات والمواقع للمراجعة فقط، ولن تُضاف إلى التقويم الآن.',
  'The native Windows build cannot run this AI plugin. Open Nexora on a supported target to test chat and timetable scanning.':
      'إصدار Windows لا يدعم إضافة الذكاء الاصطناعي هذه. افتح Nexora على جهاز مدعوم لاختبار المحادثة ومسح الجدول.',
  'Confirm that you can access this email before opening your study planner.':
      'تأكد من قدرتك على الوصول إلى هذا البريد قبل فتح مخططك الدراسي.',
  'Check your Inbox and Spam folders. If the address is incorrect, sign out and create an account with the correct email.':
      'تحقق من صندوق الوارد والرسائل غير المرغوب فيها. إذا كان العنوان غير صحيح، فسجّل الخروج وأنشئ حسابًا بالبريد الصحيح.',
  'Add your university courses to organize your tasks and track your academic progress.':
      'أضف مقرراتك الجامعية لتنظيم مهامك ومتابعة تقدمك الأكاديمي.',
  'Premium includes published teacher PDFs while your membership is active. PDFs bought one by one stay yours after it ends.':
      'تتضمن Premium ملفات PDF المنشورة من المعلمين طوال فترة عضويتك. وتظل ملفات PDF التي تشتريها بشكل فردي ملكًا لك بعد انتهائها.',
  'Premium includes the extra semester and access to all published teacher PDFs while your subscription is active. PDFs you buy individually stay yours after Premium ends. More benefits, such as advanced AI tools, may be added in the future. This one-time 7-day test trial does not charge money.':
      'تتضمن Premium الفصل الإضافي وإمكانية الوصول إلى ملفات PDF المنشورة من المعلمين طوال فترة اشتراكك. وتظل الملفات التي تشتريها بشكل فردي ملكًا لك بعد انتهاء Premium. قد تُضاف مزايا أخرى مثل أدوات الذكاء الاصطناعي المتقدمة مستقبلًا. هذه الفترة التجريبية لمرة واحدة لمدة 7 أيام لا تفرض أي رسوم.',
  'Timer settings saved successfully.': 'تم حفظ إعدادات المؤقت بنجاح.',
  'Pomodoro tip: Focus on one task at a time, then use your break to recharge.':
      'نصيحة بومودورو: ركّز على مهمة واحدة في كل مرة، ثم استغل الاستراحة لاستعادة نشاطك.',
  'Make room for great teaching. Keep lesson preparation, grading, and deadlines moving in one place.':
      'وفّر مساحة لتدريس متميز. نظّم تحضير الدروس والتصحيح والمواعيد النهائية في مكان واحد.',
  'Account types cannot be changed directly to protect account permissions and academic data. Please contact the Nexora administrator if you need to request an account type change.':
      'لا يمكن تغيير نوع الحساب مباشرةً لحماية الأذونات والبيانات الأكاديمية. تواصل مع مسؤول Nexora إذا أردت طلب تغيير نوع الحساب.',
  'Create your first lesson and organize its date, time, subject, location, and preparation notes.':
      'أنشئ درسك الأول ونظّم تاريخه ووقته ومادته وموقعه وملاحظات التحضير.',
  'Tell us how you want to use your planner. Your choice sets up your Nexora workspace.':
      'أخبرنا كيف تريد استخدام مخططك. سيُجهز اختيارك مساحة عمل Nexora الخاصة بك.',
  'Your account type is protected to keep your permissions and academic data secure.':
      'نوع حسابك محمي للحفاظ على أذوناتك وبياناتك الأكاديمية.',
  'Choose when Nexora should remind you about your plans.':
      'اختر موعد تذكير Nexora بخططك.',
  'Receive notifications at the reminder time configured for each task.':
      'استقبل الإشعارات في وقت التذكير المحدد لكل مهمة.',
  'A daily reminder to open Nexora and review today’s tasks.':
      'تذكير يومي بفتح Nexora ومراجعة مهام اليوم.',
  'The morning reminder is scheduled daily. It asks you to review your tasks; it does not yet contain a live list of task titles.':
      'تمت جدولة التذكير الصباحي يوميًا لمراجعة مهامك؛ وهو لا يعرض قائمة مباشرة بعناوين المهام حتى الآن.',
  'Allow Nexora to show notifications on this device.':
      'اسمح لـ Nexora بعرض الإشعارات على هذا الجهاز.',
  'Could not load courses. Check your connection.':
      'تعذر تحميل المقررات. تحقق من اتصالك.',
  'You have no saved courses yet. Add a course from the Courses tab first.':
      'ليس لديك مقررات محفوظة بعد. أضف مقررًا من علامة تبويب المقررات أولًا.',
  'This task uses a course that is no longer in your course list. You can select another course.':
      'ترتبط هذه المهمة بمقرر لم يعد في قائمتك. يمكنك اختيار مقرر آخر.',
  'You can schedule a lesson without a subject. Add subjects first to link lessons to them.':
      'يمكنك جدولة درس دون مادة. أضف المواد أولًا لربط الدروس بها.',
  'The previously linked subject is no longer available. Choose another subject or save without one.':
      'المادة المرتبطة سابقًا لم تعد متاحة. اختر مادة أخرى أو احفظ دون تحديد مادة.',
  'Welcome back! Sign in to continue.': 'مرحبًا بعودتك! سجّل الدخول للمتابعة.',
  'Create an account to organize your studies.': 'أنشئ حسابًا لتنظيم دراستك.',
  'Forgot Password?': 'نسيت كلمة المرور؟',
  'Sign In': 'تسجيل الدخول',
  'Create Account': 'إنشاء حساب',
  "Don't have an account? Create one": 'ليس لديك حساب؟ أنشئ حسابًا',
  'Already have an account? Sign in': 'لديك حساب بالفعل؟ سجّل الدخول',
  'My paid PDFs': 'ملفات PDF المدفوعة الخاصة بي',
  'Paid PDF courses': 'مقررات PDF المدفوعة',
  'Nexora Teaching Assistant': 'مساعد التدريس Nexora',
  'Nexora AI Assistant': 'مساعد Nexora الذكي',
  'Create assessments, review files, and plan lessons with Gemini':
      'أنشئ التقييمات وراجع الملفات وخطط للدروس باستخدام Gemini',
  'Chat, upload study files, and scan your timetable':
      'تحدث وارفع ملفات الدراسة وامسح جدولك الدراسي',
  'Read aloud': 'قراءة بصوت عالٍ',
  'Submit quiz': 'إرسال الاختبار',
  'Next': 'التالي',
  'Open': 'فتح',
  'No open tasks for this day.': 'لا توجد مهام مفتوحة لهذا اليوم.',
  'No completed tasks for this day.': 'لا توجد مهام مكتملة لهذا اليوم.',
  'Reminder at start': 'تذكير عند البدء',
  'Untitled task': 'مهمة بلا عنوان',
  'Saturday start · Weekly overview': 'يبدأ السبت · نظرة أسبوعية',
  'Monthly overview · Select a day': 'نظرة شهرية · اختر يومًا',
  'Your teaching spaces': 'مساحاتك التدريسية',
  'Your learning spaces': 'مساحاتك التعليمية',
  'Assignments': 'الواجبات',
  'Members': 'الأعضاء',
  'Settings': 'الإعدادات',
  'Classroom settings': 'إعدادات الفصل',
  'Classroom information': 'معلومات الفصل',
  'People and access': 'الأعضاء وإمكانية الوصول',
  'Members and invitations': 'الأعضاء والدعوات',
  'Manage students and the invitation code.': 'إدارة الطلاب ورمز الدعوة.',
  'View the people in this classroom.': 'عرض أعضاء هذا الفصل.',
  'Notifications': 'الإشعارات',
  'Assignment reminders': 'تذكيرات الواجبات',
  'Choose a reminder for each assignment deadline.':
      'اختر تذكيرًا لكل موعد تسليم واجب.',
  'Create an assignment': 'إنشاء واجب',
  'Assignment title': 'عنوان الواجب',
  'Instructions': 'التعليمات',
  'Submit assignment': 'تسليم الواجب',
  'Update submission': 'تحديث التسليم',
  'Your response (optional)': 'إجابتك (اختياري)',
  'Secure link (optional)': 'رابط آمن (اختياري)',
  'Attach a file (10 MB max)': 'إرفاق ملف (10 ميجابايت كحد أقصى)',
  'Submitting…': 'جارٍ التسليم…',
  'Assignment submitted.': 'تم تسليم الواجب.',
  'Classroom assignments': 'واجبات الفصول',
  'Class session': 'محاضرة',
  'Class sessions': 'محاضرات',
  'Class timetable': 'جدول المحاضرات',
  'Weekly timetable': 'الجدول الأسبوعي',
  'Classroom assignment': 'واجب الفصل',
  'Clear timetable': 'مسح الجدول',
  'Clear course timetable?': 'هل تريد مسح جدول المقرر؟',
  'This removes the weekly meeting times for this course. The course and its tasks will remain.':
      'سيؤدي ذلك إلى حذف مواعيد هذا المقرر الأسبوعية، مع الاحتفاظ بالمقرر ومهامه.',
  'Course timetable cleared.': 'تم مسح جدول المقرر.',
  'Class gradebook': 'سجل درجات الفصول',
  'Review your grades and teacher feedback.': 'راجع درجاتك وملاحظات المعلم.',
  'Grades and feedback from your classroom assignments.':
      'درجاتك وملاحظات المعلم على واجبات الفصول.',
  'Gradebook unavailable': 'تعذر فتح سجل الدرجات',
  'Check your connection and try again.': 'تحقق من اتصالك وحاول مرة أخرى.',
  'Join a classroom to see assignments and grades.':
      'انضم إلى فصل لعرض الواجبات والدرجات.',
  'Could not load classroom assignments.': 'تعذر تحميل واجبات الفصل.',
  'No grades yet': 'لا توجد درجات بعد',
  'No assignments in this classroom yet.': 'لا توجد واجبات في هذا الفصل بعد.',
  'Loading submission…': 'جارٍ تحميل التسليم…',
  'Class session updated.': 'تم تحديث موعد المحاضرة.',
  'Class session deleted.': 'تم حذف موعد المحاضرة.',
  'Delete class session?': 'هل تريد حذف موعد المحاضرة؟',
  'This removes only this meeting from your timetable.':
      'سيؤدي ذلك إلى حذف هذا الموعد فقط من جدولك.',
  'Delete session': 'حذف الموعد',
  'Class reminder': 'تذكير المحاضرة',
  'Graded': 'تم التقييم',
  'At class time': 'في موعد المحاضرة',
  'Reminder off': 'التذكير متوقف',
  'Reminder at class time': 'التذكير في موعد المحاضرة',
  'Weekly class reminder saved.': 'تم حفظ تذكير المحاضرة الأسبوعي.',
  'Class reminder turned off.': 'تم إيقاف تذكير المحاضرة.',
  'Allow notifications to receive class reminders.':
      'اسمح بالإشعارات لاستلام تذكيرات المحاضرات.',
  'Edit class session': 'تعديل موعد المحاضرة',
  'Session options': 'خيارات الموعد',
  'Weekday': 'اليوم',
  'No end time': 'بلا وقت انتهاء',
  'Add end time': 'إضافة وقت انتهاء',
  'Room or location': 'القاعة أو المكان',
  'End time must be after start time.':
      'يجب أن يكون وقت الانتهاء بعد وقت البدء.',
  'Choose an end time after the start time.': 'اختر وقت انتهاء بعد وقت البدء.',
  '60 minutes before': 'قبل 60 دقيقة',
  'Add selected courses and sessions': 'إضافة المقررات والمحاضرات المحددة',
  'Courses and timetable saved successfully.': 'تم حفظ المقررات والجدول بنجاح.',
  'No new timetable information to add.':
      'لا توجد بيانات جديدة لإضافتها إلى الجدول.',
  'Review the course names and meeting details. Selected days and times will be saved to your weekly timetable.':
      'راجع أسماء المقررات ومواعيدها. ستُحفظ الأيام والأوقات المحددة في جدولك الأسبوعي.',
  'Monday': 'الاثنين',
  'Tuesday': 'الثلاثاء',
  'Wednesday': 'الأربعاء',
  'Thursday': 'الخميس',
  'Friday': 'الجمعة',
  'Saturday': 'السبت',
  'Sunday': 'الأحد',
  'Classroom assignments for this day': 'واجبات الفصول لهذا اليوم',
  'Classroom assignments unavailable': 'واجبات الفصول غير متاحة',
  'Open Academic Classrooms to try again.':
      'افتح الفصول الأكاديمية وحاول مرة أخرى.',
  'Grade out of 100': 'الدرجة من 100',
  'Feedback (optional)': 'ملاحظات (اختياري)',
  'Save grade': 'حفظ الدرجة',
  'Review submission': 'مراجعة التسليم',
  'Grade saved.': 'تم حفظ الدرجة.',
  'No submissions yet.': 'لا توجد تسليمات حتى الآن.',
  'No materials match your search.': 'لا توجد مواد تطابق بحثك.',
  'Search materials': 'ابحث في المواد',
  'Stream': 'المشاركات',
  'Materials': 'المواد',
  'Class invitation': 'دعوة الفصل',
  'Share this code with your students.': 'شارك هذا الرمز مع طلابك.',
  'Copy invitation code': 'نسخ رمز الدعوة',
  'Class members': 'أعضاء الفصل',
  'No active members yet.': 'لا يوجد أعضاء نشطون حتى الآن.',
  'Remove student': 'إزالة الطالب',
  'Join date unavailable': 'تاريخ الانضمام غير متاح',
  'Create or renew the invitation code': 'أنشئ رمز الدعوة أو جدده',
  'Create code': 'إنشاء رمز',
  'Renew code': 'تجديد الرمز',
  'Invitation code renewed. The previous code is inactive.':
      'تم تجديد رمز الدعوة. الرمز السابق لم يعد فعالًا.',
  'Remind me before the deadline': 'ذكّرني قبل موعد التسليم',
  '1 day before': 'قبل يوم واحد',
  'Turn reminder off': 'إيقاف التذكير',
  'Set assignment reminder': 'ضبط تذكير الواجب',
  'Assignment reminder set.': 'تم ضبط تذكير الواجب.',
  'Assignment reminder turned off.': 'تم إيقاف تذكير الواجب.',
  'New classroom update': 'تحديث جديد في الفصل',
  'Remove student?': 'إزالة الطالب؟',
  'They will lose access to this classroom and its materials.':
      'سيفقد الطالب إمكانية الوصول إلى هذا الفصل ومواده.',
  'Student removed from the classroom.': 'تمت إزالة الطالب من الفصل.',
  'Lectures': 'محاضرات',
  'Slides': 'شرائح عرض',
  'References': 'مراجع',
  'General': 'عام',
  'Manage the official classrooms you own.':
      'أدر الفصول الدراسية الرسمية التي تملكها.',
  'Open a classroom to continue learning with your teacher.':
      'افتح فصلًا دراسيًا لمواصلة التعلم مع معلمك.',
  'Join classroom': 'الانضمام إلى فصل دراسي',
  'No classrooms yet': 'لا توجد فصول دراسية بعد',
  'No classrooms joined': 'لم تنضم إلى أي فصل دراسي',
  'Create your first classroom and invite your students with a secure code.':
      'أنشئ فصلك الدراسي الأول وادعُ طلابك باستخدام رمز آمن.',
  'Enter the invitation code shared by your teacher to join a classroom.':
      'أدخل رمز الدعوة الذي شاركه معك معلمك للانضمام إلى الفصل.',
  'New announcement': 'إعلان جديد',
  'Course updated successfully.': 'تم تحديث المقرر بنجاح.',
  'Course added successfully.': 'تمت إضافة المقرر بنجاح.',
  'No tasks are currently associated with this course.':
      'لا توجد مهام مرتبطة بهذا المقرر حاليًا.',
  'Delete Course & Tasks': 'حذف المقرر والمهام',
  'Delete Course': 'حذف المقرر',
  'first': 'الأول',
  'second': 'الثاني',
  'extra': 'إضافي',
  'Extra semester': 'فصل دراسي إضافي',
  'Edit Course': 'تعديل المقرر',
  'Add New Course': 'إضافة مقرر جديد',
  'Save Changes': 'حفظ التغييرات',
  'Add Course': 'إضافة مقرر',
  'Uploading...': 'جارٍ الرفع...',
  'Upload PDF': 'رفع ملف PDF',
  'Unknown error.': 'خطأ غير معروف.',
  'This is a test purchase. No money will be charged.':
      'هذه عملية شراء تجريبية. لن يتم تحصيل أي أموال.',
  'Publishing...': 'جارٍ النشر...',
  'Publish PDF': 'نشر ملف PDF',
  'Share your teaching materials': 'شارك موادك التعليمية',
  'Study resources for your major': 'موارد دراسية لتخصصك',
  'Upload a PDF, set its subject and price, and make it available to students.':
      'ارفع ملف PDF وحدد مادته وسعره واجعله متاحًا للطلاب.',
  'Browse paid PDFs from teachers or unlock the full library with Premium.':
      'تصفح ملفات PDF المدفوعة من المعلمين أو افتح المكتبة كاملةً مع Premium.',
  'Your paid library is ready': 'مكتبتك المدفوعة جاهزة',
  'No paid PDFs yet': 'لا توجد ملفات PDF مدفوعة بعد',
  'Publish your first PDF and set an estimated price for students.':
      'انشر أول ملف PDF وحدد سعرًا تقديريًا للطلاب.',
  'Teacher resources will appear here when they are published.':
      'ستظهر موارد المعلمين هنا عند نشرها.',
  'Download PDF': 'تنزيل ملف PDF',
  'Your PDF': 'ملف PDF الخاص بك',
  'Purchases unavailable': 'عمليات الشراء غير متاحة',
  'This one-time 7-day test trial does not charge money.':
      'هذه الفترة التجريبية لمرة واحدة لمدة 7 أيام لا تفرض أي رسوم.',
  'Timer updated, but saving preferences failed.':
      'تم تحديث المؤقت، لكن تعذر حفظ التفضيلات.',
  'Session in progress': 'الجلسة جارية',
  'Session finished': 'انتهت الجلسة',
  'Ready when you are': 'جاهز عندما تكون مستعدًا',
  'Pause': 'إيقاف مؤقت',
  'Start': 'بدء',
  'Every good plan starts with one small step.':
      'تبدأ كل خطة جيدة بخطوة صغيرة.',
  'NAVIGATION': 'التنقل',
  'MEMBERSHIP': 'العضوية',
  'Premium': 'Premium',
  'Plans, benefits and trial': 'الخطط والمزايا والفترة التجريبية',
  'Official teacher-student classes': 'فصول رسمية بين المعلمين والطلاب',
  'Focus sessions and breaks': 'جلسات تركيز واستراحات',
  'PREFERENCES': 'التفضيلات',
  'SETTINGS': 'الإعدادات',
  'Account information': 'معلومات الحساب',
  'Edit': 'تعديل',
  'Remove': 'إزالة',
  'Could not load classroom members.': 'تعذر تحميل أعضاء الفصل.',
  'Copy student link': 'نسخ رابط الطالب',
  'Enter a valid course price in EGP.':
      'أدخل سعرًا صحيحًا للمقرر بالجنيه المصري.',
  'Course price (EGP, optional)': 'سعر المقرر (جنيه مصري، اختياري)',
  'Leave empty if not set': 'اتركه فارغًا إذا لم تحدد سعرًا',
  'Saved for later. Payments are not enabled yet.':
      'سيُحفظ السعر لاستخدامه لاحقًا. الدفع غير متاح حاليًا.',
  'Plan classes, tasks, and lessons in one place.':
      'خطط للفصول والمهام والدروس في مكان واحد.',
  'Tap to open course  →': 'اضغط لفتح المقرر ←',
  'First name': 'الاسم الأول',
  'Last name': 'اسم العائلة',
  'Date of birth': 'تاريخ الميلاد',
  'Personal information': 'البيانات الشخصية',
  'Edit personal information': 'تعديل البيانات الشخصية',
  'Add date of birth (optional)': 'إضافة تاريخ الميلاد (اختياري)',
  'Clear date': 'مسح التاريخ',
  'Not provided': 'غير مضاف',
  'Email unavailable': 'البريد الإلكتروني غير متاح',
  'Your account': 'حسابك',
  'Signed in with': 'تم تسجيل الدخول باستخدام',
  'Email status': 'حالة البريد الإلكتروني',
  'Verified': 'تم التحقق',
  'Not verified': 'لم يتم التحقق',
  'Account created': 'تاريخ إنشاء الحساب',
  'Profile updated.': 'تم تحديث الملف الشخصي.',
  'Could not update your profile. Try again.':
      'تعذر تحديث الملف الشخصي. حاول مرة أخرى.',
  'The server did not recognize this account as an administrator.':
      'لم يتعرف الخادم على هذا الحساب كحساب مسؤول.',
  'Could not reach the server. Check your connection and try again.':
      'تعذر الاتصال بالخادم. تحقق من اتصالك وحاول مرة أخرى.',
  'Could not update this teacher application. Try again.':
      'تعذر تحديث طلب هذا المعلم. حاول مرة أخرى.',
  'Please sign in to view your account.': 'سجل الدخول لعرض حسابك.',
  'Could not load your account information.': 'تعذر تحميل معلومات حسابك.',
  'Enter your first name.': 'أدخل اسمك الأول.',
  'Enter your last name.': 'أدخل اسم العائلة.',
  'Remove profile photo': 'إزالة صورة الملف الشخصي',
  'Profile photo must be under 5 MB.':
      'يجب أن يكون حجم صورة الملف الشخصي أقل من 5 ميجابايت.',
  'Profile photo removed.': 'تمت إزالة صورة الملف الشخصي.',
  'Profile photo updated.': 'تم تحديث صورة الملف الشخصي.',
  'Could not update your profile photo.': 'تعذر تحديث صورة الملف الشخصي.',
  'Teacher status': 'حالة المعلم',
  'Approved': 'تم الاعتماد',
  'Rejected': 'مرفوض',
  'Suspended': 'موقوف',
  'Pending approval': 'بانتظار الاعتماد',
  'Your teaching workspace': 'مساحة عملك التعليمية',
  'Classroom and subjects': 'الفصول والمواد',
  'Manage your classes and teaching materials.': 'أدر فصولك وموادك التعليمية.',
  'Academic classrooms': 'الفصول الأكاديمية',
  'Open your teacher-student classrooms': 'افتح فصولك مع الطلاب',
  'Teaching tools': 'أدوات التدريس',
  'Plan lessons and focus on your work.': 'خطط لدروسك وركز على عملك.',
  'Preferences and account': 'التفضيلات والحساب',
  'Adjust reminders and review your teacher profile.':
      'اضبط التذكيرات وراجع ملفك كمعلم.',
  'Account settings': 'إعدادات الحساب',
  'Photo, personal details, and teacher status':
      'الصورة والبيانات الشخصية وحالة المعلم',
  'Dark mode': 'الوضع الداكن',
  'Enabled': 'مفعّل',
  'Disabled': 'متوقف',
  'Language': 'اللغة',
  'Choose language': 'اختر اللغة',
  'Task reminders and morning planning': 'تذكيرات المهام والتخطيط الصباحي',
  'View your account type': 'عرض نوع حسابك',
  'Please try again.': 'حاول مرة أخرى.',
  'Please restart the app.': 'يرجى إعادة تشغيل التطبيق.',
  'Check your connection and Firestore security rules for the ai_quizzes collection.':
      'تحقق من اتصالك وقواعد أمان Firestore لمجموعة ai_quizzes.',
  'Check your connection and account access, then try again.':
      'تحقق من اتصالك وإمكانية الوصول إلى حسابك، ثم حاول مرة أخرى.',
  'opening your study planner.': 'لفتح مخططك الدراسي.',
  'Sending...': 'جارٍ الإرسال...',
  'Resend verification email': 'إعادة إرسال رسالة التحقق',
  'Checking...': 'جارٍ التحقق...',
  'I have verified my email': 'لقد تحققت من بريدي الإلكتروني',
  'Sign out / use another email': 'تسجيل الخروج / استخدام بريد آخر',
  'Add subjects first to link lessons to them.':
      'أضف المواد أولًا لربط الدروس بها.',
  'Choose another subject or save without one.':
      'اختر مادة أخرى أو احفظ دون تحديد مادة.',
  'Add Lesson': 'إضافة درس',
  'Edit Lesson': 'تعديل الدرس',
  'Schedule a Lesson': 'جدولة درس',
  'Save task': 'حفظ المهمة',
  'Save changes': 'حفظ التغييرات',
  'Mark as to do': 'وضع علامة قيد التنفيذ',
  'Mark as completed': 'وضع علامة مكتملة',
  'Edit personal task': 'تعديل المهمة الشخصية',
  'Add new task': 'إضافة مهمة جديدة',
  'Get a notification at a time you choose.':
      'احصل على إشعار في الوقت الذي تختاره.',
  'Could not load notification settings.': 'تعذر تحميل إعدادات الإشعارات.',
  'Check your connection.': 'تحقق من اتصالك.',
  'Add a course from the Courses tab first.':
      'أضف مقررًا من علامة تبويب المقررات أولًا.',
  'No course matches the name you entered.':
      'لا يوجد مقرر يطابق الاسم الذي أدخلته.',
  'Select another course.': 'اختر مقررًا آخر.',
  'This action cannot be undone.': 'لا يمكن التراجع عن هذا الإجراء.',
  'your permissions and academic data secure.':
      'للحفاظ على أذوناتك وبياناتك الأكاديمية آمنة.',
  'Memberships coming soon': 'العضويات قريبًا',
  'Start 7-day test trial': 'بدء فترة تجريبية لمدة 7 أيام',
  'Preview only: the test trial does not charge money. Online payments are not available yet.':
      'معاينة فقط: لا تفرض الفترة التجريبية رسومًا. المدفوعات عبر الإنترنت غير متاحة بعد.',
  'Online payments are not available yet. These prices are estimates and may change.':
      'المدفوعات عبر الإنترنت غير متاحة بعد. هذه الأسعار تقديرية وقد تتغير.',
  'Your choice sets up your Nexora workspace.':
      'اختيارك يجهّز مساحة عمل Nexora الخاصة بك.',
  'It asks you to review your tasks; it does not yet contain a live list of task titles.':
      'يطلب منك مراجعة مهامك؛ لكنه لا يعرض قائمة مباشرة بعناوين المهام حتى الآن.',
  'on this device.': 'على هذا الجهاز.',
  'Student': 'طالب',
  'Teacher': 'معلم',
  'Personal': 'شخصي',
  'Assignment': 'واجب',
  'Lesson Planning': 'التخطيط للدروس',
  'No reminder': 'بلا تذكير',
  'Reminder off (completed)': 'التذكير متوقف (مكتملة)',
  'Reminder time passed': 'انقضى وقت التذكير',
  'Completed time': 'الوقت المكتمل',
  'In progress': 'قيد التنفيذ',
  'Upcoming': 'قادم',
  'Past lesson': 'درس سابق',
  'Short Break': 'استراحة قصيرة',
  'Stay focused on one task. You can do it!':
      'حافظ على تركيزك في مهمة واحدة. يمكنك إنجازها!',
  'Take a short break and recharge.': 'خذ استراحة قصيرة واستعد نشاطك.',
  'Relax for a little longer before your next session.':
      'استرخِ قليلًا قبل جلستك التالية.',
  'Low priority': 'أولوية منخفضة',
  'Medium priority': 'أولوية متوسطة',
  'High priority': 'أولوية عالية',
  'Enter a valid link starting with http:// or https://':
      'أدخل رابطًا صالحًا يبدأ بـ http:// أو https://',
  'Enter a lesson title.': 'أدخل عنوان الدرس.',
  'Please enter a task title.': 'أدخل عنوان المهمة.',
  'Please select a course.': 'اختر مقررًا.',
  'This account does not have administrator permission.':
      'هذا الحساب لا يملك صلاحية المسؤول.',
  'Firestore is unavailable. Check your internet connection and try again.':
      'Firestore غير متاح. تحقق من اتصال الإنترنت وحاول مرة أخرى.',
  'Could not load teacher applications. Check the network and try again.':
      'تعذر تحميل طلبات المعلمين. تحقق من الشبكة وحاول مرة أخرى.',
  'Could not load teacher applications. Try again.':
      'تعذر تحميل طلبات المعلمين. حاول مرة أخرى.',
  'Access denied by Firestore Rules. Apply the Academic Classrooms rules first.':
      'تم رفض الوصول بواسطة قواعد Firestore. طبّق قواعد الفصول الأكاديمية أولًا.',
  'This teacher account is not approved yet. Contact the Nexora administrator.':
      'لم تتم الموافقة على حساب هذا المعلم بعد. تواصل مع مسؤول Nexora.',
  'Enter a valid course name.': 'أدخل اسم مقرر صالحًا.',
  'Good morning': 'صباح الخير',
  'Good afternoon': 'مساء الخير',
  'Good evening': 'مساء الخير',
  'Keep Tasks: the task records and their reminders will remain, but their course link will be removed.':
      'الاحتفاظ بالمهام: ستبقى سجلات المهام وتذكيراتها، لكن ستتم إزالة ارتباطها بالمقرر.',
  'Delete Course & Tasks: associated tasks will be permanently deleted and their scheduled reminders canceled.':
      'حذف المقرر والمهام: ستُحذف المهام المرتبطة نهائيًا وستُلغى تذكيراتها المجدولة.',
  'Only the course will be deleted because no associated tasks were found.':
      'سيتم حذف المقرر فقط لعدم العثور على مهام مرتبطة به.',
  'Lesson reminder': 'تذكير الدرس',
  'https://...': 'https://...',
  'Optional. Use a complete http:// or https:// URL.':
      'اختياري. استخدم رابطًا كاملًا يبدأ بـ http:// أو https://.',
  'e.g. Software Engineering â€“ Group 1': 'مثال: هندسة البرمجيات – المجموعة 1',
  'All': 'الكل',
  'To do': 'قيد التنفيذ',
  'Overdue': 'متأخرة',
  'Completed': 'مكتملة',
  'Task title': 'عنوان المهمة',
  'Course': 'المقرر',
  'Category': 'الفئة',
  'Priority': 'الأولوية',
  'Notes (optional)': 'ملاحظات (اختياري)',
  'Search tasks': 'البحث عن المهام',
  'Search by task title': 'ابحث بعنوان المهمة',
  'Search courses': 'البحث عن المقررات',
  'Enter a course name': 'أدخل اسم المقرر',
  'Lesson title *': 'عنوان الدرس *',
  'e.g. Introduction to programming': 'مثال: مقدمة في البرمجة',
  'Related subject': 'المادة المرتبطة',
  'Classroom or location': 'الفصل الدراسي أو الموقع',
  'e.g. Room 204': 'مثال: قاعة 204',
  'Online meeting link': 'رابط الاجتماع عبر الإنترنت',
  'What should you prepare for this lesson?':
      'ما الذي ينبغي تحضيره لهذا الدرس؟',
  'Topic or chapter': 'الموضوع أو الفصل',
  'e.g. Object-Oriented Programming': 'مثال: البرمجة كائنية التوجه',
  'Number of questions': 'عدد الأسئلة',
  'Subjects or topics': 'المواد أو الموضوعات',
  'e.g. OOP, Database, Software Engineering':
      'مثال: البرمجة كائنية التوجه، قواعد البيانات، هندسة البرمجيات',
  'Exam dates or priorities (optional)':
      'مواعيد الامتحانات أو الأولويات (اختياري)',
  'e.g. Database exam in 4 days': 'مثال: امتحان قواعد البيانات بعد 4 أيام',
  'Plan duration': 'مدة الخطة',
  'Available study time each day': 'وقت الدراسة المتاح يوميًا',
  'Course name': 'اسم المقرر',
  'Ask Nexora AI...': 'اسأل مساعد Nexora الذكي...',
  'Material title': 'عنوان المادة',
  'Title': 'العنوان',
  'Secure link (https://)': 'رابط آمن (https://)',
  'Timer settings': 'إعدادات المؤقت',
  'Focus duration': 'مدة التركيز',
  'Choose between 1 and 180 minutes.': 'اختر مدة بين دقيقة واحدة و180 دقيقة.',
  'Break duration': 'مدة الاستراحة',
  'Choose between 1 and 60 minutes.': 'اختر مدة بين دقيقة واحدة و60 دقيقة.',
  'Classroom name': 'اسم الفصل الدراسي',
  'e.g. Software Engineering – Group 1': 'مثال: هندسة البرمجيات – المجموعة 1',
  'Subject': 'المادة',
  'Description (optional)': 'الوصف (اختياري)',
  'Invitation code': 'رمز الدعوة',
  'Enter the 16-character code': 'أدخل الرمز المكوّن من 16 حرفًا',
  'PDF title': 'عنوان ملف PDF',
  'Major': 'التخصص',
  'Price (EGP)': 'السعر (جنيه مصري)',
  'Course Name': 'اسم المقرر',
  'Enter course name': 'أدخل اسم المقرر',
  'Major (optional)': 'التخصص (اختياري)',
  'e.g. Computer Science': 'مثال: علوم الحاسب',
  'Academic phase': 'المرحلة الدراسية',
  'Refresh applications': 'تحديث الطلبات',
  'Refresh': 'تحديث',
  'Quiz actions': 'إجراءات الاختبار',
  'Remove row': 'حذف الصف',
  'Open Question Bank': 'فتح بنك الأسئلة',
  'Attach files and tools': 'إرفاق ملفات وأدوات',
  'Send message': 'إرسال رسالة',
  'Create post': 'إنشاء منشور',
  'Delete task': 'حذف المهمة',
  'Go to Home': 'الانتقال للرئيسية',
  'Premium plans and benefits': 'خطط ومزايا Premium',
  'Open navigation menu': 'فتح قائمة التنقل',
  'Schedule a lesson': 'جدولة درس',
  'Lesson options': 'خيارات الدرس',
  'Refresh files': 'تحديث الملفات',
  'Delete PDF': 'حذف ملف PDF',
  'Show all tasks': 'عرض كل المهام',
  'Previous page': 'الصفحة السابقة',
  'Next page': 'الصفحة التالية',
  'Go to today': 'الانتقال إلى اليوم',
  'Previous week': 'الأسبوع السابق',
  'Next week': 'الأسبوع التالي',
  'Previous month': 'الشهر السابق',
  'Next month': 'الشهر التالي',
  'Edit task': 'تعديل المهمة',
  'Clear search': 'مسح البحث',
  'Edit course': 'تعديل المقرر',
  'Delete course': 'حذف المقرر',
  'Course options': 'خيارات المقرر',
  'New update': 'تحديث جديد',
  'Open classroom': 'فتح الفصل',
  'Try again': 'حاول مرة أخرى',
  'A course with this name already exists.': 'يوجد مقرر بهذا الاسم بالفعل.',
  'A daily reminder to open Nexora': 'تذكير يومي بفتح Nexora',
  'A little space in your day': 'مساحة صغيرة في يومك',
  'A long break lasts three times as long as a short break.':
      'تستمر الاستراحة الطويلة ثلاثة أضعاف الاستراحة القصيرة.',
  'Check your internet connection and Firestore rules,':
      'تحقق من اتصال الإنترنت وقواعد Firestore،',
  'Check your internet connection and Firestore rules.':
      'تحقق من اتصال الإنترنت وقواعد Firestore.',
  'Choose when Nexora should': 'اختر وقت قيام Nexora بـ',
  'Confirm that you can access this email before':
      'تأكد من قدرتك على الوصول إلى هذا البريد قبل',
  'Correct any names before saving. Course names will be added to Courses.':
      'صحح أي أسماء قبل الحفظ. ستُضاف أسماء المقررات إلى المقررات.',
  'Counts show open tasks in each teaching category.':
      'تُظهر الأعداد المهام المفتوحة في كل فئة تدريسية.',
  'Create your first lesson and organize its date,':
      'أنشئ درسك الأول ونظّم موعده،',
  'Delete Course & Tasks: associated tasks will be':
      'حذف المقرر والمهام: ستُحذف المهام المرتبطة',
  'Extra semester · Premium': 'فصل دراسي إضافي · Premium',
  'Firebase AI Logic is supported here on Android and iOS.':
      'يدعم Firebase AI Logic هذه الميزة على Android وiOS.',
  'Jump straight to what needs your attention.':
      'انتقل مباشرةً إلى ما يحتاج إلى اهتمامك.',
  'Keep Tasks': 'الاحتفاظ بالمهام',
  'Keep Tasks: the task records and their reminders will be':
      'الاحتفاظ بالمهام: ستبقى سجلات المهام وتذكيراتها',
  'Keep existing custom reminder': 'الاحتفاظ بالتذكير المخصص الحالي',
  'Keep this invitation code private. Anyone who has it can request to join.':
      'احتفظ برمز الدعوة سريًا. يمكن لأي شخص يملكه طلب الانضمام.',
  'Lesson Schedule': 'جدول الدروس',
  'Lessons for this day': 'دروس هذا اليوم',
  'Loading': 'جارٍ التحميل',
  'Make room for great teaching. Keep lesson preparation, grading,':
      'وفّر مساحة لتدريس متميز. نظّم تحضير الدروس والتصحيح،',
  'Make room for what matters': 'وفّر وقتًا لما يهم',
  'Make time for what matters.': 'خصص وقتًا لما يهم.',
  'Manage your plans and deadlines.': 'أدر خططك ومواعيدك النهائية.',
  'Manage your subjects and study progress.':
      'أدر موادك الدراسية وتقدمك في الدراسة.',
  'More room to plan and study': 'مساحة أكبر للتخطيط والدراسة',
  'One membership for your extra semester and study resources.':
      'عضوية واحدة لفصلك الإضافي ومواردك الدراسية.',
  'Only the course will be deleted because no associated':
      'سيتم حذف المقرر فقط لعدم وجود',
  'PDF only • up to 50 MB • test mode does not collect payments':
      'ملفات PDF فقط • حتى 50 ميجابايت • وضع الاختبار لا يجمع المدفوعات',
  'Pomodoro tip: Focus on one task at a time,':
      'نصيحة بومودورو: ركّز على مهمة واحدة في كل مرة،',
  'Premium includes published teacher PDFs while':
      'تتضمن Premium ملفات PDF المنشورة من المعلمين، بينما',
  'Premium includes the extra semester and access to all published':
      'تتضمن Premium الفصل الإضافي وإمكانية الوصول إلى كل الملفات المنشورة',
  'Premium is required for the extra semester. Choose another phase or activate Premium.':
      'يلزم اشتراك Premium للفصل الإضافي. اختر مرحلة أخرى أو فعّل Premium.',
  'Small steps make a meaningful day.':
      'الخطوات الصغيرة تصنع يومًا مليئًا بالإنجاز.',
  'Sort by:': 'ترتيب حسب:',
  'Start date': 'تاريخ البدء',
  'Start test trial': 'بدء الفترة التجريبية',
  'Nexora could not prepare your secure': 'تعذر على Nexora تجهيز',
  'Tap to open course →': 'اضغط لفتح المقرر ←',
  'Test Premium is active through': 'اشتراك Premium التجريبي فعال حتى',
  'This task uses a course that is no': 'تستخدم هذه المهمة مقررًا لم يعد',
  'This task will be permanently deleted from your account.':
      'سيتم حذف هذه المهمة نهائيًا من حسابك.',
  'Title A–Z': 'العنوان من أ إلى ي',
  'Title Aâ€“Z': 'العنوان من أ إلى ي',
  'Your account is registered as:': 'حسابك مسجل بصفة:',
  'Your account type is protected to keep': 'نوع حسابك محمي للحفاظ على',
  'Your personal space, at your own pace.': 'مساحتك الشخصية، بإيقاعك الخاص.',
  'Your planning features remain available,': 'ستظل ميزات التخطيط متاحة،',
  'Your semester, with more possibilities.': 'فصلك الدراسي، بإمكانات أوسع.',
  '1 hour before': 'قبل ساعة واحدة',
  '10 minutes before': 'قبل 10 دقائق',
  '15 minutes before': 'قبل 15 دقيقة',
  '30 minutes before': 'قبل 30 دقيقة',
  '5 minutes before': 'قبل 5 دقائق',
  'Academic Classrooms': 'الفصول الأكاديمية',
  'Academic Overview': 'نظرة عامة أكاديمية',
  'Account type': 'نوع الحساب',
  'Account types cannot be changed directly':
      'لا يمكن تغيير نوع الحساب مباشرةً',
  'Add': 'إضافة',
  'Add Your First Course': 'أضف مقررك الأول',
  'Add a task to start planning this day.': 'أضف مهمة لبدء التخطيط لهذا اليوم.',
  'Add selected courses': 'إضافة المقررات المحددة',
  'Add task': 'إضافة مهمة',
  'Add task for this day': 'إضافة مهمة لهذا اليوم',
  'Add your university courses to organize your tasks':
      'أضف مقرراتك الجامعية لتنظيم مهامك',
  'Allow Nexora to show notifications': 'اسمح لـ Nexora بعرض الإشعارات',
  'Allow notifications': 'السماح بالإشعارات',
  'Approve': 'موافقة',
  'Are you sure you want to sign out of your account?':
      'هل أنت متأكد من تسجيل الخروج من حسابك؟',
  'Back': 'رجوع',
  'Browse files': 'استعراض الملفات',
  'Build a study plan': 'إنشاء خطة دراسية',
  'Calendar': 'التقويم',
  'Cancel': 'إلغاء',
  'Change': 'تغيير',
  'Check your Inbox and Spam folders.':
      'تحقق من صندوق الوارد ومجلد الرسائل غير المرغوب فيها.',
  'Choose PDF': 'اختيار ملف PDF',
  'Choose Your Experience': 'اختر تجربتك',
  'Choose a plan': 'اختر خطة',
  'Choose an image or PDF from Downloads or Files':
      'اختر صورة أو ملف PDF من التنزيلات أو الملفات',
  'Choose from gallery': 'الاختيار من المعرض',
  'Choose image from gallery': 'اختر صورة من المعرض',
  'Classroom created': 'تم إنشاء الفصل الدراسي',
  'Close': 'إغلاق',
  'Completed focus sessions': 'جلسات التركيز المكتملة',
  'Continue': 'متابعة',
  'Continue response': 'متابعة الإجابة',
  'Continue without file storage': 'المتابعة دون تخزين الملفات',
  'Copy code': 'نسخ الرمز',
  'Copy material link': 'نسخ رابط المادة',
  'Correct answer:': 'الإجابة الصحيحة:',
  'Create': 'إنشاء',
  'Create a quiz': 'إنشاء اختبار',
  'Create an interactive quiz': 'إنشاء اختبار تفاعلي',
  'Create classroom': 'إنشاء فصل دراسي',
  'Create exam questions': 'إنشاء أسئلة امتحان',
  'Course Details': 'تفاصيل المقرر',
  'Course Overview': 'نظرة عامة على المقرر',
  'Course Tasks': 'مهام المقرر',
  'Create a quiz or exam in Nexora AI Assistant, then tap “Save to Question Bank” below its answer.':
      'أنشئ اختبارًا أو امتحانًا في مساعد Nexora الذكي، ثم اضغط «حفظ في بنك الأسئلة» أسفل الإجابة.',
  'Could not delete this quiz. Check your connection and try again.':
      'تعذر حذف هذا الاختبار. تحقق من اتصالك وحاول مرة أخرى.',
  'Could not load courses.': 'تعذر تحميل المقررات.',
  'Could not load lesson dates.': 'تعذر تحميل تواريخ الدروس.',
  'Could not load the Question Bank.': 'تعذر تحميل بنك الأسئلة.',
  'Could not load the lesson schedule.': 'تعذر تحميل جدول الدروس.',
  'Could not sign out. Please try again.': 'تعذر تسجيل الخروج. حاول مرة أخرى.',
  'Could not verify Premium. Check your connection and try again.':
      'تعذر التحقق من Premium. تحقق من اتصالك وحاول مرة أخرى.',
  'Course PDF files stored separately are not deleted by this action.':
      'لن يؤدي هذا الإجراء إلى حذف ملفات PDF الخاصة بالمقرر المخزنة بشكل منفصل.',
  'DAILY PLANNING': 'التخطيط اليومي',
  'Delete': 'حذف',
  'Delete PDF?': 'حذف ملف PDF؟',
  'Delete lesson': 'حذف الدرس',
  'Delete lesson?': 'حذف الدرس؟',
  'Delete quiz': 'حذف الاختبار',
  'Delete saved quiz?': 'حذف الاختبار المحفوظ؟',
  'Delete task?': 'حذف المهمة؟',
  'Done': 'تم',
  'Due date': 'تاريخ الاستحقاق',
  'Edit lesson': 'تعديل الدرس',
  'English': 'الإنجليزية',
  'Enter a task name first.': 'أدخل اسم المهمة أولًا.',
  'Every completed session counts.': 'كل جلسة مكتملة تُحتسب.',
  'Explain a topic': 'شرح موضوع',
  'File storage is unavailable': 'تخزين الملفات غير متاح',
  'Filter tasks': 'تصفية المهام',
  'Finish review': 'إنهاء المراجعة',
  'Focus': 'التركيز',
  'Focus Time': 'وقت التركيز',
  'Generate plan': 'إنشاء خطة',
  'Generate quiz': 'إنشاء اختبار',
  'Generating…': 'جارٍ الإنشاء…',
  'Go Back': 'العودة',
  'Got it': 'حسنًا',
  'High': 'عالية',
  'Invitation code copied.': 'تم نسخ رمز الدعوة.',
  'Join': 'انضمام',
  'Join a classroom': 'الانضمام إلى فصل دراسي',
  'Long Break': 'استراحة طويلة',
  'Low': 'منخفضة',
  'Manage': 'إدارة',
  'Manage lesson': 'إدارة الدرس',
  'Manage lessons': 'إدارة الدروس',
  'Manage teaching tasks': 'إدارة مهام التدريس',
  'Medium': 'متوسطة',
  'Month': 'الشهر',
  'Morning reminder': 'تذكير صباحي',
  'My Courses': 'مقرراتي',
  'No Courses Yet': 'لا توجد مقررات بعد',
  'No Tasks Yet': 'لا توجد مهام بعد',
  'No entries left to review.': 'لا توجد عناصر أخرى لمراجعتها.',
  'No files uploaded yet': 'لم يتم رفع ملفات بعد',
  'No lessons scheduled for this day.': 'لا توجد دروس مجدولة لهذا اليوم.',
  'No lessons scheduled yet': 'لا توجد دروس مجدولة بعد',
  'No matching courses': 'لا توجد مقررات مطابقة',
  'No subject selected': 'لم يتم اختيار مادة',
  'No tasks for this day': 'لا توجد مهام لهذا اليوم',
  'Not now': 'ليس الآن',
  'Not set': 'غير محدد',
  'Notes': 'ملاحظات',
  'Notification permission': 'إذن الإشعارات',
  'Notification settings': 'إعدادات الإشعارات',
  'Open quiz': 'فتح الاختبار',
  'Organize your lessons, subjects, and preparation time.':
      'نظّم دروسك وموادك ووقت التحضير.',
  'Overall Task Completion': 'إجمالي إنجاز المهام',
  'PDF lectures and course files': 'محاضرات PDF وملفات المقررات',
  'PERMISSIONS & TESTING': 'الأذونات والاختبار',
  'PREMIUM ACCESS': 'وصول Premium',
  'Personal calendar': 'التقويم الشخصي',
  'Photos already visible in your gallery': 'الصور الظاهرة بالفعل في معرضك',
  'Plan a lesson': 'جدولة درس',
  'Plan and manage your teaching sessions.': 'خطط لجلساتك التدريسية وأدرها.',
  'Plan my study week': 'خطط لأسبوعي الدراسي',
  'Plan something': 'خطط لشيء ما',
  'Please sign in again to load your courses.':
      'سجّل الدخول مجددًا لتحميل مقرراتك.',
  'Please sign in to open your Question Bank.': 'سجّل الدخول لفتح بنك الأسئلة.',
  'Please sign in to view this course.': 'سجّل الدخول لعرض هذا المقرر.',
  'Please sign in to view your courses.': 'سجّل الدخول لعرض مقرراتك.',
  'Post an announcement': 'نشر إعلان',
  'Preferred study time': 'وقت الدراسة المفضل',
  'Preparation notes': 'ملاحظات التحضير',
  'Preparing your secure file storage session...':
      'جارٍ تجهيز جلسة تخزين الملفات الآمنة...',
  'Previous': 'السابق',
  'Previous lessons': 'الدروس السابقة',
  'Prices are estimates': 'الأسعار تقديرية',
  'Publish': 'نشر',
  'Publish a paid PDF': 'نشر ملف PDF مدفوع',
  'Question Bank': 'بنك الأسئلة',
  'Question difficulty': 'مستوى صعوبة السؤال',
  'Quick actions': 'إجراءات سريعة',
  'Quiz deleted from Question Bank.': 'تم حذف الاختبار من بنك الأسئلة.',
  'Receive notifications at the reminder': 'استلام الإشعارات في وقت التذكير',
  'Reject': 'رفض',
  'Reminder time': 'وقت التذكير',
  'Reminder time has arrived.': 'حان وقت التذكير.',
  'Reset': 'إعادة ضبط',
  'Response stopped. Continue from this point when ready.':
      'تم إيقاف الإجابة. تابع من هذه النقطة عندما تكون مستعدًا.',
  'Retry': 'إعادة المحاولة',
  'Review detected courses': 'مراجعة المقررات المكتشفة',
  'Review the suggested sessions. Only selected sessions will be saved as tasks.':
      'راجع الجلسات المقترحة. سيتم حفظ الجلسات المحددة فقط كمهام.',
  'Save': 'حفظ',
  'Save selected tasks': 'حفظ المهام المحددة',
  'Save to Question Bank': 'حفظ في بنك الأسئلة',
  'Schedule your first lesson': 'جدول درسك الأول',
  'Select a course': 'اختر مقررًا',
  'Select a day to review your plans': 'اختر يومًا لمراجعة خططك',
  'Select another date to see its tasks.': 'اختر تاريخًا آخر لعرض مهامه.',
  'Selected day': 'اليوم المحدد',
  'Semester 1': 'الفصل الدراسي الأول',
  'Semester 2': 'الفصل الدراسي الثاني',
  'Send test notification': 'إرسال إشعار تجريبي',
  'Share a material link': 'مشاركة رابط مادة',
  'Sign out': 'تسجيل الخروج',
  'Sign out?': 'تسجيل الخروج؟',
  'Stay on track': 'حافظ على تقدمك',
  'Stop': 'إيقاف',
  'Stop generating': 'إيقاف التوليد',
  'Stop reading': 'إيقاف القراءة',
  'Study Materials': 'المواد الدراسية',
  'Nexora Premium': 'Nexora Premium',
  'TASK REMINDERS': 'تذكيرات المهام',
  'TEACHING WORKSPACE': 'مساحة عمل التدريس',
  'TEST MODE • purchases do not charge money':
      'وضع الاختبار • لن يتم تحصيل أموال للمشتريات',
  'Take a photo': 'التقاط صورة',
  'Task Progress': 'تقدم المهام',
  'Task details': 'تفاصيل المهمة',
  'Task reminder': 'تذكير المهمة',
  'Task reminders': 'تذكيرات المهام',
  'Tasks associated with this course will appear here.':
      'ستظهر هنا المهام المرتبطة بهذا المقرر.',
  'Tasks for this day': 'مهام هذا اليوم',
  'Teacher approvals': 'طلبات اعتماد المعلمين',
  'Tell us how you want to use your planner.': 'أخبرنا كيف تريد استخدام مخططك.',
  'Test purchase': 'عملية شراء تجريبية',
  'The PDF library could not load.': 'تعذر تحميل مكتبة ملفات PDF.',
  'The morning reminder is scheduled daily.':
      'تمت جدولة التذكير الصباحي يوميًا.',
  'The previously linked subject is no longer available.':
      'المادة المرتبطة سابقًا لم تعد متاحة.',
  'Thinking...': 'جارٍ التفكير...',
  'Time remaining': 'الوقت المتبقي',
  'Timer Settings': 'إعدادات المؤقت',
  'Today': 'اليوم',
  'Your schedule': 'جدولك',
  'Lessons and calendar in one place.': 'الدروس والتقويم في مكان واحد.',
  'Lessons': 'الدروس',
  'More': 'المزيد',
  'More for your teaching workspace': 'المزيد لمساحة عملك التدريسية',
  'Teaching tools and preferences.': 'أدوات التدريس والتفضيلات.',
  'Subjects': 'المواد الدراسية',
  'Courses and teaching materials': 'المقررات والمواد التعليمية',
  'AI Assistant': 'المساعد الذكي',
  'Prepare lessons and study materials': 'حضّر الدروس والمواد الدراسية',
  'Start a focused work session': 'ابدأ جلسة عمل مركزة',
  'Choose your reminder preferences': 'اختر تفضيلات التذكير',
  'Tools & attachments': 'الأدوات والمرفقات',
  'Try Again': 'حاول مرة أخرى',
  'Try Premium': 'جرّب Premium',
  'Unable to check your account.': 'تعذر التحقق من حسابك.',
  'Unable to load course materials.': 'تعذر تحميل مواد المقرر.',
  'Unable to load course tasks.': 'تعذر تحميل مهام المقرر.',
  'Unable to load profile': 'تعذر تحميل الملف الشخصي',
  'Unable to load your profile.': 'تعذر تحميل ملفك الشخصي.',
  'Unable to load your tasks': 'تعذر تحميل مهامك',
  'Unable to open PDF': 'تعذر فتح ملف PDF',
  'Unlock PDF': 'فتح ملف PDF',
  'Upcoming lessons': 'الدروس القادمة',
  'Upload your first PDF lecture.': 'ارفع أول محاضرة PDF.',
  'Used for quizzes and exam questions': 'يُستخدم للاختبارات وأسئلة الامتحانات',
  'Verify your email': 'تحقق من بريدك الإلكتروني',
  'View all': 'عرض الكل',
  'View all tasks': 'عرض جميع المهام',
  'View plans': 'عرض الخطط',
  'View your task list': 'عرض قائمة مهامك',
  'Week': 'الأسبوع',
  'Weekly view': 'عرض أسبوعي',
  'You can schedule a lesson without a subject.':
      'يمكنك جدولة درس دون اختيار مادة.',
  'You have no saved courses yet.': 'ليس لديك مقررات محفوظة بعد.',
  'Your Question Bank is empty': 'بنك الأسئلة فارغ',
  'Your Subjects': 'موادك الدراسية',
  'Your Teaching Schedule': 'جدولك التدريسي',
  'Your progress': 'تقدمك',
  'Your result': 'نتيجتك',
};
