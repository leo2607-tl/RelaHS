import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UserServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<DocumentSnapshot?> getUserDoc() async {
    final user = _auth.currentUser;
    if (user != null) {
      return await _firestore.collection('user').doc(user.uid).get();
    }
    return null;
  }

  Future<DocumentSnapshot?> getUserById(String uid) async {
    try {
      return await _firestore.collection('user').doc(uid).get();
    } catch (e) {
      print('Error getting user by id: $e');
      return null;
    }
  }

  Stream<DocumentSnapshot>? getCurrentUserStream() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore.collection('user').doc(user.uid).snapshots();
    }
    return null;
  }

  Stream<QuerySnapshot> getAllUsers() {
    return _firestore.collection('user').snapshots();
  }

  Stream<QuerySnapshot> getUsersByCondition({
    String? field,
    dynamic value,
  }) {
    if (field != null && value != null) {
      return _firestore
          .collection('user')
          .where(field, isEqualTo: value)
          .snapshots();
    }
    return getAllUsers();
  }

  Future<String> updateUser({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    try {
      await _firestore.collection('user').doc(uid).update(data);
      return 'Cập nhật thành công';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<String> deleteUser(String uid) async {
    try {
      await _firestore.collection('user').doc(uid).delete();
      return 'Xóa người dùng thành công';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<bool> isAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('user').doc(uid).get();
      if (doc.exists) {
        return doc.data()?['isAdmin'] ?? false;
      }
      return false;
    } catch (e) {
      print('Error checking admin: $e');
      return false;
    }
  }

  Future<String> toggleAdmin(String uid, bool isAdmin) async {
    try {
      await _firestore.collection('user').doc(uid).update({
        'isAdmin': isAdmin,
        'updateAt': FieldValue.serverTimestamp(),
      });
      return isAdmin ? 'Đã cấp quyền Admin' : 'Đã bỏ quyền Admin';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<String> toggleDisable(String uid, bool isDisabled) async {
    try {
      await _firestore.collection('user').doc(uid).update({
        'isDisabled': isDisabled,
        'updateAt': FieldValue.serverTimestamp(),
      });
      return isDisabled ? 'Đã khóa tài khoản' : 'Đã mở khóa tài khoản';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<String> incrementWarning(String uid) async {
    try {
      await _firestore.collection('user').doc(uid).update({
        'warningCount': FieldValue.increment(1),
        'updateAt': FieldValue.serverTimestamp(),
      });
      return 'Đã tăng cảnh báo';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<String> resetWarning(String uid) async {
    try {
      await _firestore.collection('user').doc(uid).update({
        'warningCount': 0,
        'updateAt': FieldValue.serverTimestamp(),
      });
      return 'Đã reset cảnh báo';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Stream<QuerySnapshot> getUsersByBranch(String branchId) {
    return _firestore
        .collection('user')
        .where('branchId', isEqualTo: branchId)
        .snapshots();
  }

  Stream<QuerySnapshot> getUsersByRoom(String roomId) {
    return _firestore
        .collection('user')
        .where('roomId', isEqualTo: roomId)
        .snapshots();
  }

  Stream<QuerySnapshot> getUsersByBed(String bedId) {
    return _firestore
        .collection('user')
        .where('bedId', isEqualTo: bedId)
        .snapshots();
  }

  Future<List<DocumentSnapshot>> searchUsers(String query) async {
    try {
      final queryLower = query.toLowerCase();
      final snapshot = await _firestore.collection('user').get();
      
      return snapshot.docs.where((doc) {
        final data = doc.data();
        final name = (data['name'] ?? '').toString().toLowerCase();
        final email = (data['email'] ?? '').toString().toLowerCase();
        final phone = (data['phone'] ?? '').toString().toLowerCase();
        
        return name.contains(queryLower) ||
               email.contains(queryLower) ||
               phone.contains(queryLower);
      }).toList();
    } catch (e) {
      print('Error searching users: $e');
      return [];
    }
  }

  Future<String> toggleStaff(String uid, bool isStaff) async {
    try {
      await _firestore.collection('user').doc(uid).update({
        'isStaff': isStaff,
        'updateAt': FieldValue.serverTimestamp(),
      });
      return isStaff ? 'Đã cấp quyền Staff' : 'Đã bỏ quyền Staff';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

}
