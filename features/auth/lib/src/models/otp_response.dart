/// Response payload from `/api/v2.0/getloginotp`.
class OtpResponse {
  const OtpResponse({required this.username, required this.pin});

  factory OtpResponse.fromJson(Map<String, dynamic> json) {
    return OtpResponse(
      // Prod returns these as numbers, dev as strings.
      username: json['username']?.toString() ?? '',
      pin: json['pin']?.toString() ?? '',
    );
  }

  final String username;
  final String pin;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'username': username,
    'pin': pin,
  };
}
