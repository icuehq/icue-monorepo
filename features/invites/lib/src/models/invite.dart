import 'package:flutter/foundation.dart';

@immutable
class Invitee {
  const Invitee({
    required this.name,
    required this.mobile,
    this.passcode = '',
    this.isActive = true,
  });

  factory Invitee.fromJson(Map<String, dynamic> json) => Invitee(
    name: json['Name'] as String? ?? '',
    mobile: '${json['Mobile'] ?? ''}',
    passcode: '${json['Passcode'] ?? ''}',
    isActive: json['IsActive'] as bool? ?? true,
  );

  final bool isActive;
  final String mobile;
  final String name;
  final String passcode;

  Map<String, dynamic> toJson() => {'Name': name, 'Mobile': mobile};
}

@immutable
class Invite {
  const Invite({
    required this.id,
    required this.visitorType,
    required this.inviteType,
    required this.eventDate,
    required this.eventTime,
    required this.venue,
    required this.note,
    required this.invitees,
    required this.invitedBy,
    required this.inviterRole,
  });

  factory Invite.fromJson(Map<String, dynamic> json) => Invite(
    id: (json['Id'] as num?)?.toInt() ?? 0,
    visitorType: json['VisitorType'] as String? ?? '',
    inviteType: json['InviteType'] as String? ?? '',
    eventDate: json['EventDate'] as String? ?? '',
    eventTime: json['EventTime'] as String? ?? '',
    venue: json['Venue'] as String? ?? '',
    note: json['InviteNote'] as String? ?? '',
    invitees: [
      for (final item in json['Invitees'] as List<dynamic>? ?? <dynamic>[])
        if (item is Map<String, dynamic>) Invitee.fromJson(item),
    ],
    invitedBy: json['InvitedBy'] as String? ?? '',
    inviterRole: json['InviterRole'] as String? ?? '',
  );

  /// `MM/dd/yyyy`, as the server stores it.
  final String eventDate;

  /// 24-hour `HH:mm`.
  final String eventTime;
  final int id;
  final String invitedBy;
  final String inviteType;
  final List<Invitee> invitees;
  final String inviterRole;
  final String note;
  final String venue;
  final String visitorType;
}

@immutable
class NewInvite {
  const NewInvite({
    required this.visitorType,
    required this.inviteType,
    required this.eventDate,
    required this.eventTime,
    required this.venue,
    required this.invitees,
    this.note = '',
    this.invitedBy = '',
    this.inviterRole = '',
    this.inviterMobile = '',
    this.inviterRoleId = 0,
  });

  final String eventDate;
  final String eventTime;
  final String invitedBy;
  final String inviteType;
  final List<Invitee> invitees;
  final String inviterMobile;
  final String inviterRole;
  final int inviterRoleId;
  final String note;
  final String venue;
  final String visitorType;

  Map<String, dynamic> toJson() => {
    'VisitorType': visitorType,
    'InviteType': inviteType,
    'EventDate': eventDate,
    'EventTime': eventTime,
    'Venue': venue,
    'InviteNote': note,
    'Contacts': [
      for (final (index, invitee) in invitees.indexed)
        {'id': index + 1, ...invitee.toJson()},
    ],
    'InvitorName': invitedBy,
    'InvitorRole': inviterRole,
    'InvitorMobile': inviterMobile,
    'InviterName': invitedBy,
    'InviterMobile': inviterMobile,
    'InviterRoleId': inviterRoleId,
    'InviterRole': inviterRole,
  };
}
