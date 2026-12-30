import 'school_auth_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final auth = Get.find<AuthController>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  bool hidePassword = true;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  Future<void> register() async {
    if (auth.isLoading.value) return;
    final success = await auth.register(
      nameController.text,
      emailController.text,
      passwordController.text,
      confirmController.text,
    );

    if (!mounted) return;

    if (success) {
      passwordController.clear();
      confirmController.clear();

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/verify-email',
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.errorMessage.value)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolAuthPage(
      registration: true,
      children: [
        TextField(
          controller: nameController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.name],
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: schoolInput('Full name', Icons.person_outline),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: emailController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.email],
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: schoolInput('Email address', Icons.mail_outline),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: passwordController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.newPassword],
          obscureText: hidePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: schoolInput('Password', Icons.lock_outline,
            suffix: IconButton(
              color: const Color(0xff1545ba),
              tooltip: hidePassword ? 'Show password' : 'Hide password',
              icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => hidePassword = !hidePassword),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: confirmController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.newPassword],
          obscureText: hidePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => register(),
          decoration: schoolInput('Confirm password', Icons.lock_outline),
        ),
        const SizedBox(height: 22),
        Obx(() => AuthSubmit(
          label: 'Create account',
          busy: auth.isLoading.value,
          onPressed: register,
        )),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
          child: const Text('Already registered? Sign in'),
        ),
      ],
    );
  }
}
