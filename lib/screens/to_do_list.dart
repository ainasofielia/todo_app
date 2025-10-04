import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../firebase_options.dart';
import '../services/auth_service.dart';
import '../screens/login_screen.dart';

class TodoHomePage extends StatefulWidget {
  const TodoHomePage({super.key, required this.title});
  final String title;

  @override
  State<TodoHomePage> createState() => _TodoHomePageState();
}

class _TodoHomePageState extends State<TodoHomePage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _subtitleController = TextEditingController();
  final AuthService _auth = AuthService();

  // Get current user
  User? get _user => FirebaseAuth.instance.currentUser;

  // Get user-specific tasks collection
  CollectionReference<Map<String, dynamic>> get _tasksRef {
    if (_user == null) {
      throw Exception('User not logged in');
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_user!.uid)
        .collection('tasks');
  }

  Future<void> _addTask() async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Add New Task"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: "Title"),
              ),
              TextField(
                controller: _subtitleController,
                decoration: const InputDecoration(labelText: "Description"),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_titleController.text.isNotEmpty &&
                    _subtitleController.text.isNotEmpty) {
                  await _tasksRef.add({
                    "title": _titleController.text.trim(),
                    "subtitle": _subtitleController.text.trim(),
                    "done": false,
                    "createdAt": FieldValue.serverTimestamp(),
                    "userId": _user!.uid, // Store user ID for extra security
                  });
                  _titleController.clear();
                  _subtitleController.clear();
                  if (mounted) Navigator.pop(context);
                }
              },
              child: const Text("Add"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteTask(DocumentReference doc) async {
    await doc.delete();
  }

  Future<void> _toggleDone(DocumentReference doc, bool value) async {
    await doc.update({"done": value});
  }

  Future<void> _logout() async {
    await _auth.signOut();
    // Navigate back to login screen after signing out
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => LoginScreen(auth: _auth)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        actions: [
          // Show user email in app bar
          if (_user?.email != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Center(child: Text(_user!.email!)),
            ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _tasksRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('No tasks yet. Tap + to add.'));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final task = doc.data();
              final title = task["title"] as String? ?? "";
              final subtitle = task["subtitle"] as String? ?? "";
              final done = task["done"] as bool? ?? false;

              return ListTile(
                title: Text(title),
                subtitle: Text(subtitle),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: done,
                      onChanged: (value) {
                        if (value != null) _toggleDone(doc.reference, value);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deleteTask(doc.reference),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTask,
        child: const Icon(Icons.add),
      ),
    );
  }
}
