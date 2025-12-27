import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/contact.dart';

class FirestoreHelper {
  final CollectionReference contactCollection =
      FirebaseFirestore.instance.collection('contacts');

  // เพิ่มข้อมูลและคืนค่า Document ID กลับมา
  Future<String> addContactReturnId(Contact contact) async {
    DocumentReference docRef = await contactCollection.add(contact.toFirestoreMap());
    return docRef.id;
  }

  // อัปเดตข้อมูลบน Cloud
  Future<void> updateContact(Contact contact) async {
    if (contact.firestoreId != null) {
      await contactCollection.doc(contact.firestoreId).update(contact.toFirestoreMap());
    }
  }

  // ลบข้อมูลบน Cloud
  Future<void> deleteContact(String firestoreId) async {
    await contactCollection.doc(firestoreId).delete();
  }
}