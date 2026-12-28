
import 'package:material_ui/material_ui.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

class LocalDatabaseScreen extends StatefulWidget {
  const LocalDatabaseScreen({super.key});

  @override
  State<LocalDatabaseScreen> createState() =>
      _LocalDatabaseScreenState();
}

class _LocalDatabaseScreenState
    extends State<LocalDatabaseScreen> {
  final nameController = TextEditingController();
  final classController = TextEditingController();

  final Box students = Hive.box('local_students');

  Future<void> addStudent() async {
    final name = nameController.text.trim();
    final grade = classController.text.trim();

    if (name.isEmpty || grade.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter student name and class'),
        ),
      );
      return;
    }

    await students.add({
      'name': name,
      'grade': grade,
      'createdAt': DateTime.now().toIso8601String(),
    });

    nameController.clear();
    classController.clear();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Student saved to local database'),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    classController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
        title: const Text('Dar-e-Arqam Local Database'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Offline Student Management',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Student Name',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: classController,
              decoration: const InputDecoration(
                labelText: 'Class',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: addStudent,
                icon: const Icon(Icons.save),
                label: const Text('Save Student Locally'),
              ),
            ),

            const SizedBox(height: 16),

            Expanded(
              child: ValueListenableBuilder<Box>(
                valueListenable: students.listenable(),
                builder: (context, box, _) {
                  if (box.isEmpty) {
                    return const Center(
                      child: Text(
                        'No students saved yet',
                      ),
                    );
                  }

                  final records = box.toMap().entries.toList();

                  return ListView.builder(
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final record = records[index];
                      final student =
                      Map<String, dynamic>.from(record.value);

                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person),
                          ),
                          title: Text(
                            student['name']?.toString() ?? '',
                          ),
                          subtitle: Text(
                            'Class: ${student['grade'] ?? ''}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete,
                              color: Colors.red,
                            ),
                            onPressed: () async {
                              await box.delete(record.key);
                            },
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
