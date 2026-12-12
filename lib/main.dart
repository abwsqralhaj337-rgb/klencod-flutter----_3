
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QuranApp());
}

const Color green = Color(0xFF075B45);
const Color darkGreen = Color(0xFF064735);
const Color gold = Color(0xFFD5AD55);
const Color cream = Color(0xFFF7F5ED);

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'بالقرآن نحيا',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          primary: green,
          secondary: gold,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: green,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        fontFamily: 'Arial',
      ),
      home: const MainScreen(),
    );
  }
}

class Surah {
  final int number;
  final String name;
  final int verses;

  Surah({
    required this.number,
    required this.name,
    required this.verses,
  });

  factory Surah.fromJson(Map<String, dynamic> json) {
    return Surah(
      number: json['number'] as int,
      name: json['name'] as String,
      verses: json['numberOfAyahs'] as int,
    );
  }
}

class QuranPlan {
  String id;
  String name;
  int surahNumber;
  String surahName;
  int totalVerses;
  DateTime startDate;
  DateTime endDate;
  int dailyTarget;
  Map<String, int> dailyProgress;
  Map<String, bool> dailyReview;

  QuranPlan({
    required this.id,
    required this.name,
    required this.surahNumber,
    required this.surahName,
    required this.totalVerses,
    required this.startDate,
    required this.endDate,
    required this.dailyTarget,
    Map<String, int>? dailyProgress,
    Map<String, bool>? dailyReview,
  })  : dailyProgress = dailyProgress ?? {},
        dailyReview = dailyReview ?? {};

  int get completed {
    return dailyProgress.values.fold(0, (a, b) => a + b);
  }

  double get progress {
    if (totalVerses <= 0) return 0;
    return (completed / totalVerses).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'surahNumber': surahNumber,
        'surahName': surahName,
        'totalVerses': totalVerses,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'dailyTarget': dailyTarget,
        'dailyProgress': dailyProgress,
        'dailyReview': dailyReview,
      };

  factory QuranPlan.fromJson(Map<String, dynamic> json) {
    return QuranPlan(
      id: json['id'] as String,
      name: json['name'] as String,
      surahNumber: json['surahNumber'] as int,
      surahName: json['surahName'] as String,
      totalVerses: json['totalVerses'] as int,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      dailyTarget: json['dailyTarget'] as int,
      dailyProgress: Map<String, int>.from(
        (json['dailyProgress'] as Map?) ?? {},
      ),
      dailyReview: Map<String, bool>.from(
        (json['dailyReview'] as Map?) ?? {},
      ),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int selectedTab = 0;
  List<QuranPlan> plans = [];
  List<Surah> surahs = [];
  bool loadingSurahs = true;
  String? surahError;

  @override
  void initState() {
    super.initState();
    loadPlans();
    loadSurahs();
  }

  Future<void> loadPlans() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('quran_plans');

    if (saved != null) {
      try {
        final List<dynamic> decoded = jsonDecode(saved);
        plans = decoded
            .map((item) => QuranPlan.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .toList();
      } catch (_) {
        plans = [];
      }
    }

    if (mounted) setState(() {});
  }

  Future<void> savePlans() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(
      plans.map((plan) => plan.toJson()).toList(),
    );
    await prefs.setString('quran_plans', encoded);
  }

  Future<void> loadSurahs() async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 15);

      final request = await client.getUrl(
        Uri.parse('https://api.alquran.cloud/v1/surah'),
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      client.close();

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل السور');
      }

      final decoded = jsonDecode(body);
      final List<dynamic> data = decoded['data'];

      surahs = data
          .map((item) => Surah.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList();

      surahError = null;
    } catch (_) {
      surahError = 'تعذر الاتصال بالإنترنت. تحقق من اتصالك ثم أعد المحاولة.';
    }

    if (mounted) {
      setState(() {
        loadingSurahs = false;
      });
    }
  }

  String dateText(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  String todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<DateTime?> chooseDate(DateTime initial) async {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: green,
              onPrimary: Colors.white,
              secondary: gold,
            ),
          ),
          child: child!,
        );
      },
    );
  }

  Future<void> createPlan() async {
    if (loadingSurahs) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتظر حتى يتم تحميل أسماء السور')),
      );
      return;
    }

    if (surahs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحميل السور. تحقق من الإنترنت')),
      );
      return;
    }

    final nameController = TextEditingController();
    final targetController = TextEditingController(text: '5');

    Surah selectedSurah = surahs.first;
    DateTime start = DateTime.now();
    DateTime end = DateTime.now().add(const Duration(days: 30));
    String planType = 'جاهزة';
    String duration = 'شهر';

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            int target = int.tryParse(targetController.text) ?? 1;
            target = target.clamp(1, selectedSurah.verses);

            return AlertDialog(
              title: const Text(
                'إنشاء خطة حفظ جديدة',
                textAlign: TextAlign.center,
                style: TextStyle(color: green, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('نوع الخطة'),
                    DropdownButton<String>(
                      value: planType,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: 'جاهزة',
                          child: Text('خطة جاهزة'),
                        ),
                        DropdownMenuItem(
                          value: 'مخصصة',
                          child: Text('خطة مخصصة'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => planType = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'اسم الخطة (اختياري)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('اختر السورة'),
                    DropdownButton<int>(
                      value: selectedSurah.number,
                      isExpanded: true,
                      items: surahs.map((surah) {
                        return DropdownMenuItem<int>(
                          value: surah.number,
                          child: Text(
                            '${surah.name} - ${surah.verses} آية',
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          selectedSurah = surahs.firstWhere(
                            (s) => s.number == value,
                          );
                          int current =
                              int.tryParse(targetController.text) ?? 1;
                          if (current > selectedSurah.verses) {
                            targetController.text =
                                selectedSurah.verses.toString();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text('مدة الخطة'),
                    DropdownButton<String>(
                      value: duration,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: 'شهر', child: Text('شهر')),
                        DropdownMenuItem(
                          value: '3 أشهر',
                          child: Text('3 أشهر'),
                        ),
                        DropdownMenuItem(
                          value: '6 أشهر',
                          child: Text('6 أشهر'),
                        ),
                        DropdownMenuItem(
                          value: 'سنة',
                          child: Text('سنة')),
                        DropdownMenuItem(
                          value: 'مخصصة',
                          child: Text('مدة مخصصة'),
                        ),
                      ],
                      onChanged: (value) async {
                        if (value == null) return;
                        setDialogState(() => duration = value);

                        if (value != 'مخصصة') {
                          int days = 30;
                          if (value == '3 أشهر') days = 90;
                          if (value == '6 أشهر') days = 180;
                          if (value == 'سنة') days = 365;
                          setDialogState(() {
                            end = start.add(Duration(days: days));
                          });
                        } else {
                          final picked = await chooseDate(end);
                          if (picked != null) {
                            setDialogState(() => end = picked);
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await chooseDate(start);
                        if (picked != null) {
                          setDialogState(() {
                            start = picked;
                            if (end.isBefore(start)) {
                              end = start.add(const Duration(days: 30));
                            }
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text('تاريخ البداية: ${dateText(start)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await chooseDate(end);
                        if (picked != null && !picked.isBefore(start)) {
                          setDialogState(() {
                            end = picked;
                            duration = 'مخصصة';
                          });
                        }
                      },
                      icon: const Icon(Icons.event),
                      label: Text('تاريخ النهاية: ${dateText(end)}'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: targetController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'عدد الآيات المستهدفة يوميًا',
                        helperText:
                            'عدد آيات السورة: ${selectedSurah.verses}',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: green,
                  ),
                  onPressed: () async {
                    final parsed =
                        int.tryParse(targetController.text.trim());

                    if (parsed == null ||
                        parsed < 1 ||
                        parsed > selectedSurah.verses ||
                        end.isBefore(start)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تحقق من الهدف والتواريخ'),
                        ),
                      );
                      return;
                    }

                    final plan = QuranPlan(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: nameController.text.trim().isEmpty
                          ? 'خطة ${selectedSurah.name}'
                          : nameController.text.trim(),
                      surahNumber: selectedSurah.number,
                      surahName: selectedSurah.name,
                      totalVerses: selectedSurah.verses,
                      startDate: start,
                      endDate: end,
                      dailyTarget: parsed,
                    );

                    setState(() {
                      plans.add(plan);
                    });

                    await savePlans();

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: const Text('حفظ الخطة'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    targetController.dispose();
  }

  Future<void> recordProgress(QuranPlan plan) async {
    final controller = TextEditingController(
      text: plan.dailyTarget.toString(),
    );

    final amount = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('تسجيل الحفظ اليومي'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'كم آية حفظت اليوم؟',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  int.tryParse(controller.text.trim()),
                );
              },
              child: const Text('تسجيل'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (amount == null || amount <= 0) return;

    final remaining = plan.totalVerses - plan.completed;

    if (amount > remaining) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('المتبقي في السورة $remaining آية فقط'),
        ),
      );
      return;
    }

    final key = todayKey();
    final current = plan.dailyProgress[key] ?? 0;

    setState(() {
      plan.dailyProgress[key] = current + amount;
    });

    await savePlans();
  }

  Future<void> toggleReview(QuranPlan plan) async {
    final key = todayKey();

    setState(() {
      plan.dailyReview[key] = !(plan.dailyReview[key] ?? false);
    });

    await savePlans();
  }

  Future<void> deletePlan(QuranPlan plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الخطة'),
        content: Text('هل تريد حذف "${plan.name}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => plans.removeWhere((p) => p.id == plan.id));
      await savePlans();
    }
  }

  Widget buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [green, darkGreen],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: const Column(
        children: [
          Icon(Icons.menu_book_rounded, color: gold, size: 48),
          SizedBox(height: 8),
          Text(
            'بِالْقُرْآنِ نَحْيَا',
            style: TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'رحلتك المباركة لحفظ كتاب الله',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget buildHome() {
    final total = plans.fold<int>(0, (sum, p) => sum + p.totalVerses);
    final completed = plans.fold<int>(0, (sum, p) => sum + p.completed);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        buildHeader(),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'مرحبًا بك في رحلتك مع القرآن',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: green,
                ),
                textAlign: TextAlign.right,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: statCard(
                      'خطط الحفظ',
                      plans.length.toString(),
                      Icons.assignment_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: statCard(
                      'الآيات المحفوظة',
                      completed.toString(),
                      Icons.auto_stories,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              statCard(
                'إجمالي الآيات المستهدفة',
                total.toString(),
                Icons.flag_outlined,
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: createPlan,
                icon: const Icon(Icons.add),
                label: const Text('إنشاء خطة حفظ جديدة'),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  padding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'خططي الحالية',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: green,
                ),
                textAlign: TextAlign.right,
              ),
              const SizedBox(height: 10),
              if (plans.isEmpty)
                emptyMessage('لم تنشئ خطة بعد. ابدأ رحلتك بحفظ القرآن.')
              else
                ...plans.map((plan) => planCard(plan)),
            ],
          ),
        ),
      ],
    );
  }

  Widget statCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold.withOpacity(0.55)),
      ),
      child: Row(
        children: [
          Icon(icon, color: gold, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(title, style: const TextStyle(color: Colors.black54)),
                Text(
                  value,
                  style: const TextStyle(
                    color: green,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget planCard(QuranPlan plan) {
    final today = todayKey();
    final todayProgress = plan.dailyProgress[today] ?? 0;
    final reviewed = plan.dailyReview[today] ?? false;

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: gold.withOpacity(0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => deletePlan(plan),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: 'حذف الخطة',
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      plan.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: green,
                      ),
                    ),
                    Text(
                      'سورة ${plan.surahName}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(),
            Text('المدة: ${dateText(plan.startDate)} إلى ${dateText(plan.endDate)}'),
            const SizedBox(height: 7),
            Text('الهدف اليومي: ${plan.dailyTarget} آيات'),
            const SizedBox(height: 7),
            Text('المحفوظ: ${plan.completed} من ${plan.totalVerses} آية'),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: plan.progress,
                minHeight: 10,
                backgroundColor: Colors.grey.shade200,
                color: green,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${(plan.progress * 100).round()}% مكتمل',
              textAlign: TextAlign.left,
              style: const TextStyle(
                color: green,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            Text(
              'إنجاز اليوم: $todayProgress آية',
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: plan.completed >= plan.totalVerses
                  ? null
                  : () => recordProgress(plan),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('تسجيل الحفظ اليوم'),
              style: FilledButton.styleFrom(backgroundColor: green),
            ),
            OutlinedButton.icon(
              onPressed: () => toggleReview(plan),
              icon: Icon(
                reviewed ? Icons.check_circle : Icons.refresh,
                color: green,
              ),
              label: Text(
                reviewed ? 'تمت مراجعة اليوم' : 'تسجيل مراجعة اليوم',
                style: const TextStyle(color: green),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget emptyMessage(String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.menu_book, color: gold, size: 45),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget buildPlans() {
    return Scaffold(
      appBar: AppBar(title: const Text('خطط حفظ القرآن')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: createPlan,
            icon: const Icon(Icons.add),
            label: const Text('إنشاء خطة جديدة'),
            style: FilledButton.styleFrom(backgroundColor: green),
          ),
          const SizedBox(height: 15),
          if (plans.isEmpty)
            emptyMessage('لا توجد خطط حفظ حتى الآن')
          else
            ...plans.map((plan) => planCard(plan)),
        ],
      ),
    );
  }

  Widget buildAchievements() {
    final completedPlans =
        plans.where((plan) => plan.completed >= plan.totalVerses).length;
    final totalSaved =
        plans.fold<int>(0, (sum, plan) => sum + plan.completed);
    final reviews = plans.fold<int>(
      0,
      (sum, plan) =>
          sum + plan.dailyReview.values.where((value) => value).length,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('إنجازاتي')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.emoji_events, color: gold, size: 75),
          const SizedBox(height: 10),
          const Text(
            'إنجازاتك في رحلة الحفظ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: green,
            ),
          ),
          const SizedBox(height: 20),
          statCard('إجمالي الآيات المسجلة', totalSaved.toString(),
              Icons.auto_stories),
          const SizedBox(height: 10),
          statCard('الخطط المكتملة', completedPlans.toString(),
              Icons.workspace_premium),
          const SizedBox(height: 10),
          statCard('مرات تسجيل المراجعة', reviews.toString(),
              Icons.refresh),
          const SizedBox(height: 15),
          const Text(
            'تذكير: تسجيل الحفظ والمراجعة وسيلة لتنظيم رحلتك، ويظل التثبت من الحفظ بالتسميع والمراجعة مع معلم أو متقن أمرًا مهمًا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, height: 1.7),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: selectedTab,
        children: [
          buildHome(),
          buildPlans(),
          buildAchievements(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (index) {
          setState(() => selectedTab = index);
        },
        indicatorColor: gold.withOpacity(0.25),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: green),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book, color: green),
            label: 'خطط الحفظ',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events, color: green),
            label: 'إنجازاتي',
          ),
        ],
      ),
    );
  }
}
