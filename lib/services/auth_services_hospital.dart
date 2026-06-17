import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../hospital/hospitalhome.dart';
import '../patient/UserHome.dart';





class HospitalAuthService {
  Future<void> hospitalLogin(Map<String, String> data, BuildContext context) async {
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: data['email']!,
        password: data['password']!,
      );

      User? user = credential.user;

      if (user == null) {
        throw Exception("Patient not found after login");
      }


      if (!user.emailVerified) {
        await user.sendEmailVerification();
        throw Exception("Email not verified. Verification email sent.");
      }

      DatabaseReference _database = FirebaseDatabase.instance.reference();
      String userId = user.uid;


      DatabaseReference databaseReference = _database.child('hospitals').child(userId);
      DatabaseEvent event = await databaseReference.once();

      if (event.snapshot.value == null) {
        throw Exception("No patient account found for this user");
      }

      var userData = event.snapshot.value;
      if (userData is! Map) {
        throw Exception("Invalid user data format");
      }


      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => HospitalHome()),
            (Route<dynamic> route) => false,
      );

    } catch (e) {

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );


      throw e;
    }
  }
  Future<void> sendVerificationEmail() async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
      print("Verification email sent to ${user.email}");
    }
  }
}
