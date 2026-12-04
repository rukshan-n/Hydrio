/// Shown wherever an email address is rejected.
const emailErrorMessage = 'Please enter a valid email address.';

final _emailPattern = RegExp(r'^[^@\s]+@(?:[^@\s.]+\.)+[^@\s.]{2,}$');

/// Whether [email] looks like a complete address, such as
/// "name@my-domain.co.uk".
bool isValidEmail(String email) => _emailPattern.hasMatch(email.trim());
