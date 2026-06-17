import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';

class Sha256Page extends StatefulWidget {
  const Sha256Page({super.key});

  @override
  State<Sha256Page> createState() => _Sha256PageState();
}

class _Sha256PageState extends State<Sha256Page> {

  final TextEditingController _inputController = TextEditingController();
  String result = "";

  void _generateHash() {
    if (_inputController.text.isEmpty) {
      setState(() {
        result = "Enter text to hash";
      });
      return;
    }


    final bytes = utf8.encode(_inputController.text);


    final digest = sha256.convert(bytes);

    setState(() {
      result = digest.toString();
    });
  }

  void _clear() {
    _inputController.clear();
    setState(() {
      result = "";
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("SHA-256 Generator"),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            children: [

              TextField(
                controller: _inputController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Enter Text",
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _generateHash,
                      child: const Text("Generate SHA-256"),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _clear,
                      child: const Text("Clear"),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              const Text(
                "Hash Result:",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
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
