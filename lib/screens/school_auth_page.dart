import 'auth_crest.dart';
import 'package:material_ui/material_ui.dart';
import 'design_foundation.dart';

const _ink = Color(0xff102b50);
const _gold = Color(0xffffce37);
const _blue = Color(0xff1545ba);

class SchoolAuthPage extends StatelessWidget {
  const SchoolAuthPage({
    super.key,
    required this.registration,
    required this.children,
  });

  final bool registration;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? const Color(0xff091b36) : Colors.white;
    return Scaffold(
      backgroundColor: surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: LayoutBuilder(builder: (context, bounds) {
              final compact = bounds.maxHeight < 590;
              return SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(children: [
                  Row(children: [
                    if (Navigator.canPop(context)) const BackButton()
                    else const SizedBox(width: 20),
                    const Expanded(child: Text('Dar-e-Arqam',
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900))),
                    const AuthThemeSwitch(),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: AuthCrest(
                      size: compact ? 76.0 :
                          (bounds.maxHeight * (registration ? .18 : .26))
                              .clamp(106.0, 230.0).toDouble(),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: dark
                            ? const [Color(0xff143974), _ink]
                            : const [_blue, Color(0xff092b84)],
                      ),
                    ),
                    child: TextButtonTheme(
                      data: TextButtonThemeData(
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (registration) ...[
                            const Text('Create account',
                              style: TextStyle(color: Colors.white, fontSize: 30,
                                fontWeight: FontWeight.w800, letterSpacing: -.7)),
                            const SizedBox(height: 6),
                            const Text('Register as a Dar-e-Arqam student.',
                              style: TextStyle(color: Color(0xffdceaff), fontSize: 16)),
                            const SizedBox(height: 24),
                          ],
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ]),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class AuthThemeSwitch extends StatelessWidget {
  const AuthThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: () async {
        try {
          await saveSchoolMode(dark ? ThemeMode.light : ThemeMode.dark);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not save appearance. Try again.')),
            );
          }
        }
      },
      icon: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero : const Duration(milliseconds: 280),
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: -.18, end: 0).animate(animation),
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Icon(
          dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          key: ValueKey(dark),
          color: dark ? const Color(0xffffce37) : const Color(0xff1545ba),
          size: 26,
        ),
      ),
    );
  }
}

InputDecoration schoolInput(String label, IconData icon, {Widget? suffix}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(32),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    filled: true,
    fillColor: Colors.white,
    hintText: label,
    hintStyle: const TextStyle(color: Color(0xff52647a)),
    contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(borderSide: const BorderSide(color: _gold, width: 2)),
    prefixIcon: Padding(
      padding: const EdgeInsets.all(7),
      child: CircleAvatar(radius: 20, backgroundColor: _blue,
        child: Icon(icon, color: Colors.white, size: 21)),
    ),
    suffixIcon: suffix,
    suffixIconColor: _blue,
  );
}

class AuthSubmit extends StatelessWidget {
  const AuthSubmit({super.key, required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: _gold, foregroundColor: _ink,
        disabledBackgroundColor: _gold,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(vertical: 17),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      child: busy
          ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(
              semanticsLabel: label, strokeWidth: 2, color: _ink))
          : Text(label),
    );
  }
}
