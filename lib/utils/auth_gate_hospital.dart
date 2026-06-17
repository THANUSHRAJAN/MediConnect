import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:patientmonitor/hospital/hospitalhome.dart';
import 'package:patientmonitor/hospital/hospitallog.dart';

import '../doctor/DoctorHome.dart';
import '../doctor/DoctorLogin.dart';


void main() {
  runApp(new MaterialApp(
    home: new AuthGateHospital(),
  ));
}


class AuthGateHospital extends StatelessWidget {
  const AuthGateHospital({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context,snapshot){
          if(!snapshot.hasData) {
            return HospitalLogin();
          }
          return HospitalHome();
        }
    );
  }
}