class LinkUtils {
  static final RegExp _urlRegExp = RegExp(
    r'(https?:\/\/[^\s]+)',
    caseSensitive: false,
  );

  static List<String> extractUrls(String input) {
    return _urlRegExp
        .allMatches(input)
        .map((match) => match.group(0))
        .whereType<String>()
        .toList(growable: false);
  }
}
