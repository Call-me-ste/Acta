import 'dart:convert';
import 'dart:io';

const actaReleaseApi =
    'https://api.github.com/repos/Call-me-ste/Acta/releases/latest';
const actaReleasePage = 'https://github.com/Call-me-ste/Acta/releases/tag/';

class GitHubUpdate {
  const GitHubUpdate._(this.version, this.build, this.tag, this.size,
      this.sha256, this.publishedAt, this.notes);

  final String version;
  final int build;
  final String tag;
  final int size;
  final String sha256;
  final DateTime? publishedAt;
  final List<String> notes;
  Uri get page => Uri.parse('$actaReleasePage$tag');

  static GitHubUpdate? fromJson(Object? json, {int installedBuild = 0}) {
    if (json is! Map<String, dynamic> ||
        json['draft'] != false ||
        json['prerelease'] != false) {
      return null;
    }
    final tag = json['tag_name'];
    if (tag is! String) return null;
    final match =
        RegExp(r'^v(\d{1,4}\.\d{1,4}\.\d{1,4})-build\.([1-9]\d{0,9})$')
            .firstMatch(tag);
    if (match == null || match.end != tag.length) return null;
    final build = int.parse(match.group(2)!);
    if (build <= installedBuild || build > 2100000000) return null;
    final asset = 'acta-$tag-android-arm64.apk';
    final assets = json['assets'];
    if (assets is! List) return null;
    for (final item in assets.whereType<Map<String, dynamic>>()) {
      final size = item['size'];
      final digest = item['digest'];
      if (item['name'] != asset ||
          item['state'] != 'uploaded' ||
          size is! int ||
          size <= 0 ||
          size >= 250 * 1024 * 1024 ||
          digest is! String ||
          digest.length != 71 ||
          !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest) ||
          item['browser_download_url'] !=
              'https://github.com/Call-me-ste/Acta/releases/download/$tag/$asset') {
        continue;
      }
      final date = json['published_at'];
      return GitHubUpdate._(
          match.group(1)!,
          build,
          tag,
          size,
          digest.substring(7),
          date is String ? DateTime.tryParse(date) : null,
          releaseHighlights(json['body']));
    }
    return null;
  }
}

/// In-app highlights are plain text from the first contiguous Markdown list.
List<String> releaseHighlights(Object? body) {
  if (body is! String) return const [];
  final bullets = <String>[];
  final bullet = RegExp(r'^\s*[-*+]\s+(.+)$');
  final link = RegExp(r'!?\[([^\]]*)\]\([^)]*\)');
  for (final line in const LineSplitter().convert(body)) {
    final value = bullet.firstMatch(line)?.group(1);
    if (value == null) {
      if (bullets.isNotEmpty && line.trim().isNotEmpty) break;
      continue;
    }
    final plain = value
        .replaceAllMapped(link, (m) => m.group(1)!)
        .replaceAll(RegExp(r'[*_`]'), '')
        .trim();
    if (plain.isNotEmpty) {
      final chars = plain.runes.take(361).toList();
      bullets.add(chars.length <= 360
          ? plain
          : '${String.fromCharCodes(chars.take(360))}…');
    }
    if (bullets.length == 6) break;
  }
  return List.unmodifiable(bullets);
}

Future<GitHubUpdate?> fetchGitHubUpdate() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  Future<GitHubUpdate?> fetch() async {
    final request = await client.getUrl(Uri.parse(actaReleaseApi));
    request.followRedirects = false;
    request.headers.set('Accept', 'application/vnd.github+json');
    final response = await request.close();
    if (response.statusCode == HttpStatus.notFound) {
      throw const GitHubReleaseNotFound();
    }
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('GitHub HTTP ${response.statusCode}');
    }
    const maxBytes = 256 * 1024;
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('Risposta GitHub troppo grande');
      }
      bytes.addAll(chunk);
    }
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, dynamic> ||
        json['tag_name'] is! String ||
        json['assets'] is! List) {
      throw const FormatException('Risposta GitHub incompleta');
    }
    return GitHubUpdate.fromJson(json);
  }

  try {
    return await fetch().timeout(const Duration(seconds: 7));
  } finally {
    client.close(force: true);
  }
}

class GitHubReleaseNotFound implements Exception {
  const GitHubReleaseNotFound();
}
