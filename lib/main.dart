import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const Color forest = Color(0xFF123D32);
const Color darkForest = Color(0xFF092A23);
const Color gold = Color(0xFFC9A45C);
const Color pageColor = Color(0xFFFFF9EA);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BsharQuranApp());
}

class BsharQuranApp extends StatelessWidget {
  const BsharQuranApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'قرآن كريم',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: forest),
          scaffoldBackgroundColor: const Color(0xFFF1EBDD),
          appBarTheme: const AppBarTheme(elevation: 0),
        ),
        home: const QuranReader(),
      );
}

class QuranReader extends StatefulWidget {
  const QuranReader({super.key});

  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> {
  final PageController _pageController = PageController();
  int _pageNumber = 1;
  int _bookmarkPage = 0;
  List<dynamic> _surahs = [];
  bool _loadingSurahs = false;

  @override
  void initState() {
    super.initState();
    _initialize();
    _loadSurahs();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final lastPage = (prefs.getInt('lastPage') ?? 1).clamp(1, 604).toInt();
    final bookmark = (prefs.getInt('bookmarkPage') ?? 0).clamp(0, 604).toInt();
    if (!mounted) return;
    setState(() {
      _pageNumber = lastPage;
      _bookmarkPage = bookmark;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(lastPage - 1);
      }
    });
  }

  Future<void> _loadSurahs() async {
    if (_loadingSurahs) return;
    setState(() => _loadingSurahs = true);
    try {
      final response = await http
          .get(Uri.parse('https://api.alquran.cloud/v1/surah'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) throw Exception('Network error');
      final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final data = decoded['data'] as List<dynamic>;
      if (mounted) setState(() => _surahs = data);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحميل أسماء السور. تحقق من اتصال الإنترنت ثم أعد المحاولة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSurahs = false);
    }
  }

  Future<void> _savePage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lastPage', page);
  }

  Future<void> _onPageChanged(int index) async {
    final page = index + 1;
    if (mounted) setState(() => _pageNumber = page);
    await _savePage(page);
  }

  Future<void> _goToPage(int value) async {
    final target = value.clamp(1, 604).toInt();
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        target - 1,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _openSurah(Map<String, dynamic> surah, BuildContext sheetContext) async {
    final number = surah['number'] as int;
    try {
      final response = await http
          .get(Uri.parse('https://api.alquran.cloud/v1/surah/$number'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) throw Exception('Network error');
      final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final ayahs = (decoded['data'] as Map<String, dynamic>)['ayahs'] as List<dynamic>;
      final firstPage = (ayahs.first as Map<String, dynamic>)['page'] as int;
      if (!mounted) return;
      Navigator.pop(sheetContext);
      await _goToPage(firstPage);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديد صفحة السورة. تحقق من الإنترنت.')),
      );
    }
  }

  void _showSurahs() {
    String query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pageColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.86,
              child: Column(children: [
                Container(
                  width: 42,
                  height: 5,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(color: gold.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(9)),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Row(children: [
                    Icon(Icons.menu_book_rounded, color: gold, size: 26),
                    SizedBox(width: 10),
                    Text('فهرس السور', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: forest)),
                    Spacer(),
                    Text('114 سورة', style: TextStyle(color: forest, fontWeight: FontWeight.w600)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: TextField(
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم السورة...',
                      prefixIcon: const Icon(Icons.search, color: forest),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                    onChanged: (value) => setSheetState(() => query = value.trim()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Row(children: [
                    Expanded(child: _quickPageAction(
                      icon: Icons.history_rounded,
                      label: 'آخر قراءة • صفحة $_pageNumber',
                      onTap: () { Navigator.pop(sheetContext); _goToPage(_pageNumber); },
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _quickPageAction(
                      icon: Icons.bookmark_rounded,
                      label: 'المحفوظة',
                      onTap: () {
                        Navigator.pop(sheetContext);
                        if (_bookmarkPage > 0) {
                          _goToPage(_bookmarkPage);
                        } else {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(content: Text('لم تحفظ صفحة بعد')),
                          );
                        }
                      },
                    )),
                  ]),
                ),
                Expanded(
                  child: _loadingSurahs && _surahs.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: forest))
                      : _surahs.isEmpty
                          ? Center(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                const Text('لم يتم تحميل فهرس السور'),
                                const SizedBox(height: 10),
                                FilledButton.icon(onPressed: _loadSurahs, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
                              ]),
                            )
                          : Builder(builder: (context) {
                              final filtered = _surahs.where((item) {
                                final surah = item as Map<String, dynamic>;
                                final name = (surah['name'] as String).replaceAll('سُورَةُ', '').trim();
                                return name.contains(query) || '${surah['number']}'.contains(query);
                              }).toList();
                              if (filtered.isEmpty) return const Center(child: Text('لا توجد سورة بهذا الاسم'));
                              return ListView.separated(
                                padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 7),
                                itemBuilder: (context, index) {
                                  final surah = filtered[index] as Map<String, dynamic>;
                                  final name = (surah['name'] as String).replaceAll('سُورَةُ', '').trim();
                                  final isMeccan = surah['revelationType'] == 'Meccan';
                                  return Material(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(15),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(15),
                                      onTap: () => _openSurah(surah, sheetContext),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                                        child: Row(children: [
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(color: forest, borderRadius: BorderRadius.circular(13)),
                                            alignment: Alignment.center,
                                            child: Text('${surah['number']}', style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                                          ),
                                          const SizedBox(width: 13),
                                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: forest)),
                                            const SizedBox(height: 3),
                                            Text('${surah['numberOfAyahs']} آية  •  ${isMeccan ? 'مكية' : 'مدنية'}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                          ])),
                                          const Icon(Icons.chevron_left_rounded, color: gold),
                                        ]),
                                      ),
                                    ),
                                  );
                                },
                              );
                            }),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  void _showContact() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: pageColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.support_agent_rounded, color: forest, size: 38),
              const SizedBox(height: 8),
              const Text('تواصل مع المطوّر', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: forest)),
              const SizedBox(height: 5),
              const Text('يسعدنا استقبال اقتراحاتكم وملاحظاتكم', style: TextStyle(color: Colors.black54)),
              const SizedBox(height: 20),
              _contactButton(
                icon: Icons.chat_rounded,
                label: 'تواصل عبر واتساب',
                color: const Color(0xFF168A55),
                onTap: () => _openExternal(Uri.parse('https://wa.me/967773332124')),
              ),
              const SizedBox(height: 11),
              _contactButton(
                icon: Icons.camera_alt_rounded,
                label: 'تابعنا على إنستغرام',
                color: const Color(0xFF9A3C72),
                onTap: () => _openExternal(Uri.parse('https://www.instagram.com/sjn5t?gwpx=OTA0N2N1c250dGU3')),
              ),
              const SizedBox(height: 10),
              const Text('تطوير وبرمجة BSHAR', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر فتح الرابط')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر فتح الرابط')));
    }
  }

  Widget _contactButton({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
    );
  }

  Widget _quickPageAction({required IconData icon, required String label, required VoidCallback onTap}) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(foregroundColor: forest, side: const BorderSide(color: gold), padding: const EdgeInsets.symmetric(vertical: 12)),
    );
  }

  void _showPageDialog() {
    final controller = TextEditingController(text: '$_pageNumber');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('الانتقال إلى صفحة'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'أدخل رقم الصفحة من 1 إلى 604', border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final value = int.tryParse(controller.text);
                Navigator.pop(dialogContext);
                if (value != null && value >= 1 && value <= 604) {
                  _goToPage(value);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رقم الصفحة يجب أن يكون بين 1 و604')));
                }
              },
              child: const Text('انتقال'),
            ),
          ],
        ),
      ),
    ).then((_) => controller.dispose());
  }

  Future<void> _toggleBookmark() async {
    final next = _bookmarkPage == _pageNumber ? 0 : _pageNumber;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('bookmarkPage', next);
    if (!mounted) return;
    setState(() => _bookmarkPage = next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(next == 0 ? 'تم حذف العلامة المرجعية' : 'تم حفظ موضع القراءة')),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: darkForest,
            foregroundColor: Colors.white,
            centerTitle: true,
            title: const Column(children: [
              Text('قرآن كريم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
              Text('تطوير وبرمجة BSHAR', style: TextStyle(color: gold, fontSize: 11)),
            ]),
            actions: [
              IconButton(tooltip: 'تواصل مع المطوّر', onPressed: _showContact, icon: const Icon(Icons.support_agent_rounded, color: gold)),
              IconButton(tooltip: 'فهرس السور', onPressed: _showSurahs, icon: const Icon(Icons.menu_book_rounded)),
            ],
          ),
          body: Column(children: [
            Container(
              color: forest,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                const Icon(Icons.auto_stories, color: gold, size: 20),
                const SizedBox(width: 9),
                const Expanded(child: Text('مصحف المدينة المنورة • صور الصفحات الأصلية', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                Text('$_pageNumber / 604', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: 604,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final page = index + 1;
                  return Container(
                    margin: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: pageColor,
                      border: Border.all(color: gold, width: 1.2),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 8, offset: Offset(0, 2))],
                    ),
                    child: Image.asset(
                      'assets/mushaf/$page.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Text('تعذر عرض صورة الصفحة. أعد بناء التطبيق من GitHub Actions.', textAlign: TextAlign.center),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]),
              child: SafeArea(
                top: false,
                child: Row(children: [
                  IconButton(tooltip: 'الصفحة السابقة', onPressed: _pageNumber > 1 ? () => _goToPage(_pageNumber - 1) : null, icon: const Icon(Icons.chevron_right)),
                  Expanded(child: Slider(value: _pageNumber.toDouble(), min: 1, max: 604, divisions: 603, activeColor: forest, onChanged: (v) => _goToPage(v.round()))),
                  IconButton(tooltip: 'الصفحة التالية', onPressed: _pageNumber < 604 ? () => _goToPage(_pageNumber + 1) : null, icon: const Icon(Icons.chevron_left)),
                  IconButton(tooltip: 'حفظ موضع القراءة', onPressed: _toggleBookmark, icon: Icon(_bookmarkPage == _pageNumber ? Icons.bookmark : Icons.bookmark_border, color: _bookmarkPage == _pageNumber ? gold : forest)),
                  IconButton(tooltip: 'رقم الصفحة', onPressed: _showPageDialog, icon: const Icon(Icons.find_in_page, color: forest)),
                ]),
              ),
            ),
          ]),
        ),
      );
}
