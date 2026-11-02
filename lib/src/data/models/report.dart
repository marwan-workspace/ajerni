class Report {
  final String id;
  final String listingTitleEn;
  final String listingTitleAr;
  final String reporterName;
  final String reasonEn;
  final String reasonAr;
  final bool resolved;

  const Report({
    required this.id,
    required this.listingTitleEn,
    required this.listingTitleAr,
    required this.reporterName,
    required this.reasonEn,
    required this.reasonAr,
    this.resolved = false,
  });

  String listingTitle(bool isAr) => isAr ? listingTitleAr : listingTitleEn;
  String reason(bool isAr) => isAr ? reasonAr : reasonEn;

  Report copyWith({bool? resolved}) => Report(
        id: id,
        listingTitleEn: listingTitleEn,
        listingTitleAr: listingTitleAr,
        reporterName: reporterName,
        reasonEn: reasonEn,
        reasonAr: reasonAr,
        resolved: resolved ?? this.resolved,
      );
}
