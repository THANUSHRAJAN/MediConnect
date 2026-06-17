import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

class AesEncryptionPage extends StatefulWidget {
  const AesEncryptionPage({super.key});

  @override
  State<AesEncryptionPage> createState() => _AesEncryptionPageState();
}

class _AesEncryptionPageState extends State<AesEncryptionPage> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  String result = "";


  enc.Key _generateKey(String password) {
    final keyBytes = sha256.convert(utf8.encode(password)).bytes;
    return enc.Key(Uint8List.fromList(keyBytes));
  }


  void _encrypt() {
    if (_textController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() {
        result = "Enter text and password";
      });
      return;
    }

    final key = _generateKey(_passwordController.text);
    final iv = enc.IV.fromLength(16);

    final encrypter =
    enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

    final encrypted =
    encrypter.encrypt(_textController.text, iv: iv);

    setState(() {
      result = encrypted.base64;
    });
  }


  void _decrypt() {
    if (_textController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() {
        result = "Enter encrypted text and password";
      });
      return;
    }

    try {
      final key = _generateKey(_passwordController.text);
      final iv = enc.IV.fromLength(16);

      final encrypter =
      enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

      final decrypted =
      encrypter.decrypt64(_textController.text, iv: iv);

      setState(() {
        result = decrypted;
      });
    } catch (e) {
      setState(() {
        result = "Invalid password or encrypted text";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("AES Encryption Page"),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: _textController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Enter Text / Encrypted Text",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "Enter Password",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _encrypt,
                      child: const Text("Encrypt"),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _decrypt,
                      child: const Text("Decrypt"),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              const Text(
                "Result:",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              SelectableText(
                result,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
