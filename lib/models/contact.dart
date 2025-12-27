class Contact {
  int? id;             // ID ของ SQLite (Local)
  String? firestoreId; // ID ของ Firebase (Cloud)
  String name;
  String phoneNumber;
  String? avatarUrl;   // URL รูปภาพ Avatar
  int isSynced;        // 0 = ยังไม่ Sync, 1 = Sync แล้ว

  Contact({
    this.id,
    this.firestoreId,
    required this.name,
    required this.phoneNumber,
    this.avatarUrl,
    this.isSynced = 0, // Default คือ 0 (Offline)
  });

  // แปลง Object -> Map สำหรับบันทึก
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firestoreId': firestoreId,
      'name': name,
      'phoneNumber': phoneNumber,
      'avatarUrl': avatarUrl,
      'isSynced': isSynced,
    };
  }
  
  // แปลง Object -> Map สำหรับส่งขึ้น Firebase (ไม่เอา id เครื่อง)
  Map<String, dynamic> toFirestoreMap() {
    return {
      'name': name,
      'phoneNumber': phoneNumber,
      'avatarUrl': avatarUrl,
    };
  }

  // สร้าง Object จาก Map (SQLite)
  static Contact fromMap(Map<String, dynamic> map) {
    return Contact(
      id: map['id'],
      firestoreId: map['firestoreId'],
      name: map['name'],
      phoneNumber: map['phoneNumber'],
      avatarUrl: map['avatarUrl'],
      isSynced: map['isSynced'] ?? 0,
    );
  }

  // Factory to convert JSON from External API (JSONPlaceholder)
  factory Contact.fromApi(Map<String, dynamic> json) {
    final int userId = json['id'] ?? 0;
    return Contact(
      // We do NOT use the API's ID. We let SQLite generate a new local ID.
      // We do NOT set firestoreId yet.
      name: json['name'],
      phoneNumber: json['phone'],
      // สร้าง Avatar URL จาก pravatar.cc โดยใช้ userId เป็น seed
      avatarUrl: 'https://i.pravatar.cc/150?u=$userId',
      isSynced: 0, // Set to 0 so it will be synced to Firebase later
    );
  }
}