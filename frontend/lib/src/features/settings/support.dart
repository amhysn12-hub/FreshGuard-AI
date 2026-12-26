import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

const version = 'Fresh Guard  •  0.1.0+1';

enum Topic {
  alerts(Icons.notifications_none, 'إدارة الإشعارات', 'Manage notifications'),
  privacy(Icons.privacy_tip_outlined, 'سياسة الخصوصية', 'Privacy policy'),
  terms(Icons.description_outlined, 'الشروط والأحكام', 'Terms of use'),
  help(Icons.help_outline, 'الأسئلة الشائعة', 'Frequently asked questions'),
  contact(Icons.mail_outline, 'تواصل معنا', 'Contact us'),
  about(Icons.info_outline, 'حول التطبيق', 'About');

  const Topic(this.icon, this.ar, this.en);
  final IconData icon;
  final String ar, en;
  String label(bool arabic) => arabic ? ar : en;
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key, required this.topic});
  final Topic topic;
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String a, String e) => ar ? a : e;
    final faq = [
      (
        tr('أين أجد شحناتي؟', 'Where are my shipments?'),
        tr(
          'افتح شحناتي من الشريط السفلي واختر التصدير أو الاستيراد.',
          'Open My shipments and choose exports or imports.',
        ),
      ),
      (
        tr('كيف أنسخ معرّف التاجر؟', 'How do I copy my ID?'),
        tr(
          'اضغط على المعرّف تحت اسمك في حسابي.',
          'Tap the ID below your name in Account.',
        ),
      ),
      (
        tr('لماذا اختفى حسابي؟', 'Why did my account disappear?'),
        tr(
          'الحسابات تجريبية وتُفقد عند إغلاق التطبيق بالكامل. أنشئ حسابًا تجريبيًا جديدًا.',
          'Accounts are temporary. Create a new test account after restarting the app.',
        ),
      ),
      (
        tr('هل أغيّر حرارة الشاحنة هنا؟', 'Does this control refrigeration?'),
        tr(
          'تغيير الوحدة يحدد طريقة عرض الحرارة فقط. لا يوجد اتصال بمعدات الشاحنة.',
          'The unit affects display only. No truck equipment is connected.',
        ),
      ),
    ];
    final body = switch (topic) {
      Topic.alerts => Center(
        child: Text(
          tr('قريبًا', 'Coming Soon'),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: context.ink,
          ),
        ),
      ),
      Topic.help => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          for (final q in faq)
            Card(
              child: ExpansionTile(
                title: Text(q.$1),
                childrenPadding: const EdgeInsets.all(16),
                children: [Text(q.$2)],
              ),
            ),
        ],
      ),
      _ => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (topic == Topic.about) ...[
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.asset(
                  'assets/images/logo/fresh_guard_original.jpeg',
                  width: 184,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(version, textAlign: TextAlign.center),
          ],
          if (topic == Topic.privacy || topic == Topic.terms)
            Text(
              tr('مسودة للنسخة التجريبية', 'Prototype draft'),
              style: TextStyle(
                color: context.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          const SizedBox(height: 18),
          Text(switch (topic) {
            Topic.privacy => tr(
              'استخدم بيانات وهمية فقط. يحتفظ التطبيق ببيانات الهوية والتواصل والمنشأة والصورة المختارة وبصمة كلمة المرور في الذاكرة لإنشاء الحساب وعرضه والتحقق من الدخول. يبقى الحساب بعد تسجيل الخروج ويختفي عند إنهاء عملية التطبيق.\n\nتُحفظ اللغة والمظهر ووحدة الحرارة محليًا على الجهاز. عند نسخ معرّفك ينتقل إلى حافظة النظام.',
              'Use fictional data only. Identity, contact and business details, the selected photo and a password hash stay in memory for account display and authentication. Signing out retains the account until the app process ends.\n\nLanguage, theme and temperature units are stored on this device. Copying your ID places it on the system clipboard.',
            ),
            Topic.terms => tr(
              'هذا العرض للمحاكاة فقط. استخدم حسابًا تجريبيًا ولا تدخل بيانات حقيقية لأشخاص أو منشآت. لا تستخدم صورًا دون إذن.\n\nالشحنات المعروضة أمثلة. لا تعتمد على النتائج التجريبية لتشخيص الأمراض أو ضبط التبريد أو اتخاذ قرارات تجارية.',
              'This simulation is for demonstration. Use test accounts and fictional business details. Only select photos you have permission to use.\n\nShipments are examples. Do not rely on simulated results for diagnosis, refrigeration or commercial decisions.',
            ),
            Topic.contact => tr(
              'لم تُضف قنوات تواصل رسمية بعد. راجع الأسئلة الشائعة للمساعدة.',
              'Official contact channels are pending. See the FAQ for help.',
            ),
            _ => tr(
              'مشروع تجريبي لمحاكاة متابعة شحنات الفواكه، يهدف إلى عرض مراحل نضوج الموز ومؤشرات إصابة التفاح من فيديوهات اختبار.',
              'A fruit shipment simulation designed to display banana ripeness and signs of apple disease from test videos.',
            ),
          }, style: TextStyle(fontSize: 16, height: 1.9, color: context.ink)),
          if (topic == Topic.contact)
            TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => const SupportScreen(topic: Topic.help),
                ),
              ),
              child: Text(Topic.help.label(ar)),
            ),
        ],
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(topic.label(ar))),
      body: SafeArea(child: body),
    );
  }
}
