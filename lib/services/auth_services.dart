import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthServices {

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<String> signUpUser({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? avatarUrl,
    String? address,
    String? cccd,
    String? province,
    String? birthDate,
    String? branchId,
    String? roomId,
    String? bedId,
    bool isVerify = true,
    bool isAdmin = false,        
    bool isStaff = false,        
  }) async {
    String res = "Có lỗi xảy ra";
    try {
      if (email.isNotEmpty && password.isNotEmpty && name.isNotEmpty) {
        UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        if (isVerify) {
          await userCredential.user?.sendEmailVerification();
          res = "Đăng ký thành công, vui lòng kiểm tra email để xác nhận tài khoản.";
        } else {
          res = "Đăng ký thành công, bạn có thể đăng nhập ngay.";
        }

        await _firestore.collection('user').doc(userCredential.user?.uid).set({
          'uid': userCredential.user?.uid,
          'name': name,
          'name_lowcase': name.toLowerCase(),
          'email': email,
          'phone': phone,
          'address': address ?? '',
          'cccd': cccd ?? '',
          'province': province ?? '',
          'birthDate': birthDate ?? '',
          'avatarUrl': avatarUrl ?? '',
          'createdAt': DateTime.now(),
          'updateAt': DateTime.now(),
          'isDisabled': false,
          'isAdmin': isAdmin,   
          'isStaff': isStaff,       
          'warningCount': 0,
          'branchId': branchId ?? '',
          'roomId': roomId ?? '',
          'bedId': bedId ?? '',
          'isVerify': isVerify,
        });
      } else {
        res = "Vui lòng điền đầy đủ thông tin.";
      }
    } catch (e) {
      if (e is FirebaseAuthException) {
        if (e.code == 'email-already-in-use') {
          res = "Email đã được sử dụng.";
        } else if (e.code == 'weak-password') {
          res = "Mật khẩu quá yếu.";
        } else {
          res = e.message ?? "Có lỗi xảy ra";
        }
      } else {
        res = "Có lỗi xảy ra: $e";
      }
    }
    return res;
  }

  Future<String> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      DocumentSnapshot userDoc = await _firestore.collection('user').doc(userCredential.user?.uid).get();

      if (userDoc.exists) {
        bool isDisabled = userDoc['isDisabled'] ?? false;
        if (isDisabled) {
          return "Tài khoản của bạn đã bị khóa.";
        }

        bool isVerify = userDoc['isVerify'] ?? true;
        if (isVerify) {
          if (userCredential.user?.emailVerified ?? false) {
            return "Đăng nhập thành công!";
          } else {
            return "Vui lòng xác thực email trước khi đăng nhập.";
          }
        } else {
          return "Đăng nhập thành công!";
        }
      } else {
        return "Tài khoản không tồn tại.";
      }
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-credential':
          return "Thông tin xác thực không hợp lệ hoặc đã hết hạn. Vui lòng đăng nhập lại.";
        case 'user-not-found':
          return "Tài khoản không tồn tại. Vui lòng đăng ký.";
        case 'wrong-password':
          return "Mật khẩu không đúng. Vui lòng kiểm tra lại.";
        case 'invalid-email':
          return "Địa chỉ email không hợp lệ.";
        case 'user-disabled':
          return "Tài khoản của bạn đã bị khóa.";
        case 'too-many-requests':
          return "Bạn đã thực hiện quá nhiều lần. Vui lòng thử lại sau.";
        default:
          return "Lỗi đăng nhập: ${e.message}";
      }
    }
  }

}