import 'school_auth_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final auth = Get.find<AuthController>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool hidePassword = true;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (auth.isLoading.value) return;
    FocusScope.of(context).unfocus();
    final success = await auth.login(
      emailController.text,
      passwordController.text,
    );

    if (!mounted) return;

    if (success) {
      // On the root route AuthGate already responds to the session event.
      if (ModalRoute.of(context)?.settings.name == '/') return;
      final verified = auth.isEmailVerified;

      Navigator.pushNamedAndRemoveUntil(
        context,
        verified ? '/' : '/verify-email',
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage.value,
            style: TextStyle(color: Theme.of(context).colorScheme.onError),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolAuthPage(
      registration: false,
      children: [
        TextField(
          controller: emailController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.username],
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: schoolInput('Email address', Icons.mail_outline),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: passwordController,
          style: const TextStyle(color: Color(0xff102b50)),
          cursorColor: const Color(0xff1545ba),
          autofillHints: const [AutofillHints.password],
          obscureText: hidePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => login(),
          decoration: schoolInput('Password', Icons.lock_outline,
            suffix: IconButton(
              color: const Color(0xff1545ba),
              tooltip: hidePassword ? 'Show password' : 'Hide password',
              icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => hidePassword = !hidePassword),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.pushNamed(context, '/forgot-password'),
            child: const Text('Forgot password?'),
          ),
        ),
        Obx(() => AuthSubmit(
          label: 'Sign in',
          busy: auth.isLoading.value,
          onPressed: login,
        )),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pushNamed(context, '/register'),
          child: const Text('New student? Create account'),
        ),
      ],
    );
  }
}
