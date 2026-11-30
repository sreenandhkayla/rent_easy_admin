class ReportsStrings {
  ReportsStrings._();

  static const String title = 'Reports & Complaints';
  static const String subtitle =
      'Customers blacklisted by shops in the RentEasy app';

  static const String statusAll = 'All';
  static const String statusPending = 'Pending';
  static const String statusUnderReview = 'Under review';
  static const String statusResolved = 'Resolved';
  static const String statusDismissed = 'Dismissed';

  static const String categoryAll = 'All categories';
  static const String categoryItemNotReturned = 'Item not returned';
  static const String categoryDamagedItem = 'Damaged item';
  static const String categoryPaymentDefault = 'Payment default';
  static const String categoryIdentityMismatch = 'Identity mismatch';
  static const String categoryAbusiveBehaviour = 'Abusive behaviour';
  static const String categoryOther = 'Other';

  static const String dateAny = 'Any date';
  static const String dateLast7Days = 'Last 7 days';
  static const String dateLast30Days = 'Last 30 days';
  static const String dateLast90Days = 'Last 90 days';

  static const String searchHint = 'Search report ID or shop name';

  static const String reportId = 'Report ID';
  static const String reportingShop = 'Reporting shop';
  static const String customer = 'Customer';
  static const String category = 'Category';
  static const String submitted = 'Submitted';
  static const String status = 'Status';
  static const String assignedAdmin = 'Assigned admin';
  static const String unassigned = 'Unassigned';
  static const String review = 'Review';
  static const String liftedByShop = 'Lifted by shop';
  static const String notAvailable = '—';

  static const String noReportsTitle = 'No reports yet';
  static const String noReportsMessage =
      'Reports appear here when a shop blacklists a customer in the RentEasy '
      'app.';
  static const String noMatchesTitle = 'No matching reports';
  static const String noMatchesMessage =
      'Try a different report ID or shop, or clear the filters.';
  static const String loadErrorTitle = "Couldn't load reports";

  static const String detailsSubtitle = 'Report details and review';
  static const String reportNotFound = 'Report not found';
  static const String reportAlreadyClosed =
      'This report was already closed by another admin. Refresh to see the '
      'decision.';
  static const String reportNotFoundMessage =
      'This report does not exist or is no longer available.';
  static const String backToReports = 'Back to Reports & Complaints';
  static const String claimNoticeLead =
      'Reports are claims submitted by a shop and are ';
  static const String claimNoticeEmphasis = 'not treated as confirmed facts';
  static const String claimNoticeTail = '. Customer phone numbers are masked.';
  static const String masked = 'Masked';
  static const String reportDetails = 'Details from the shop';
  static const String noDetails = 'The shop did not add any details.';
  static const String rental = 'Rental';
  static const String blacklistedBy = 'Blacklisted by';
  static const String roleOwner = 'Owner';
  static const String roleStaff = 'Staff';
  static const String blacklistStatus = 'Blacklist in the shop';
  static const String blacklistActive = 'Active';
  static const String liftedTitle = 'The shop has lifted this blacklist';
  static const String reviewTitle = 'Review';
  static const String assignTo = 'Assign to';
  static const String resolveWithDecision = 'Resolve with decision';
  static const String dismissReport = 'Dismiss report';
  static const String resolveReport = 'Resolve report';
  static const String resolveMessage =
      'Record the outcome of your review. The report is closed as resolved.';
  static const String dismissMessage =
      'Record why this report is dismissed. The report is closed as '
      'dismissed.';
  static const String decisionNotice =
      'A decision records your review outcome. It does not confirm the '
      'report as fact, and it does not change the blacklist in the shop.';
  static const String decisionLabel = 'Decision (required)';
  static const String decisionHint = 'Write a clear, factual note';
  static const String decisionRequired = 'Enter a decision to continue.';
  static const String closedResolvedNote =
      'This report is resolved. Its decision is recorded in the review '
      'history.';
  static const String closedDismissedNote =
      'This report is dismissed. Its reason is recorded in the review '
      'history.';
  static const String recordedDecision = 'Recorded decision.';
  static const String reviewHistory = 'Review history';
  static const String noHistory = 'No history recorded yet.';
  static const String eventSubmitted = 'Customer blacklisted';
  static const String eventLiftedByShop = 'Blacklist lifted by shop';
  static const String eventReviewStarted = 'Review started';
  static const String eventUnassigned = 'Assignment removed';
  static const String eventResolved = 'Resolved';
  static const String eventDismissed = 'Dismissed';
  static const String assignmentRemoved = 'Assignment removed.';
  static const String signedOut =
      'Your session has ended. Sign in again to review reports.';

  static String showingRange(int start, int end, int total) =>
      'Showing $start–$end of $total';
  static String resolveTitle(String reportCode) => 'Resolve $reportCode';
  static String dismissTitle(String reportCode) => 'Dismiss $reportCode';
  static String eventAssigned(String admin) => 'Assigned to $admin';
  static String actorNote(String actor, String note) => '$actor · $note';
  static String actorWithRole(String name, String role) => '$name ($role)';
  static String reportLine(String reportCode, String date) =>
      '$reportCode · Submitted $date';
  static String repeatIncident(int count) =>
      'Blacklist number $count for this customer at this shop.';
  static String liftedOn(String date) => 'Lifted on $date.';
  static String liftReason(String reason) => 'Shop note: $reason';
  static String decidedBy(String name, String date) =>
      'Decided by $name on $date.';
  static String reportAssigned(String admin) => 'Assigned to $admin.';
  static String reportResolved(String reportCode) => '$reportCode resolved.';
  static String reportDismissed(String reportCode) => '$reportCode dismissed.';
}
