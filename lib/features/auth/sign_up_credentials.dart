/// Email and password from sign-up step 1, passed to step 2 through the route.
/// The password is only held in memory and never stored.
class SignUpCredentials {
  const SignUpCredentials({required this.email, required this.password});

  final String email;
  final String password;
}
