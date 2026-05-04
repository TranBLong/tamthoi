import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/student.dart';
import '../services/api_service.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key});

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  late final ApiService api;
  late Stream<List<Student>> _studentsStream;
  bool _isStreaming = true;

  @override
  void initState() {
    super.initState();
    final dio = Dio()
      ..interceptors.add(LogInterceptor(requestBody: true, responseBody: true));
    api = ApiService(dio);
    _studentsStream = getStudentsStream();
  }

  Stream<List<Student>> getStudentsStream() async* {
    while (mounted && _isStreaming) {
      try {
        yield await api.getStudents();
      } catch (_) {
        yield [];
      }

      await Future.delayed(const Duration(seconds: 3));

      if (!_isStreaming) break;
    }
  }

  Future<void> _reloadStudents() async {
    _isStreaming = false;
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;

    _isStreaming = true;
    setState(() {
      _studentsStream = getStudentsStream();
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  void _handleApiError(Object error) {
    if (!mounted) return;

    if (error is DioException) {
      _showMessage('Server error', isError: true);
    } else {
      _showMessage('Unexpected error', isError: true);
    }
  }

  Future<void> _openStudentForm({Student? student}) async {
    final isEdit = student != null;
    final nameController = TextEditingController(
      text: isEdit ? student!.name : '',
    );
    final ageController = TextEditingController(
      text: isEdit ? student!.age.toString() : '',
    );
    final emailController = TextEditingController(
      text: isEdit ? student!.email : '',
    );
    bool isSubmitting = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final formKey = GlobalKey<FormState>();

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              if (!(formKey.currentState?.validate() ?? false)) return;

              setDialogState(() => isSubmitting = true);
              try {
                final name = nameController.text.trim();
                final age = int.parse(ageController.text.trim());
                final email = emailController.text.trim();

                if (isEdit) {
                  await api.updateStudent(
                    student!.id!,
                    Student(id: student.id, name: name, age: age, email: email),
                  );
                } else {
                  await api.addStudent(
                    Student(name: name, age: age, email: email),
                  );
                }

                if (!mounted) return;
                Navigator.of(dialogContext).pop(true);
              } catch (e) {
                if (mounted) {
                  setDialogState(() => isSubmitting = false);
                  _handleApiError(e);
                }
              }
            }

            return AlertDialog(
              title: Text(isEdit ? 'Edit student' : 'Add student'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter name';
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        controller: ageController,
                        decoration: const InputDecoration(labelText: 'Age'),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          final age = int.tryParse(value?.trim() ?? '');
                          if (age == null || age <= 0) {
                            return 'Enter a valid age';
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        controller: emailController,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter email';
                          }
                          if (!value.contains('@')) {
                            return 'Invalid email';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : submit,
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEdit ? 'Save' : 'Add'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    ageController.dispose();
    emailController.dispose();

    if (result == true) {
      await _reloadStudents();
      if (mounted) {
        _showMessage(isEdit ? 'Student updated' : 'Student added');
      }
    }
  }

  Future<void> _showDetails(Student student) async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(student.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ID: ${student.id}'),
              Text('Age: ${student.age}'),
              Text('Email: ${student.email}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDelete(Student student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete student'),
          content: Text('Delete ${student.name} ?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      _showMessage('Deleting...');
      await api.deleteStudent(student.id!);
      await _reloadStudents();
      if (mounted) {
        _showMessage('Student deleted');
      }
    } catch (e) {
      _handleApiError(e);
    }
  }

  @override
  void dispose() {
    _isStreaming = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Students'),
        actions: [
          IconButton(
            onPressed: _reloadStudents,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openStudentForm(),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<Student>>(
        stream: _studentsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final students = snapshot.data ?? [];
          if (students.isEmpty) {
            return const Center(child: Text('No students yet'));
          }

          return RefreshIndicator(
            onRefresh: _reloadStudents,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: students.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final student = students[index];
                return ListTile(
                  title: Text(student.name),
                  subtitle: Text('Age: ${student.age} | ${student.email}'),
                  onTap: () => _showDetails(student),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _openStudentForm(student: student);
                      } else if (value == 'delete') {
                        _confirmDelete(student);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
