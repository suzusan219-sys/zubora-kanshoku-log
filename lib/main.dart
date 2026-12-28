// ============================================================
// ずぼら間食ログ
//
// 主食（朝・昼・晩）以外の間食・サブだけを、
// タップで記録するアプリです。
//
// コードの読み方（おすすめの順番）
// 1. Food と FoodLog：データの形
// 2. initialFoods：最初から入っている8品目
// 3. addLog：タップしたときに記録する処理
// 4. buildTodayPage / buildCalendarPage / buildFoodsPage：画面
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ZuboraKanshokuApp());
}

class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class ZuboraKanshokuApp extends StatelessWidget {
  const ZuboraKanshokuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ずぼら間食ログ',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const NoStretchScrollBehavior(),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        scaffoldBackgroundColor: const Color(0xFFFFFBF2),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

// ============================================================
// データの形
// ============================================================

/// よく食べる間食・サブ1品目のデータ
class Food {
  Food({
    required this.id,
    required this.name,
    required this.calorie,
    required this.protein,
    required this.emoji,
  });

  String id;
  String name;
  int calorie; // kcal
  double protein; // タンパク質（g）
  String emoji;

  // 保存できる形（Map）に変える
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'calorie': calorie,
      'protein': protein,
      'emoji': emoji,
    };
  }

  // 保存した形から Food に戻す
  factory Food.fromJson(Map<String, dynamic> json) {
    return Food(
      id: json['id'] as String,
      name: json['name'] as String,
      calorie: (json['calorie'] as num).toInt(),
      protein: (json['protein'] as num).toDouble(),
      emoji: json['emoji'] as String? ?? '🍽️',
    );
  }
}

/// 食べた記録1件のデータ
///
/// 品目をあとから編集しても過去の記録が変わらないように、
/// 名前・カロリー・タンパク質を記録時点の値で保存します。
class FoodLog {
  FoodLog({
    required this.id,
    required this.foodName,
    required this.calorie,
    required this.protein,
    required this.date,
  });

  String id;
  String foodName;
  int calorie;
  double protein;
  String date; // 例：2026-12-18

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'foodName': foodName,
      'calorie': calorie,
      'protein': protein,
      'date': date,
    };
  }

  factory FoodLog.fromJson(Map<String, dynamic> json) {
    return FoodLog(
      id: json['id'] as String,
      foodName: json['foodName'] as String,
      calorie: (json['calorie'] as num).toInt(),
      protein: (json['protein'] as num).toDouble(),
      date: json['date'] as String,
    );
  }
}

/// 最初から入っている8品目
///
/// カロリーとタンパク質は目安です。
/// アプリの「品目」タブから編集できます。
List<Food> initialFoods() {
  return [
    Food(id: 'food1', name: 'サラダチキン', calorie: 120, protein: 21, emoji: '🍗'),
    Food(id: 'food2', name: 'パックご飯', calorie: 300, protein: 5, emoji: '🍚'),
    Food(id: 'food3', name: '納豆', calorie: 80, protein: 7, emoji: '🫘'),
    Food(id: 'food4', name: 'ゆで卵', calorie: 80, protein: 6, emoji: '🥚'),
    Food(id: 'food5', name: 'プロテインドリンク', calorie: 100, protein: 15, emoji: '🥛'),
    Food(id: 'food6', name: 'ヨーグルト', calorie: 60, protein: 4, emoji: '🥣'),
    Food(id: 'food7', name: 'ひじき煮', calorie: 15, protein: 1, emoji: '🌿'),
    Food(id: 'food8', name: 'インスタント味噌汁', calorie: 30, protein: 2, emoji: '🍲'),
  ];
}

/// DateTime を「2026-12-18」のような文字列に変える
String dateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// タンパク質の表示用
/// 21.0 は「21」、6.5 は「6.5」と表示します。
String formatProtein(double protein) {
  if (protein % 1 == 0) {
    return protein.toInt().toString();
  }
  return protein.toStringAsFixed(1);
}

// ============================================================
// メイン画面
// ============================================================

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Food> foods = initialFoods();
  List<FoodLog> logs = [];
  double proteinGoal = 80;

  int selectedTab = 0; // 0:今日 1:カレンダー 2:品目
  bool isLoading = true;

  DateTime calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String selectedDate = dateKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    loadData();
  }

  // ----------------------------------------------------------
  // 保存と読み込み
  // ----------------------------------------------------------

  Future<void> loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final foodsText = prefs.getString('foods');
    final logsText = prefs.getString('logs');
    final savedGoal = prefs.getDouble('proteinGoal');

    setState(() {
      if (foodsText != null) {
        final decoded = jsonDecode(foodsText) as List;
        foods = decoded
            .map((item) => Food.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }

      if (logsText != null) {
        final decoded = jsonDecode(logsText) as List;
        logs = decoded
            .map((item) => FoodLog.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }

      if (savedGoal != null) {
        proteinGoal = savedGoal;
      }

      isLoading = false;
    });
  }

  Future<void> saveData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'foods',
      jsonEncode(foods.map((food) => food.toJson()).toList()),
    );
    await prefs.setString(
      'logs',
      jsonEncode(logs.map((log) => log.toJson()).toList()),
    );
    await prefs.setDouble('proteinGoal', proteinGoal);
  }

  // ----------------------------------------------------------
  // 記録の追加・削除・集計
  // ----------------------------------------------------------

  /// 品目をタップしたときの処理
  void addLog(Food food) {
    final log = FoodLog(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      foodName: food.name,
      calorie: food.calorie,
      protein: food.protein,
      date: dateKey(DateTime.now()),
    );

    setState(() {
      logs.add(log);
      selectedDate = log.date;
    });
    saveData();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${food.name}を記録したよ'),
        action: SnackBarAction(
          label: '取り消す',
          onPressed: () => deleteLog(log),
        ),
      ),
    );
  }

  void deleteLog(FoodLog log) {
    setState(() {
      logs.removeWhere((item) => item.id == log.id);
    });
    saveData();
  }

  /// 指定した日の記録だけを取り出す
  List<FoodLog> logsFor(String date) {
    return logs.where((log) => log.date == date).toList();
  }

  /// 指定した日のタンパク質の合計
  double proteinFor(String date) {
    var total = 0.0;
    for (final log in logsFor(date)) {
      total += log.protein;
    }
    return total;
  }

  /// 指定した日のカロリーの合計
  int calorieFor(String date) {
    var total = 0;
    for (final log in logsFor(date)) {
      total += log.calorie;
    }
    return total;
  }

  // ----------------------------------------------------------
  // 画面全体
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final pages = [
      buildTodayPage(),
      buildCalendarPage(),
      buildFoodsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ずぼら間食ログ'),
        backgroundColor: Colors.green.shade100,
      ),
      body: pages[selectedTab],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedTab,
        onTap: (index) {
          setState(() {
            selectedTab = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.touch_app), label: '今日'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'カレンダー',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.list), label: '品目'),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // 今日の画面
  // ----------------------------------------------------------

  Widget buildTodayPage() {
    final today = dateKey(DateTime.now());
    final todayProtein = proteinFor(today);
    final todayCalorie = calorieFor(today);
    final todayLogs = logsFor(today);

    // 目標に対する進み具合（0.0〜1.0）
    var progress = 0.0;
    if (proteinGoal > 0) {
      progress = todayProtein / proteinGoal;
      if (progress > 1) progress = 1;
    }

    final remaining = proteinGoal - todayProtein;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [

        // 今日の合計カード
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('今日の間食・サブ合計'),
                const SizedBox(height: 8),
                Text(
                  'タンパク質 ${formatProtein(todayProtein)}g'
                  ' / 目標 ${formatProtein(proteinGoal)}g',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('$todayCalorie kcal'),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 12,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 8),
                Text(
                  remaining > 0
                      ? '目標まであと ${formatProtein(remaining)}g'
                      : '目標達成！',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        const Text(
          '間食・サブを食べたらタップ',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        // よく食べるもののボタン一覧
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: foods.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (context, index) {
            final food = foods[index];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => addLog(food),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        food.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${food.calorie}kcal / '
                        'タンパク質${formatProtein(food.protein)}g',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),

        const Text(
          '今日の間食・サブ',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (todayLogs.isEmpty)
          const Text('まだ記録がありません。食べたら上のボタンをタップしてね。')
        else
          ...todayLogs.map((log) => buildLogTile(log)),
      ],
    );
  }

  /// 記録1件の表示（今日画面とカレンダー画面で共通）
  Widget buildLogTile(FoodLog log) {
    return Card(
      child: ListTile(
        title: Text(log.foodName),
        subtitle: Text(
          '${log.calorie}kcal / タンパク質${formatProtein(log.protein)}g',
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () => deleteLog(log),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // カレンダーの画面
  // ----------------------------------------------------------

  Widget buildCalendarPage() {
    final year = calendarMonth.year;
    final month = calendarMonth.month;

    // その月の日数（翌月の0日＝今月の最終日）
    final daysInMonth = DateTime(year, month + 1, 0).day;

    // 1日の曜日。日曜を0、月曜を1、…、土曜を6にする
    final firstWeekday = DateTime(year, month, 1).weekday % 7;

    final selectedLogs = logsFor(selectedDate);
    final selectedProtein = proteinFor(selectedDate);
    final selectedCalorie = calorieFor(selectedDate);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () {
                setState(() {
                  calendarMonth = DateTime(year, month - 1);
                });
              },
            ),
            Text(
              '$year年$month月',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () {
                setState(() {
                  calendarMonth = DateTime(year, month + 1);
                });
              },
            ),
          ],
        ),
        const Text(
          'タンパク質が多い日ほど、色が濃くなります。',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),

        // 曜日の見出し
        Row(
          children: ['日', '月', '火', '水', '木', '金', '土']
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: firstWeekday + daysInMonth,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemBuilder: (context, index) {
            // 月の最初の空白
            if (index < firstWeekday) {
              return const SizedBox();
            }

            final day = index - firstWeekday + 1;
            final date = dateKey(DateTime(year, month, day));
            final protein = proteinFor(date);
            final isSelected = date == selectedDate;

            // タンパク質の量で色を変える
            Color backgroundColor;
            Color textColor = Colors.black87;
            if (protein == 0) {
              backgroundColor = Colors.white;
            } else if (protein < proteinGoal / 2) {
              backgroundColor = Colors.green.shade100;
            } else if (protein < proteinGoal) {
              backgroundColor = Colors.green.shade300;
            } else {
              backgroundColor = Colors.green.shade600;
              textColor = Colors.white;
            }

            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  selectedDate = date;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? Colors.green.shade900 : Colors.black12,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$day',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (protein > 0)
                      Text(
                        '${formatProtein(protein)}g',
                        style: TextStyle(fontSize: 10, color: textColor),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),

        Text(
          '$selectedDate の間食・サブ',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          'タンパク質 ${formatProtein(selectedProtein)}g / '
          '$selectedCalorie kcal',
        ),
        const SizedBox(height: 8),
        if (selectedLogs.isEmpty)
          const Text('この日の記録はありません。')
        else
          ...selectedLogs.map((log) => buildLogTile(log)),
      ],
    );
  }

  // ----------------------------------------------------------
  // 品目の画面
  // ----------------------------------------------------------

  Widget buildFoodsPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'よく食べる間食・サブの追加・編集',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text(
          '主食は入れなくてOKです。カロリーとタンパク質は目安です。',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 16),

        Card(
          child: ListTile(
            title: const Text('タンパク質の目標'),
            subtitle: Text('${formatProtein(proteinGoal)}g'),
            trailing: IconButton(
              icon: const Icon(Icons.edit),
              onPressed: showGoalDialog,
            ),
          ),
        ),
        const SizedBox(height: 12),

        ...foods.map(
          (food) => Card(
            child: ListTile(
              title: Text(food.name),
              subtitle: Text(
                '${food.calorie}kcal / '
                'タンパク質${formatProtein(food.protein)}g',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => showFoodDialog(food: food),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => showDeleteFoodDialog(food),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        ElevatedButton.icon(
          onPressed: () => showFoodDialog(),
          icon: const Icon(Icons.add),
          label: const Text('品目を追加する'),
        ),
      ],
    );
  }

  /// 目標タンパク質を変更するダイアログ
  Future<void> showGoalDialog() async {
    final controller = TextEditingController(
      text: formatProtein(proteinGoal),
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('タンパク質の目標（g）'),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: '目標'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );

    if (result == true) {
      final value = double.tryParse(controller.text);
      if (value != null && value > 0) {
        setState(() {
          proteinGoal = value;
        });
        saveData();
      }
    }
  }

  /// 品目を追加・編集するダイアログ
  /// food が null なら追加、入っていれば編集です。
  Future<void> showFoodDialog({Food? food}) async {
    final nameController = TextEditingController(text: food?.name ?? '');
    final calorieController = TextEditingController(
      text: food?.calorie.toString() ?? '',
    );
    final proteinController = TextEditingController(
      text: food == null ? '' : formatProtein(food.protein),
    );
    final emojiController = TextEditingController(text: food?.emoji ?? '🍽️');

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(food == null ? '品目を追加' : '品目を編集'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: '名前'),
                ),
                TextField(
                  controller: calorieController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'カロリー（kcal）',
                  ),
                ),
                TextField(
                  controller: proteinController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'タンパク質（g）',
                  ),
                ),
                TextField(
                  controller: emojiController,
                  decoration: const InputDecoration(labelText: '絵文字'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );

    if (result != true) return;

    final name = nameController.text.trim();
    final calorie = int.tryParse(calorieController.text);
    final protein = double.tryParse(proteinController.text);
    final emoji = emojiController.text.trim().isEmpty
        ? '🍽️'
        : emojiController.text.trim();

    // 入力が足りないときは何もしない
    if (name.isEmpty || calorie == null || protein == null) {
      return;
    }

    setState(() {
      if (food == null) {
        foods.add(
          Food(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            name: name,
            calorie: calorie,
            protein: protein,
            emoji: emoji,
          ),
        );
      } else {
        food.name = name;
        food.calorie = calorie;
        food.protein = protein;
        food.emoji = emoji;
      }
    });
    saveData();
  }

  /// 品目を削除する確認ダイアログ
  Future<void> showDeleteFoodDialog(Food food) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('品目を削除しますか？'),
          content: Text('「${food.name}」を削除します。過去の記録は残ります。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('削除'),
            ),
          ],
        );
      },
    );

    if (result == true) {
      setState(() {
        foods.removeWhere((item) => item.id == food.id);
      });
      saveData();
    }
  }
}
