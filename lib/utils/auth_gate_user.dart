import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../patient/UserHome.dart';
import '../patient/UserLogin.dart';







void main() {
  runApp(new MaterialApp(
    home: new AuthGateUser(),
  ));
}


class AuthGateUser extends StatelessWidget {
  const AuthGateUser({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context,snapshot){
          if(!snapshot.hasData) {
            return PatientLogin();
          }
          return PatientHome();
        }
    );
  }
}