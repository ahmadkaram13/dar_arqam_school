class AuthUserModel {
  final String uid;
  final String fullName;
  final String email;

  const AuthUserModel({
    required this.uid,
    required this.fullName,
    required this.email,
  });

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
    };
  }

  factory AuthUserModel.fromJson(
      Map<String, dynamic> json,
      ) {
    return AuthUserModel(
      uid: json['uid'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
    );
  }
}