import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../doctor/DoctorHome.dart';
import '../doctor/DoctorLogin.dart';


void main() {
  runApp(new MaterialApp(
    home: new AuthGateDoctor(),
  ));
}


class AuthGateDoctor extends StatelessWidget {
  const AuthGateDoctor({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context,snapshot){
          if(!snapshot.hasData) {
            return DoctorLogin();
          }
          return DoctorHome();
        }
    );
  }
}