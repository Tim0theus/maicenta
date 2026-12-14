import 'package:flutter/foundation.dart';

import '../workspace/web_links.dart';

/// Video meeting services whose join links an event can carry.
enum MeetingService { teams, zoom, googleMeet, webex, goTo }

/// The link that joins an online meeting.
@immutable
class MeetingLink {
  const MeetingLink(this.service, this.url);

  final MeetingService service;
  final String url;

  @override
  bool operator ==(Object other) =>
      other is MeetingLink && other.service == service && other.url == url;

  @override
  int get hashCode => Object.hash(service, url);

  @override
  String toString() => 'MeetingLink($service, $url)';
}

/// The join link of an online meeting in an event's [location] or
/// [description], or null for an event without one.
///
/// The location wins over the description, and within a text the first
/// join link wins: invitations put it first ("Teilnehmen: …") and list
/// help and organizer links further down.
MeetingLink? findMeetingLink({String? location, String? description}) {
  for (final text in [location, description]) {
    if (text == null || text.isEmpty) continue;
    for (final link in findWebLinks(text)) {
      final service = meetingServiceOf(link.url);
      if (service != null) return MeetingLink(service, link.url);
    }
  }
  return null;
}

/// The service whose meeting [url] joins, or null when [url] is no join
/// link, such as a help or meeting options page.
MeetingService? meetingServiceOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return null;
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();
  bool isOrUnder(String domain) => host == domain || host.endsWith('.$domain');

  if ((host == 'teams.microsoft.com' || host == 'teams.live.com') &&
      (path.startsWith('/l/meetup-join/') || path.startsWith('/meet/'))) {
    return MeetingService.teams;
  }
  if ((isOrUnder('zoom.us') || isOrUnder('zoomgov.com')) &&
      RegExp(r'^/(j|w|my|s)/').hasMatch(path)) {
    return MeetingService.zoom;
  }
  if (host == 'meet.google.com' &&
      RegExp(r'^/[a-z]{3}-[a-z]{4}-[a-z]{3}$').hasMatch(path)) {
    return MeetingService.googleMeet;
  }
  if (isOrUnder('webex.com') &&
      (path.startsWith('/meet/') ||
          path.contains('/j.php') ||
          path.startsWith('/wbxmjs/joinservice/'))) {
    return MeetingService.webex;
  }
  if ((host == 'meet.goto.com' && path.length > 1) ||
      (isOrUnder('gotomeeting.com') && path.startsWith('/join/'))) {
    return MeetingService.goTo;
  }
  return null;
}
