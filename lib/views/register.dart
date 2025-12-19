// lib/views/register.dart
import 'package:flutter/material.dart';
import 'package:campus_chronicles/controller/registercontroller.dart';
import 'package:campus_chronicles/route/route.dart' as route;

class Register extends StatefulWidget {
  const Register({super.key});

  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> {
  final RegisterController registerController = RegisterController();

  @override
  void dispose() {
    registerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(50),
        child: Center(
          child: Form(
            key: registerController.formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 500,
                  height: 300,
                  child: Image.asset('assets/images/newsmedia.png'),
                ),
                const Text(
                  "Join Campus Chronicles today!",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Create an account to stay updated with the latest campus news, "
                  "events, and stories. Sign up now and be part of our community!",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 40),

                // First name
                TextFormField(
                  controller: registerController.firstnameController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: "Enter Firstname",
                    labelText: "Firstname",
                    prefixIcon: Icon(Icons.person_outlined),
                  ),
                  validator: (value) =>
                      registerController.validateField(value, 'First Name'),
                ),
                registerSpacing(),

                // Last name
                TextFormField(
                  controller: registerController.lastnameController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: "Enter Lastname",
                    labelText: "Lastname",
                    prefixIcon: Icon(Icons.person_outlined),
                  ),
                  validator: (value) =>
                      registerController.validateField(value, 'Last Name'),
                ),
                registerSpacing(),

                // Email
                TextFormField(
                  controller: registerController.emailController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: "Enter Email",
                    labelText: "Email",
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: registerController.validateEmail,
                ),
                registerSpacing(),

                // Password
                TextFormField(
                  controller: registerController.passwordController,
                  obscureText: registerController.isHidden,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: "Enter Password",
                    labelText: "Password",
                    prefixIcon: const Icon(Icons.lock_outlined),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          registerController.isHidden =
                              !registerController.isHidden;
                        });
                      },
                      icon: Icon(
                        registerController.isHidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: registerController.validatePassword,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                ),
                registerSpacing(),

                // Confirm password
                TextFormField(
                  controller: registerController.confirmpasswordController,
                  obscureText: registerController.isHiddenConfirm,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: "Confirm Password",
                    labelText: "Confirm Password",
                    prefixIcon: const Icon(Icons.lock_outlined),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          registerController.isHiddenConfirm =
                              !registerController.isHiddenConfirm;
                        });
                      },
                      icon: Icon(
                        registerController.isHiddenConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: registerController.validateConfirmPassword,
                ),
                registerSpacing(),

                // SIGN UP button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async =>
                        registerController.performRegistration(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[800],
                      foregroundColor: Colors.white,
                    ),
                    child: const Text(
                      "SIGN UP",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                registerSpacing(),

                // Already have account? Login
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already have an account?',
                      style: TextStyle(
                        fontSize: 15,
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pushNamed(context, route.login),
                      child: const Text(
                        '  Login',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  SizedBox registerSpacing() => const SizedBox(height: 20);
}
