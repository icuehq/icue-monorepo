import 'dart:convert';

import 'package:flutter/foundation.dart';

HomeAssignmentMetadata homeAssignmentMetadataFromJson(String str) =>
    HomeAssignmentMetadata.fromJson(json.decode(str) as Map<String, dynamic>);
String homeAssignmentMetadataToJson(HomeAssignmentMetadata data) =>
    json.encode(data.toJson());

@immutable
class HomeAssignmentMetadata {
  const HomeAssignmentMetadata({
    required this.total,
    required this.page,
    required this.pagesize,
  });

  factory HomeAssignmentMetadata.fromJson(Map<String, dynamic> json) {
    return HomeAssignmentMetadata(
      total: json['total'] as int? ?? 0,
      page: json['page'] as int? ?? 1,
      pagesize: json['pagesize'] as int? ?? 10,
    );
  }

  final int page;

  final int pagesize;

  final int total;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is HomeAssignmentMetadata &&
        other.total == total &&
        other.page == page &&
        other.pagesize == pagesize;
  }

  @override
  int get hashCode => total.hashCode ^ page.hashCode ^ pagesize.hashCode;

  @override
  String toString() =>
      'HomeAssignmentMetadata(total: $total, page: $page, pagesize: $pagesize)';

  Map<String, dynamic> toJson() => {
    'total': total,
    'page': page,
    'pagesize': pagesize,
  };

  HomeAssignmentMetadata copyWith({int? total, int? page, int? pagesize}) {
    return HomeAssignmentMetadata(
      total: total ?? this.total,
      page: page ?? this.page,
      pagesize: pagesize ?? this.pagesize,
    );
  }
}
