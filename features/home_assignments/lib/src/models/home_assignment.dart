// To parse this JSON data, do
//
//     final homeAssignmentResponse = homeAssignmentResponseFromJson(jsonString);

import 'dart:convert';

import 'package:home_assignments/src/models/home_assignment_metadata.dart';

HomeAssignmentResponse homeAssignmentResponseFromJson(String str) =>
    HomeAssignmentResponse.fromJson(json.decode(str) as Map<String, dynamic>);

String homeAssignmentResponseToJson(HomeAssignmentResponse data) =>
    json.encode(data.toJson());

class HomeAssignmentResponse {
  HomeAssignmentResponse({
    required this.metadata,
    required this.data,
    required this.err,
    required this.message,
  });

  factory HomeAssignmentResponse.fromJson(Map<String, dynamic> json) =>
      HomeAssignmentResponse(
        metadata: HomeAssignmentMetadata.fromJson(
          json['metadata'] as Map<String, dynamic>,
        ),
        data: List<HomeAssignment>.from(
          (json['data'] as List<dynamic>).map(
            (x) => HomeAssignment.fromJson(x as Map<String, dynamic>),
          ),
        ),
        err: json['err'] as bool,
        message: json['message'] as String,
      );

  final List<HomeAssignment> data;
  final bool err;
  final String message;
  final HomeAssignmentMetadata metadata;

  Map<String, dynamic> toJson() => {
    'metadata': metadata.toJson(),
    'data': List<dynamic>.from(data.map((x) => x.toJson())),
    'err': err,
    'message': message,
  };
}

class HomeAssignment {
  HomeAssignment({
    required this.id,
    required this.section,
    required this.standard,
    required this.numberOfStudents,
    required this.homeWorkDate,
    required this.subject,
    required this.work,
    required this.submissionDate,
    required this.images,
    required this.isActive,
  });

  factory HomeAssignment.fromJson(Map<String, dynamic> json) => HomeAssignment(
    id: json['Id'] as int? ?? 0,
    section: json['Section'] as String,
    standard: json['Standard'] as String,
    numberOfStudents: json['NumberOfStudents'] as int,
    homeWorkDate: json['HomeWorkDate'] as String,
    subject: json['Subject'] as String,
    work: json['Work'] as String,
    submissionDate: json['SubmissionDate'] as String,
    images: List<String>.from((json['Images'] as List<dynamic>).map((x) => x)),
    isActive: json['IsActive'] as bool? ?? true,
  );

  final String homeWorkDate;
  final int id;
  final List<String> images;
  final bool isActive;
  final int numberOfStudents;
  final String section;
  final String standard;
  final String subject;
  final String submissionDate;
  final String work;

  Map<String, dynamic> toJson() => {
    'Id': id,
    'Section': section,
    'Standard': standard,
    'NumberOfStudents': numberOfStudents,
    'HomeWorkDate': homeWorkDate,
    'Subject': subject,
    'Work': work,
    'SubmissionDate': submissionDate,
    'Images': List<dynamic>.from(images.map((x) => x)),
    'IsActive': isActive,
  };
}

DocumentImagesResponse documentImagesResponseFromJson(String str) =>
    DocumentImagesResponse.fromJson(json.decode(str) as Map<String, dynamic>);

String documentImagesResponseToJson(DocumentImagesResponse data) =>
    json.encode(data.toJson());

class DocumentImagesResponse {
  DocumentImagesResponse({
    required this.err,
    required this.message,
    required this.images,
  });

  factory DocumentImagesResponse.fromJson(Map<String, dynamic> json) =>
      DocumentImagesResponse(
        err: json['err'] as bool,
        message: json['message'] as String,
        images: List<HomeAssignmentImage>.from(
          (json['Images'] as List<dynamic>).map(
            (x) => HomeAssignmentImage.fromJson(x as Map<String, dynamic>),
          ),
        ),
      );

  final bool err;
  final List<HomeAssignmentImage> images;
  final String message;

  Map<String, dynamic> toJson() => {
    'err': err,
    'message': message,
    'Images': List<dynamic>.from(images.map((x) => x.toJson())),
  };
}

class HomeAssignmentImage {
  HomeAssignmentImage({required this.documentId, required this.imageUrl});

  factory HomeAssignmentImage.fromJson(Map<String, dynamic> json) =>
      HomeAssignmentImage(
        documentId: json['DocumentId'] as String,
        imageUrl: json['ImageUrl'] as String,
      );

  final String documentId;
  final String imageUrl;

  Map<String, dynamic> toJson() => {
    'DocumentId': documentId,
    'ImageUrl': imageUrl,
  };
}
