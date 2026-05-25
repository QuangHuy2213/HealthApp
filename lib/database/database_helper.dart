import 'dart:io';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  // ==========================================
  // 1. CẤU HÌNH SINGLETON & KHỞI TẠO DATABASE
  // ==========================================
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String databasesPath = await getDatabasesPath();
    String path = join(databasesPath, 'food.db');

    // 1. KIỂM TRA & COPY DATABASE TỪ ASSETS (CHỨA MÓN ĂN TỪ PYTHON)
    var exists = await databaseExists(path);

    if (!exists) {
      print("Đang copy Database từ assets vào bộ nhớ máy...");
      try {
        await Directory(dirname(path)).create(recursive: true);
      } catch (_) {}

      // Tải file từ thư mục assets (nhớ khai báo assets/db/viethealth360.db trong pubspec.yaml)
      ByteData data = await rootBundle.load("assets/db/food.db");
      List<int> bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await File(path).writeAsBytes(bytes, flush: true);
      print("Copy Database thành công!");
    } else {
      print("Database đã tồn tại, tiến hành mở...");
    }

    // 2. MỞ DATABASE VỚI VERSION 8
    Database db = await openDatabase(
      path,
      version: 9,
      onConfigure: _onConfigure,
      onUpgrade: _onUpgrade,
    );

    // 3. TẠO CÁC BẢNG HỆ THỐNG CÒN THIẾU
    // (Vì file DB từ Python chỉ có FoodDictionary, ta phải tạo bù các bảng Users, Medications...)
    await _createSystemTables(db);

    return db;
  }

  Future _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  // ==========================================
  // 2. TẠO BẢNG HỆ THỐNG (Dùng IF NOT EXISTS)
  // ==========================================
  Future _createSystemTables(Database db) async {
    // 1. Bảng Users
    await db.execute('''
      CREATE TABLE IF NOT EXISTS Users (
        user_id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        phone TEXT,
        avatar_url TEXT,
        sync_cloud INTEGER DEFAULT 1,
        notifications INTEGER DEFAULT 1,
        is_banned INTEGER DEFAULT 0,
        role TEXT DEFAULT 'user',
        ban_reason TEXT,
        banned_at TEXT,
        language TEXT DEFAULT 'vi',
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // 2. Bảng HealthProfiles
    await db.execute('''
      CREATE TABLE IF NOT EXISTS HealthProfiles (
        user_id INTEGER PRIMARY KEY,
        height_cm REAL,
        current_weight_kg REAL,
        target_weight_kg REAL,
        birth_date TEXT,
        gender TEXT,
        goal TEXT DEFAULT 'Giữ dáng',
        activity_level TEXT,
        daily_calorie_goal REAL,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    // 3. Bảng WeightLogs
    await db.execute('''
      CREATE TABLE IF NOT EXISTS WeightLogs (
        log_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        weight_kg REAL NOT NULL,
        recorded_date TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    // 4. Bảng DailySteps
    await db.execute('''
      CREATE TABLE IF NOT EXISTS DailySteps (
        step_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        step_count INTEGER DEFAULT 0,
        step_target INTEGER DEFAULT 10000,
        last_sensor_value INTEGER DEFAULT 0,
        recorded_date TEXT NOT NULL,
        UNIQUE(user_id, recorded_date),
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    // 5. Bảng Medications
    await db.execute('''
      CREATE TABLE IF NOT EXISTS Medications (
        medication_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        med_dict_id INTEGER,
        med_name TEXT NOT NULL,
        dosage_amount REAL NOT NULL,
        dosage_unit TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    // 6. Bảng MedicationSchedules
    await db.execute('''
      CREATE TABLE IF NOT EXISTS MedicationSchedules (
        schedule_id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        reminder_time TEXT NOT NULL,
        is_daily INTEGER DEFAULT 1,
        custom_days TEXT,
        is_active INTEGER DEFAULT 1,
        notification_id INTEGER,
        FOREIGN KEY (medication_id) REFERENCES Medications(medication_id) ON DELETE CASCADE
      )
    ''');

    // 7. Bảng MedicationLogs
    await db.execute('''
      CREATE TABLE IF NOT EXISTS MedicationLogs (
        log_id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        taken_date TEXT NOT NULL,
        taken_time TEXT NOT NULL,
        status TEXT DEFAULT 'TAKEN',
        FOREIGN KEY (medication_id) REFERENCES Medications(medication_id) ON DELETE CASCADE,
        UNIQUE(medication_id, taken_date)
      )
    ''');

    // 8. Bảng FoodDictionary (Đề phòng trường hợp lỗi không đọc được DB gốc, ta vẫn có cấu trúc bảng)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS FoodDictionary (
        food_id INTEGER PRIMARY KEY AUTOINCREMENT,
        food_name TEXT NOT NULL,
        calories_per_serving REAL NOT NULL,
        carbs_g REAL,
        protein_g REAL,
        fat_g REAL,
        fiber_g REAL DEFAULT 0,
        vitamin_c_mg REAL DEFAULT 0,
        calcium_mg REAL DEFAULT 0,
        image_url TEXT
      )
    ''');

    // 9. Bảng NutritionLogs
    await db.execute('''
      CREATE TABLE IF NOT EXISTS NutritionLogs (
        log_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        food_id INTEGER,
        submission_id INTEGER,
        meal_type TEXT NOT NULL,
        serving_quantity REAL DEFAULT 1.0,
        consumed_date TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
        FOREIGN KEY (food_id) REFERENCES FoodDictionary(food_id),
        FOREIGN KEY (submission_id) REFERENCES FoodSubmissions(submission_id) ON DELETE CASCADE
      )
    ''');

    // 10. Bảng Cẩm nang sức khỏe
    await db.execute('''
      CREATE TABLE IF NOT EXISTS HealthArticles (
        article_id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        summary TEXT,
        content TEXT NOT NULL,
        category TEXT,
        is_published INTEGER DEFAULT 1,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT
      )
    ''');

    // 11. Bảng thông báo hệ thống
    await db.execute('''
      CREATE TABLE IF NOT EXISTS SystemNotifications (
        notification_id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        sent_by TEXT,
        is_shown INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // 11b. Thông báo theo người dùng (dùng cho phê duyệt bài, cảnh báo cá nhân...)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS UserNotifications (
        user_notification_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        related_post_id INTEGER,
        is_read INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    // 12. Bảng phản hồi người dùng
    await db.execute('''
      CREATE TABLE IF NOT EXISTS UserFeedback (
        feedback_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        type TEXT DEFAULT 'Gop y',
        subject TEXT,
        message TEXT NOT NULL,
        status TEXT DEFAULT 'OPEN',
        resolution_note TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        resolved_at TEXT,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
      )
    ''');

    // 13. Bảng món ăn người dùng gửi để kiểm duyệt
    await db.execute('''
      CREATE TABLE IF NOT EXISTS FoodSubmissions (
        submission_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        food_name TEXT NOT NULL,
        calories_per_100g REAL NOT NULL,
        carbs_g REAL DEFAULT 0,
        protein_g REAL DEFAULT 0,
        fat_g REAL DEFAULT 0,
        status TEXT DEFAULT 'PENDING',
        admin_note TEXT,
        reviewed_by TEXT,
        submitted_at TEXT DEFAULT CURRENT_TIMESTAMP,
        reviewed_at TEXT,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
      )
    ''');

    // 14. Từ điển thuốc cơ bản
    await db.execute('''
      CREATE TABLE IF NOT EXISTS MedicationDictionary (
        med_dict_id INTEGER PRIMARY KEY AUTOINCREMENT,
        med_name TEXT NOT NULL UNIQUE,
        usage TEXT,
        dosage TEXT,
        side_effects TEXT,
        is_active INTEGER DEFAULT 1,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // 15. Bảng cảnh báo y tế
    await db.execute('''
      CREATE TABLE IF NOT EXISTS MedicalAlerts (
        alert_id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        source_url TEXT,
        severity TEXT DEFAULT 'medium',
        is_active INTEGER DEFAULT 1,
        published_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // 16. Bài đăng cộng đồng
    await db.execute('''
      CREATE TABLE IF NOT EXISTS CommunityPosts (
        post_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        author_name TEXT NOT NULL,
        author_avatar TEXT,
        category TEXT DEFAULT 'Hỏi đáp',
        content TEXT NOT NULL,
        image_url TEXT,
        status TEXT DEFAULT 'PENDING',
        reject_reason TEXT,
        likes_count INTEGER DEFAULT 0,
        comments_count INTEGER DEFAULT 0,
        shares_count INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        reviewed_at TEXT,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS CommunityPostLikes (
        like_id INTEGER PRIMARY KEY AUTOINCREMENT,
        post_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(post_id, user_id),
        FOREIGN KEY (post_id) REFERENCES CommunityPosts(post_id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS CommunityPostComments (
        comment_id INTEGER PRIMARY KEY AUTOINCREMENT,
        post_id INTEGER NOT NULL,
        user_id INTEGER,
        author_name TEXT NOT NULL,
        comment TEXT NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (post_id) REFERENCES CommunityPosts(post_id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
      )
    ''');

    // 17. Bảng lưu các cảnh báo y tế đã bị dismiss (không hiển thị lại)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS DismissedMedicalAlerts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        alert_id INTEGER NOT NULL,
        dismissed_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(user_id, alert_id),
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
        FOREIGN KEY (alert_id) REFERENCES MedicalAlerts(alert_id) ON DELETE CASCADE
      )
    ''');

    // 18. Bảng lưu các thông báo hệ thống đã bị dismiss (không hiển thị lại)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS DismissedSystemNotifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        notification_id INTEGER NOT NULL,
        dismissed_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(user_id, notification_id),
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
        FOREIGN KEY (notification_id) REFERENCES SystemNotifications(notification_id) ON DELETE CASCADE
      )
    ''');

    // 19. Bảng lưu các health nudges đã bị dismiss (không hiển thị lại)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS DismissedHealthNudges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        nudge_key TEXT NOT NULL,
        dismissed_date TEXT NOT NULL,
        UNIQUE(user_id, nudge_key, dismissed_date),
        FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
      )
    ''');

    await _ensureDefaultAdminAccount(db);
  }

  // ==========================================
  // 3. NÂNG CẤP DATABASE (MIGRATIONS)
  // ==========================================
  /// File `assets/db/food.db` có user_version = 0 và chỉ có FoodDictionary.
  /// Phải tạo bảng hệ thống trước khi ALTER; các cột đã có trong CREATE TABLE thì bỏ qua lỗi trùng cột.
  Future<void> _safeAddColumn(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    } on DatabaseException catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('duplicate column')) return;
      rethrow;
    }
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _createSystemTables(db);
    await _ensureDefaultAdminAccount(db);

    if (oldVersion < 2) {
      await _safeAddColumn(
        db,
        'HealthProfiles',
        'goal',
        "TEXT DEFAULT 'Giữ dáng'",
      );
    }
    if (oldVersion < 3) {
      await _safeAddColumn(db, 'Users', 'phone', 'TEXT');
      await _safeAddColumn(db, 'HealthProfiles', 'activity_level', 'TEXT');
      await _safeAddColumn(db, 'HealthProfiles', 'daily_calorie_goal', 'REAL');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS MedicationLogs (
          log_id INTEGER PRIMARY KEY AUTOINCREMENT,
          medication_id INTEGER NOT NULL,
          taken_date TEXT NOT NULL,
          taken_time TEXT NOT NULL,
          status TEXT DEFAULT 'TAKEN',
          FOREIGN KEY (medication_id) REFERENCES Medications(medication_id) ON DELETE CASCADE,
          UNIQUE(medication_id, taken_date)
        )
      ''');
    }

    if (oldVersion < 4) {
      await _safeAddColumn(db, 'Medications', 'med_dict_id', 'INTEGER');
      await _safeAddColumn(
        db,
        'MedicationSchedules',
        'notification_id',
        'INTEGER',
      );
    }
    if (oldVersion < 5) {
      await _safeAddColumn(db, 'Users', 'is_banned', 'INTEGER DEFAULT 0');
      await _safeAddColumn(db, 'Users', 'ban_reason', 'TEXT');
      await _safeAddColumn(db, 'Users', 'banned_at', 'TEXT');
    }
    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS CommunityPosts (
          post_id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER,
          author_name TEXT NOT NULL,
          author_avatar TEXT,
          category TEXT DEFAULT 'Hỏi đáp',
          content TEXT NOT NULL,
          image_url TEXT,
          status TEXT DEFAULT 'PENDING',
          reject_reason TEXT,
          likes_count INTEGER DEFAULT 0,
          comments_count INTEGER DEFAULT 0,
          shares_count INTEGER DEFAULT 0,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          reviewed_at TEXT,
          FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
        )
      ''');
    }
    if (oldVersion < 7) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS CommunityPostLikes (
          like_id INTEGER PRIMARY KEY AUTOINCREMENT,
          post_id INTEGER NOT NULL,
          user_id INTEGER NOT NULL,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          UNIQUE(post_id, user_id),
          FOREIGN KEY (post_id) REFERENCES CommunityPosts(post_id) ON DELETE CASCADE,
          FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS CommunityPostComments (
          comment_id INTEGER PRIMARY KEY AUTOINCREMENT,
          post_id INTEGER NOT NULL,
          user_id INTEGER,
          author_name TEXT NOT NULL,
          comment TEXT NOT NULL,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (post_id) REFERENCES CommunityPosts(post_id) ON DELETE CASCADE,
          FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE SET NULL
        )
      ''');
    }
    if (oldVersion < 8) {
      await _safeAddColumn(db, 'Users', 'role', "TEXT DEFAULT 'user'");
    }
    if (oldVersion < 9) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS UserNotifications (
          user_notification_id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          title TEXT NOT NULL,
          message TEXT NOT NULL,
          related_post_id INTEGER,
          is_read INTEGER DEFAULT 0,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
        )
      ''');
    }
    if (oldVersion < 10) {
      await _safeAddColumn(db, 'NutritionLogs', 'submission_id', 'INTEGER');
    }
    if (oldVersion < 11) {
      await _safeAddColumn(
        db,
        'DailySteps',
        'last_sensor_value',
        'INTEGER DEFAULT 0',
      );
      await _safeAddColumn(
        db,
        'SystemNotifications',
        'is_shown',
        'INTEGER DEFAULT 0',
      );
    }
  }

  // ==========================================
  // 4. QUẢN LÝ NGƯỜI DÙNG & HỒ SƠ
  // ==========================================

  Future<int> insertUser(Map<String, dynamic> user) async {
    Database db = await database;
    return await db.insert('Users', user);
  }

  Future<void> _ensureDefaultAdminAccount(Database db) async {
    final existed = await db.query(
      'Users',
      columns: ['user_id'],
      where: 'email = ?',
      whereArgs: ['admin'],
      limit: 1,
    );
    if (existed.isNotEmpty) {
      await db.update(
        'Users',
        {'role': 'admin', 'password_hash': '123', 'full_name': 'Admin'},
        where: 'email = ?',
        whereArgs: ['admin'],
      );
      return;
    }
    await db.insert('Users', {
      'full_name': 'Admin',
      'email': 'admin',
      'password_hash': '123',
      'role': 'admin',
    });
  }

  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    Database db = await database;
    List<Map<String, dynamic>> results = await db.query(
      'Users',
      where: 'email = ?',
      whereArgs: [email],
    );
    if (results.isNotEmpty) return results.first;
    return null;
  }

  Future<Map<String, dynamic>?> getUserProfile(int userId) async {
    Database db = await database;
    List<Map<String, dynamic>> results = await db.rawQuery(
      '''
      SELECT u.full_name, u.email, u.phone, u.avatar_url, u.role, u.created_at, u.sync_cloud, u.notifications, u.language,
             hp.height_cm, hp.current_weight_kg, hp.birth_date, hp.gender, hp.goal, hp.activity_level, hp.daily_calorie_goal
      FROM Users u
      LEFT JOIN HealthProfiles hp ON u.user_id = hp.user_id
      WHERE u.user_id = ?
    ''',
      [userId],
    );
    if (results.isNotEmpty) return results.first;
    return null;
  }

  Future<void> updateFullProfile(
    int userId,
    String name,
    String phone,
    double height,
    double weight,
    String birthDate,
    String gender,
    String goal,
    String activityLevel,
    double dailyCalo,
  ) async {
    Database db = await database;
    await db.update(
      'Users',
      {'full_name': name, 'phone': phone},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    List<Map> res = await db.query(
      'HealthProfiles',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    if (res.isNotEmpty) {
      await db.update(
        'HealthProfiles',
        {
          'height_cm': height,
          'current_weight_kg': weight,
          'birth_date': birthDate,
          'gender': gender,
          'goal': goal,
          'activity_level': activityLevel,
          'daily_calorie_goal': dailyCalo,
        },
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    } else {
      await db.insert('HealthProfiles', {
        'user_id': userId,
        'height_cm': height,
        'current_weight_kg': weight,
        'birth_date': birthDate,
        'gender': gender,
        'goal': goal,
        'activity_level': activityLevel,
        'daily_calorie_goal': dailyCalo,
      });
    }
    String today = DateTime.now().toIso8601String().split('T')[0];
    await db.insert('WeightLogs', {
      'user_id': userId,
      'weight_kg': weight,
      'recorded_date': today,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> updateUserAvatar(int userId, String avatarPath) async {
    final db = await database;
    return db.update(
      'Users',
      {'avatar_url': avatarPath},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> updateHealthProfile(
    int userId,
    double height,
    double weight,
    String birthDate,
    String goal,
  ) async {
    Database db = await database;
    await db.update(
      'HealthProfiles',
      {
        'height_cm': height,
        'current_weight_kg': weight,
        'birth_date': birthDate,
        'goal': goal,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    String today = DateTime.now().toIso8601String().split('T')[0];
    await db.insert('WeightLogs', {
      'user_id': userId,
      'weight_kg': weight,
      'recorded_date': today,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ==========================================
  // 5. QUẢN LÝ DINH DƯỠNG (NUTRITION)
  // ==========================================

  Future<List<Map<String, dynamic>>> searchFoods(
    String keyword, {
    int? userId,
  }) async {
    Database db = await database;

    // Tìm trong FoodDictionary (Mặc định là đã kiểm duyệt)
    String dictionaryQuery = keyword.isEmpty
        ? 'SELECT food_id, food_name, calories_per_serving, carbs_g, protein_g, fat_g, image_url, "APPROVED" as status, 0 as is_submission FROM FoodDictionary'
        : 'SELECT food_id, food_name, calories_per_serving, carbs_g, protein_g, fat_g, image_url, "APPROVED" as status, 0 as is_submission FROM FoodDictionary WHERE food_name LIKE ?';
    List<dynamic> dictionaryArgs = keyword.isEmpty ? [] : ['%$keyword%'];

    // Tìm trong FoodSubmissions (Món người dùng tự thêm)
    // - Chỉ lấy những món ĐÃ ĐƯỢC DUYỆT (APPROVED)
    // - HOẶC những món của CHÍNH NGƯỜI DÙNG ĐANG ĐĂNG NHẬP (kể cả PENDING)
    // - Không lấy món bị REJECTED của người khác
    String submissionsQuery = '';
    List<dynamic> submissionArgs = [];

    if (keyword.isEmpty) {
      submissionsQuery =
          'SELECT submission_id as food_id, food_name, calories_per_100g as calories_per_serving, carbs_g, protein_g, fat_g, "" as image_url, status, 1 as is_submission FROM FoodSubmissions WHERE status != "REJECTED" AND (status = "APPROVED" ${userId != null ? "OR user_id = ?" : ""})';
      if (userId != null) submissionArgs.add(userId);
    } else {
      submissionsQuery =
          'SELECT submission_id as food_id, food_name, calories_per_100g as calories_per_serving, carbs_g, protein_g, fat_g, "" as image_url, status, 1 as is_submission FROM FoodSubmissions WHERE status != "REJECTED" AND (status = "APPROVED" ${userId != null ? "OR user_id = ?" : ""}) AND food_name LIKE ?';
      if (userId != null) submissionArgs.add(userId);
      submissionArgs.add('%$keyword%');
    }

    final dictRes = await db.rawQuery(dictionaryQuery, dictionaryArgs);
    final subRes = await db.rawQuery(submissionsQuery, submissionArgs);

    // Gộp 2 kết quả lại
    List<Map<String, dynamic>> combined = List.from(dictRes)..addAll(subRes);

    // Sắp xếp lại theo tên
    combined.sort(
      (a, b) => (a['food_name'] as String).compareTo(b['food_name'] as String),
    );

    return combined;
  }

  Future<int> insertNutritionLog(
    int userId,
    int foodId,
    String mealType,
  ) async {
    Database db = await database;
    String today = DateTime.now().toIso8601String().split('T')[0];
    return await db.insert('NutritionLogs', {
      'user_id': userId,
      'food_id': foodId,
      'meal_type': mealType,
      'consumed_date': today,
      'serving_quantity': 1.0,
    });
  }

  Future<List<Map<String, dynamic>>> getNutritionLogs(
    int userId,
    String date,
  ) async {
    Database db = await database;
    return await db.rawQuery(
      '''
      SELECT nl.*, 
             COALESCE(fd.food_name, fs.food_name) as food_name,
             COALESCE(fd.calories_per_serving, fs.calories_per_100g) as calories_per_serving,
             COALESCE(fd.carbs_g, fs.carbs_g) as carbs_g,
             COALESCE(fd.protein_g, fs.protein_g) as protein_g,
             COALESCE(fd.fat_g, fs.fat_g) as fat_g,
             fd.image_url
      FROM NutritionLogs nl
      LEFT JOIN FoodDictionary fd ON nl.food_id = fd.food_id
      LEFT JOIN FoodSubmissions fs ON nl.submission_id = fs.submission_id
      WHERE nl.user_id = ? AND nl.consumed_date = ?
    ''',
      [userId, date],
    );
  }

  Future<int> insertCustomFoodSubmission(
    int userId,
    String name,
    double cal,
    double p,
    double c,
    double f,
  ) async {
    Database db = await database;
    return await db.insert('FoodSubmissions', {
      'user_id': userId,
      'food_name': name,
      'calories_per_100g': cal,
      'protein_g': p,
      'carbs_g': c,
      'fat_g': f,
      'status': 'PENDING',
    });
  }

  Future<int> deleteNutritionLog(int logId) async {
    Database db = await database;
    return await db.delete(
      'NutritionLogs',
      where: 'log_id = ?',
      whereArgs: [logId],
    );
  }

  // ==========================================
  // 6. QUẢN LÝ LỊCH UỐNG THUỐC (MEDICATIONS)
  // ==========================================

  Future<List<Map<String, dynamic>>> searchMedicationDictionary(
    String keyword, {
    int limit = 50,
  }) async {
    Database db = await database;
    const order = 'med_name COLLATE NOCASE';
    if (keyword.trim().isEmpty) {
      return await db.query(
        'MedicationDictionary',
        orderBy: order,
        limit: limit,
      );
    }
    return await db.query(
      'MedicationDictionary',
      where: 'med_name LIKE ?',
      whereArgs: ['%${keyword.trim()}%'],
      orderBy: order,
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getMedications(int userId) async {
    Database db = await database;
    return await db.rawQuery(
      '''
      SELECT m.medication_id, m.med_dict_id, m.med_name, m.dosage_amount, m.dosage_unit, 
             ms.schedule_id, ms.reminder_time, ms.is_active, ms.notification_id
      FROM Medications m
      JOIN MedicationSchedules ms ON m.medication_id = ms.medication_id
      WHERE m.user_id = ?
    ''',
      [userId],
    );
  }

  Future<int> insertMedication(
    int userId,
    String name,
    double dosage,
    String unit,
    String time, {
    int? medDictId,
  }) async {
    Database db = await database;
    int medId = await db.insert('Medications', {
      'user_id': userId,
      'med_dict_id': medDictId,
      'med_name': name,
      'dosage_amount': dosage,
      'dosage_unit': unit,
    });
    await db.insert('MedicationSchedules', {
      'medication_id': medId,
      'reminder_time': time,
      'is_daily': 1,
      'is_active': 1,
      'notification_id': null,
    });
    return medId;
  }

  Future<int> updateScheduleNotificationId({
    required int scheduleId,
    required int notificationId,
  }) async {
    Database db = await database;
    return await db.update(
      'MedicationSchedules',
      {'notification_id': notificationId},
      where: 'schedule_id = ?',
      whereArgs: [scheduleId],
    );
  }

  Future<void> deleteMedication(int medicationId) async {
    Database db = await database;
    await db.delete(
      'Medications',
      where: 'medication_id = ?',
      whereArgs: [medicationId],
    );
  }

  Future<void> markMedicationAsTaken(int medicationId) async {
    Database db = await database;
    String today = DateTime.now().toIso8601String().split('T')[0];
    String nowTime =
        "${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}";

    await db.insert('MedicationLogs', {
      'medication_id': medicationId,
      'taken_date': today,
      'taken_time': nowTime,
      'status': 'TAKEN',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<int>> getTakenMedicationsForDate(String date) async {
    Database db = await database;
    List<Map<String, dynamic>> results = await db.query(
      'MedicationLogs',
      columns: ['medication_id'],
      where: 'taken_date = ?',
      whereArgs: [date],
    );
    return results.map((e) => e['medication_id'] as int).toList();
  }

  // ==========================================
  // 7. QUẢN LÝ LỊCH SỬ CÂN NẶNG (WEIGHT LOGS)
  // ==========================================

  Future<List<Map<String, dynamic>>> getWeightLogs(int userId) async {
    Database db = await database;
    return await db.query(
      'WeightLogs',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'recorded_date ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getStepsLogs(int userId) async {
    Database db = await database;
    return await db.query(
      'DailySteps',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'recorded_date ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getCaloriesLogs(int userId) async {
    Database db = await database;
    return await db.rawQuery(
      '''
      SELECT nl.consumed_date as recorded_date, 
             SUM(COALESCE(fd.calories_per_serving, fs.calories_per_100g) * nl.serving_quantity) as value
      FROM NutritionLogs nl
      LEFT JOIN FoodDictionary fd ON nl.food_id = fd.food_id
      LEFT JOIN FoodSubmissions fs ON nl.submission_id = fs.submission_id
      WHERE nl.user_id = ?
      GROUP BY nl.consumed_date
      ORDER BY nl.consumed_date ASC
    ''',
      [userId],
    );
  }

  // ==========================================
  // 8. CHỨC NĂNG ADMIN
  // ==========================================

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await database;
    return db.rawQuery('''
      SELECT u.user_id, u.full_name, u.email, u.phone, u.role, u.created_at, u.is_banned, u.ban_reason,
             hp.gender, hp.birth_date
      FROM Users u
      LEFT JOIN HealthProfiles hp ON u.user_id = hp.user_id
      ORDER BY u.created_at DESC
    ''');
  }

  Future<int> updateUserBanStatus(
    int userId,
    bool isBanned, {
    String? reason,
  }) async {
    final db = await database;
    return db.update(
      'Users',
      {
        'is_banned': isBanned ? 1 : 0,
        'ban_reason': isBanned ? (reason ?? 'Vi phạm chính sách') : null,
        'banned_at': isBanned ? DateTime.now().toIso8601String() : null,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> updateUserRole(int userId, String role) async {
    final db = await database;
    return db.update(
      'Users',
      {'role': role},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> adminUpdateUserInfo({
    required int userId,
    required String fullName,
    required String email,
    String? phone,
  }) async {
    final db = await database;
    return db.update(
      'Users',
      {'full_name': fullName, 'email': email, 'phone': phone ?? ''},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> adminResetPassword(int userId, String newPassword) async {
    final db = await database;
    return db.update(
      'Users',
      {'password_hash': newPassword},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<bool> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    final db = await database;
    final rows = await db.query(
      'Users',
      columns: ['password_hash'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final current = rows.first['password_hash']?.toString() ?? '';
    if (current != oldPassword) return false;
    final updated = await db.update(
      'Users',
      {'password_hash': newPassword},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return updated > 0;
  }

  Future<int> adminDeleteUser(int userId) async {
    final db = await database;
    return db.delete('Users', where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<List<Map<String, dynamic>>> getHealthArticles() async {
    final db = await database;
    return db.query('HealthArticles', orderBy: 'created_at DESC');
  }

  Future<int> upsertHealthArticle(
    Map<String, dynamic> article, {
    int? articleId,
  }) async {
    final db = await database;
    final payload = {
      ...article,
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (articleId == null) return db.insert('HealthArticles', payload);
    return db.update(
      'HealthArticles',
      payload,
      where: 'article_id = ?',
      whereArgs: [articleId],
    );
  }

  Future<int> deleteHealthArticle(int articleId) async {
    final db = await database;
    return db.delete(
      'HealthArticles',
      where: 'article_id = ?',
      whereArgs: [articleId],
    );
  }

  Future<int> createSystemNotification(
    Map<String, dynamic> notification,
  ) async {
    final db = await database;
    return db.insert('SystemNotifications', notification);
  }

  Future<List<Map<String, dynamic>>> getSystemNotifications() async {
    final db = await database;
    return db.query('SystemNotifications', orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getAllNotificationsForUser(
    int userId,
  ) async {
    final db = await database;
    // Kết hợp thông báo hệ thống (SystemNotifications) và thông báo riêng cho user (UserNotifications)
    return db.rawQuery(
      '''
      SELECT 'system' as type, notification_id as id, title, message, created_at, 1 as is_read
      FROM SystemNotifications
      UNION ALL
      SELECT 'personal' as type, user_notification_id as id, title, message, created_at, is_read
      FROM UserNotifications
      WHERE user_id = ?
      ORDER BY created_at DESC
    ''',
      [userId],
    );
  }

  Future<int> createUserNotification({
    required int userId,
    required String title,
    required String message,
    int? relatedPostId,
  }) async {
    final db = await database;
    return db.insert('UserNotifications', {
      'user_id': userId,
      'title': title,
      'message': message,
      'related_post_id': relatedPostId,
      'is_read': 0,
    });
  }

  Future<List<Map<String, dynamic>>> getUserNotifications({
    required int userId,
    bool unreadOnly = false,
  }) async {
    final db = await database;
    final where = <String>['user_id = ?'];
    final args = <Object?>[userId];
    if (unreadOnly) {
      where.add('is_read = 0');
    }
    return db.query(
      'UserNotifications',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at DESC',
    );
  }

  Future<int> markUserNotificationRead(int userNotificationId) async {
    final db = await database;
    return db.update(
      'UserNotifications',
      {'is_read': 1},
      where: 'user_notification_id = ?',
      whereArgs: [userNotificationId],
    );
  }

  Future<int> markAllUserNotificationsRead(int userId) async {
    final db = await database;
    return db.update(
      'UserNotifications',
      {'is_read': 1},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<List<Map<String, dynamic>>> getUnshownSystemNotifications() async {
    final db = await database;
    return await db.query(
      'SystemNotifications',
      where: 'is_shown = 0',
      orderBy: 'created_at ASC',
    );
  }

  Future<void> markSystemNotificationAsShown(int notificationId) async {
    final db = await database;
    await db.update(
      'SystemNotifications',
      {'is_shown': 1},
      where: 'notification_id = ?',
      whereArgs: [notificationId],
    );
  }

  // ==========================================
  // 13. QUẢN LÝ CẢNH BÁO VÀ THÔNG BÁO ĐÃ DISMISS
  // ==========================================

  Future<void> dismissMedicalAlert(int userId, int alertId) async {
    final db = await database;
    await db.insert('DismissedMedicalAlerts', {
      'user_id': userId,
      'alert_id': alertId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> dismissSystemNotification(int userId, int notificationId) async {
    final db = await database;
    await db.insert('DismissedSystemNotifications', {
      'user_id': userId,
      'notification_id': notificationId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, dynamic>>> getActiveMedicalAlerts(int userId) async {
    final db = await database;
    return await db.rawQuery(
      '''
      SELECT ma.* FROM MedicalAlerts ma
      WHERE ma.is_active = 1
      AND ma.alert_id NOT IN (
        SELECT dma.alert_id FROM DismissedMedicalAlerts dma WHERE dma.user_id = ?
      )
      ORDER BY ma.published_at DESC
    ''',
      [userId],
    );
  }

  Future<List<Map<String, dynamic>>> getActiveSystemNotifications(
    int userId,
  ) async {
    final db = await database;
    return await db.rawQuery(
      '''
      SELECT sn.* FROM SystemNotifications sn
      WHERE sn.notification_id NOT IN (
        SELECT dsn.notification_id FROM DismissedSystemNotifications dsn WHERE dsn.user_id = ?
      )
      ORDER BY sn.created_at DESC
    ''',
      [userId],
    );
  }

  // ==========================================
  // 14. QUẢN LÝ HEALTH NUDGES ĐÃ DISMISS
  // ==========================================

  Future<void> dismissHealthNudge(
    int userId,
    String nudgeKey,
    String date,
  ) async {
    final db = await database;
    await db.insert('DismissedHealthNudges', {
      'user_id': userId,
      'nudge_key': nudgeKey,
      'dismissed_date': date,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, dynamic>>> getDismissedHealthNudges(
    int userId,
    String date,
  ) async {
    final db = await database;
    return await db.query(
      'DismissedHealthNudges',
      where: 'user_id = ? AND dismissed_date = ?',
      whereArgs: [userId, date],
    );
  }

  // ==========================================
  // 15. QUẢN LÝ PHẢN HỒI (FEEDBACK)
  // ==========================================

  Future<List<Map<String, dynamic>>> getFeedbacks() async {
    final db = await database;
    return db.rawQuery('''
      SELECT f.*, u.full_name, u.email
      FROM UserFeedback f
      LEFT JOIN Users u ON f.user_id = u.user_id
      ORDER BY f.created_at DESC
    ''');
  }

  Future<int> updateFeedbackStatus(
    int feedbackId,
    String status, {
    String? resolutionNote,
  }) async {
    final db = await database;
    return db.update(
      'UserFeedback',
      {
        'status': status,
        'resolution_note': resolutionNote,
        'resolved_at': status == 'RESOLVED'
            ? DateTime.now().toIso8601String()
            : null,
      },
      where: 'feedback_id = ?',
      whereArgs: [feedbackId],
    );
  }

  Future<List<Map<String, dynamic>>> getFoodSubmissions() async {
    final db = await database;
    return db.rawQuery('''
      SELECT fs.*, u.full_name, u.email
      FROM FoodSubmissions fs
      LEFT JOIN Users u ON fs.user_id = u.user_id
      WHERE fs.status = 'PENDING'
      ORDER BY fs.submitted_at DESC
    ''');
  }

  Future<int> moderateFoodSubmission(
    int submissionId,
    String status, {
    String? adminNote,
    String? reviewer,
  }) async {
    final db = await database;

    // Lấy thông tin món ăn trước khi xóa/cập nhật để gửi thông báo
    final submissionInfo = await db.query(
      'FoodSubmissions',
      columns: ['user_id', 'food_name'],
      where: 'submission_id = ?',
      whereArgs: [submissionId],
      limit: 1,
    );

    int updatedRows = 0;
    if (status == 'REJECTED') {
      updatedRows = await db.delete(
        'FoodSubmissions',
        where: 'submission_id = ?',
        whereArgs: [submissionId],
      );
    } else {
      updatedRows = await db.update(
        'FoodSubmissions',
        {
          'status': status,
          'admin_note': adminNote,
          'reviewed_by': reviewer,
          'reviewed_at': DateTime.now().toIso8601String(),
        },
        where: 'submission_id = ?',
        whereArgs: [submissionId],
      );
    }

    // Gửi thông báo cho người dùng đã tạo món ăn
    if (updatedRows > 0 && submissionInfo.isNotEmpty) {
      final userId = (submissionInfo.first['user_id'] as num?)?.toInt();
      final foodName =
          submissionInfo.first['food_name']?.toString() ?? 'món ăn';

      if (userId != null) {
        String title;
        String message;

        if (status == 'APPROVED') {
          title = 'Món ăn của bạn đã được duyệt';
          message =
              'Món "$foodName" của bạn đã được Admin duyệt và thêm vào từ điển thực phẩm.';
        } else if (status == 'REJECTED') {
          title = 'Món ăn của bạn đã bị từ chối';
          message =
              'Món "$foodName" của bạn đã bị Admin từ chối. Lý do: ${adminNote ?? 'Không phù hợp hoặc thông tin chưa chính xác.'}';
        } else {
          title = 'Cập nhật trạng thái món ăn';
          message =
              'Món "$foodName" của bạn đã được cập nhật trạng thái: $status.';
        }

        await createUserNotification(
          userId: userId,
          title: title,
          message: message,
        );
      }
    }

    return updatedRows;
  }

  Future<List<Map<String, dynamic>>> getAllFoodsForAdmin() async {
    final db = await database;
    return db.query('FoodDictionary', orderBy: 'food_name COLLATE NOCASE');
  }

  Future<int> getFoodDictionaryCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM FoodDictionary'),
        ) ??
        0;
  }

  Future<int> upsertFoodForAdmin(
    Map<String, dynamic> food, {
    int? foodId,
  }) async {
    final db = await database;
    if (foodId == null) return db.insert('FoodDictionary', food);
    return db.update(
      'FoodDictionary',
      food,
      where: 'food_id = ?',
      whereArgs: [foodId],
    );
  }

  Future<int> deleteFoodForAdmin(int foodId) async {
    final db = await database;
    return db.delete(
      'FoodDictionary',
      where: 'food_id = ?',
      whereArgs: [foodId],
    );
  }

  Future<List<Map<String, dynamic>>> getMedicationDictionaryAdmin() async {
    final db = await database;
    return db.query('MedicationDictionary', orderBy: 'med_name COLLATE NOCASE');
  }

  Future<int> getMedicationDictionaryCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM MedicationDictionary'),
        ) ??
        0;
  }

  Future<int> upsertMedicationDictionary(
    Map<String, dynamic> med, {
    int? medId,
  }) async {
    final db = await database;
    if (medId == null) return db.insert('MedicationDictionary', med);
    return db.update(
      'MedicationDictionary',
      med,
      where: 'med_dict_id = ?',
      whereArgs: [medId],
    );
  }

  Future<int> deleteMedicationDictionaryItem(int medId) async {
    final db = await database;
    return db.delete(
      'MedicationDictionary',
      where: 'med_dict_id = ?',
      whereArgs: [medId],
    );
  }

  Future<List<Map<String, dynamic>>> getMedicalAlerts() async {
    final db = await database;
    return db.query('MedicalAlerts', orderBy: 'published_at DESC');
  }

  Future<int> upsertMedicalAlert(
    Map<String, dynamic> alert, {
    int? alertId,
  }) async {
    final db = await database;
    if (alertId == null) return db.insert('MedicalAlerts', alert);
    return db.update(
      'MedicalAlerts',
      alert,
      where: 'alert_id = ?',
      whereArgs: [alertId],
    );
  }

  Future<int> deleteMedicalAlert(int alertId) async {
    final db = await database;
    return db.delete(
      'MedicalAlerts',
      where: 'alert_id = ?',
      whereArgs: [alertId],
    );
  }

  Future<Map<String, dynamic>> getAdminOverviewStats() async {
    final db = await database;
    final now = DateTime.now();
    final monthStart = DateTime(
      now.year,
      now.month,
      1,
    ).toIso8601String().split('T')[0];
    final activeFrom = now
        .subtract(const Duration(days: 30))
        .toIso8601String()
        .split('T')[0];

    final totalUsers =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM Users'),
        ) ??
        0;
    final newUsersMonth =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM Users WHERE substr(created_at, 1, 10) >= ?',
            [monthStart],
          ),
        ) ??
        0;

    final activeUsers =
        Sqflite.firstIntValue(
          await db.rawQuery(
            '''
      SELECT COUNT(DISTINCT user_id) FROM (
        SELECT user_id FROM NutritionLogs WHERE consumed_date >= ?
        UNION
        SELECT user_id FROM DailySteps WHERE recorded_date >= ?
        UNION
        SELECT user_id FROM WeightLogs WHERE recorded_date >= ?
        UNION
        SELECT user_id FROM Medications
      )
    ''',
            [activeFrom, activeFrom, activeFrom],
          ),
        ) ??
        0;

    final avgAgeRaw = await db.rawQuery('''
      SELECT AVG(
        (julianday('now') - julianday(
          substr(birth_date, 7, 4) || '-' || substr(birth_date, 4, 2) || '-' || substr(birth_date, 1, 2)
        )) / 365.25
      ) AS avg_age
      FROM HealthProfiles
      WHERE birth_date IS NOT NULL AND birth_date LIKE '__/__/____'
    ''');
    final avgAge = (avgAgeRaw.first['avg_age'] as num?)?.toDouble() ?? 0.0;

    final male =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM HealthProfiles WHERE gender = 'Nam'",
          ),
        ) ??
        0;
    final female =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM HealthProfiles WHERE gender = 'Nữ'",
          ),
        ) ??
        0;

    return {
      'total_users': totalUsers,
      'active_users': activeUsers,
      'new_users_month': newUsersMonth,
      'avg_age': avgAge,
      'male_count': male,
      'female_count': female,
    };
  }

  // ==========================================
  // 10. QUẢN LÝ BƯỚC CHÂN (PEDOMETER)
  // ==========================================

  Future<int> updateDailySteps(int userId, int sensorSteps) async {
    final db = await database;
    String today = DateTime.now().toIso8601String().split('T')[0];

    // Kiểm tra xem đã có bản ghi cho ngày hôm nay chưa
    List<Map<String, dynamic>> res = await db.query(
      'DailySteps',
      where: 'user_id = ? AND recorded_date = ?',
      whereArgs: [userId, today],
    );

    if (res.isNotEmpty) {
      int currentStepCount = (res.first['step_count'] as num?)?.toInt() ?? 0;
      int lastSensorValue =
          (res.first['last_sensor_value'] as num?)?.toInt() ?? 0;

      // Nếu đây là lần đầu nhận được giá trị sensor (sau khi cài app hoặc upgrade)
      if (lastSensorValue == 0 && currentStepCount == 0) {
        return await db.update(
          'DailySteps',
          {'last_sensor_value': sensorSteps},
          where: 'user_id = ? AND recorded_date = ?',
          whereArgs: [userId, today],
        );
      }

      int delta = sensorSteps - lastSensorValue;
      if (delta < 0) {
        // Điện thoại khởi động lại hoặc sensor reset
        delta = 0;
      }

      int newStepCount = currentStepCount + delta;

      return await db.update(
        'DailySteps',
        {'step_count': newStepCount, 'last_sensor_value': sensorSteps},
        where: 'user_id = ? AND recorded_date = ?',
        whereArgs: [userId, today],
      );
    } else {
      // Nếu chưa có (ngày mới), khởi tạo với 0 bước chân nhưng gán last_sensor_value
      return await db.insert('DailySteps', {
        'user_id': userId,
        'step_count': 0,
        'step_target': 10000,
        'last_sensor_value': sensorSteps,
        'recorded_date': today,
      });
    }
  }

  Future<int> getStepsForDate(int userId, String date) async {
    final db = await database;
    List<Map<String, dynamic>> res = await db.query(
      'DailySteps',
      where: 'user_id = ? AND recorded_date = ?',
      whereArgs: [userId, date],
    );
    if (res.isNotEmpty) {
      return (res.first['step_count'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<int> getStepTargetForDate(int userId, String date) async {
    final db = await database;
    List<Map<String, dynamic>> res = await db.query(
      'DailySteps',
      where: 'user_id = ? AND recorded_date = ?',
      whereArgs: [userId, date],
    );
    if (res.isNotEmpty) {
      return (res.first['step_target'] as num?)?.toInt() ?? 10000;
    }
    return 10000;
  }

  Future<List<Map<String, dynamic>>> getPendingMedicationsForToday(
    int userId,
  ) async {
    final db = await database;
    String today = DateTime.now().toIso8601String().split('T')[0];
    return await db.rawQuery(
      '''
      SELECT m.med_name, ms.reminder_time
      FROM Medications m
      JOIN MedicationSchedules ms ON m.medication_id = ms.medication_id
      LEFT JOIN MedicationLogs ml ON m.medication_id = ml.medication_id AND ml.taken_date = ?
      WHERE m.user_id = ? AND ms.is_active = 1 AND ml.log_id IS NULL
    ''',
      [today, userId],
    );
  }

  Future<List<Map<String, dynamic>>> getRecentWeights(
    int userId,
    int limit,
  ) async {
    final db = await database;
    return await db.query(
      'WeightLogs',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'log_id DESC',
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> searchArticles(String keyword) async {
    final db = await database;
    return await db.query(
      'HealthArticles',
      where: 'title LIKE ? OR content LIKE ? OR summary LIKE ?',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
      limit: 5,
    );
  }

  // ==========================================
  // 11. KIỂM DUYỆT MÓN ĂN (FOOD MODERATION)
  // ==========================================

  Future<int> createCommunityPost({
    required int userId,
    required String authorName,
    required String category,
    required String content,
    String? imageUrl,
  }) async {
    final db = await database;
    final users = await db.query(
      'Users',
      columns: ['avatar_url'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    final authorAvatar = users.isNotEmpty
        ? users.first['avatar_url']?.toString()
        : null;
    return db.insert('CommunityPosts', {
      'user_id': userId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'category': category,
      'content': content,
      'image_url': imageUrl,
      'status': 'PENDING',
    });
  }

  Future<List<Map<String, dynamic>>> getCommunityPostsForAdmin({
    String? category,
    String status = 'PENDING',
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (status != 'ALL') {
      where.add('status = ?');
      args.add(status);
    }
    if (category != null && category.isNotEmpty && category != 'Tất cả') {
      where.add('category = ?');
      args.add(category);
    }
    return db.query(
      'CommunityPosts',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
  }

  Future<int> moderateCommunityPost(
    int postId,
    String status, {
    String? rejectReason,
  }) async {
    final db = await database;
    final updated = await db.update(
      'CommunityPosts',
      {
        'status': status,
        'reject_reason': rejectReason,
        'reviewed_at': DateTime.now().toIso8601String(),
      },
      where: 'post_id = ?',
      whereArgs: [postId],
    );

    // Tạo thông báo cho người đăng bài (hiển thị phía user)
    try {
      final rows = await db.query(
        'CommunityPosts',
        columns: ['user_id', 'category', 'content'],
        where: 'post_id = ?',
        whereArgs: [postId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final userId = (rows.first['user_id'] as num?)?.toInt();
        if (userId != null) {
          final category = (rows.first['category'] ?? '').toString();
          final content = (rows.first['content'] ?? '').toString();
          final snippet = content.length > 60
              ? '${content.substring(0, 60)}...'
              : content;
          final title = status == 'APPROVED'
              ? 'Bài viết đã được duyệt'
              : status == 'REJECTED'
              ? 'Bài viết bị từ chối'
              : 'Cập nhật bài viết';
          final message = status == 'APPROVED'
              ? 'Bài viết của bạn (${category.isEmpty ? 'Cộng đồng' : category}) đã được duyệt: $snippet'
              : status == 'REJECTED'
              ? 'Bài viết của bạn (${category.isEmpty ? 'Cộng đồng' : category}) bị từ chối: ${rejectReason ?? 'Vui lòng chỉnh sửa và gửi lại.'}'
              : 'Bài viết của bạn đã được cập nhật trạng thái: $status';

          await createUserNotification(
            userId: userId,
            title: title,
            message: message,
            relatedPostId: postId,
          );
        }
      }
    } catch (_) {
      // Không làm fail thao tác duyệt nếu notify gặp lỗi
    }

    return updated;
  }

  Future<int> adminDeleteCommunityPost(int postId) async {
    final db = await database;
    return db.delete(
      'CommunityPosts',
      where: 'post_id = ?',
      whereArgs: [postId],
    );
  }

  Future<int> adminClearCommunityPosts({
    String? status,
    String? category,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (status != null && status.isNotEmpty && status != 'ALL') {
      where.add('status = ?');
      args.add(status);
    }
    if (category != null && category.isNotEmpty && category != 'Tất cả') {
      where.add('category = ?');
      args.add(category);
    }
    return db.delete(
      'CommunityPosts',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
    );
  }

  Future<List<Map<String, dynamic>>> getCommunityFeedPosts({
    required int userId,
    String? category,
  }) async {
    final db = await database;
    // Dùng status literal để tránh lệch thứ tự tham số trong rawQuery.
    final where = <String>["p.status = 'APPROVED'"];
    // Thứ tự args khớp với dấu ? trong rawQuery:
    // 1) l.user_id = ?  -> userId
    // 2) (optional) p.category = ? -> category
    final args = <Object?>[userId];
    if (category != null && category.isNotEmpty && category != 'Tất cả') {
      where.add('p.category = ?');
      args.add(category);
    }
    return db.rawQuery('''
      SELECT p.*,
             CASE WHEN l.like_id IS NULL THEN 0 ELSE 1 END AS is_liked
      FROM CommunityPosts p
      LEFT JOIN CommunityPostLikes l
        ON p.post_id = l.post_id AND l.user_id = ?
      WHERE ${where.join(' AND ')}
      ORDER BY p.created_at DESC
    ''', args);
  }

  Future<bool> toggleCommunityPostLike({
    required int postId,
    required int userId,
  }) async {
    final db = await database;
    final existing = await db.query(
      'CommunityPostLikes',
      where: 'post_id = ? AND user_id = ?',
      whereArgs: [postId, userId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await db.delete(
        'CommunityPostLikes',
        where: 'post_id = ? AND user_id = ?',
        whereArgs: [postId, userId],
      );
      await db.rawUpdate(
        'UPDATE CommunityPosts SET likes_count = CASE WHEN likes_count > 0 THEN likes_count - 1 ELSE 0 END WHERE post_id = ?',
        [postId],
      );
      return false;
    }

    await db.insert('CommunityPostLikes', {
      'post_id': postId,
      'user_id': userId,
    });
    await db.rawUpdate(
      'UPDATE CommunityPosts SET likes_count = likes_count + 1 WHERE post_id = ?',
      [postId],
    );
    return true;
  }

  Future<int> addCommunityComment({
    required int postId,
    required int userId,
    required String authorName,
    required String comment,
  }) async {
    final db = await database;
    final id = await db.insert('CommunityPostComments', {
      'post_id': postId,
      'user_id': userId,
      'author_name': authorName,
      'comment': comment,
    });
    await db.rawUpdate(
      'UPDATE CommunityPosts SET comments_count = comments_count + 1 WHERE post_id = ?',
      [postId],
    );
    return id;
  }

  Future<List<Map<String, dynamic>>> getCommunityComments(int postId) async {
    final db = await database;
    return db.query(
      'CommunityPostComments',
      where: 'post_id = ?',
      whereArgs: [postId],
      orderBy: 'created_at DESC',
    );
  }

  Future<void> incrementCommunityShare(int postId) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE CommunityPosts SET shares_count = shares_count + 1 WHERE post_id = ?',
      [postId],
    );
  }
}
