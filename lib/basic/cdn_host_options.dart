class CdnHostOptions {
  const CdnHostOptions({
    required this.hosts,
    required this.apiHost,
    required this.imageHost,
  });

  final List<String> hosts;
  final String apiHost;
  final String imageHost;

  factory CdnHostOptions.fromJson(Map<String, dynamic> json) {
    final hosts = json['hosts'];
    final apiHost = json['api_host'];
    final imageHost = json['img_host'];
    if (hosts is! List ||
        hosts.any((host) => host is! String) ||
        apiHost is! String ||
        imageHost is! String) {
      throw const FormatException('Invalid CDN host options');
    }
    return CdnHostOptions(
      hosts: List<String>.unmodifiable(hosts.cast<String>()),
      apiHost: apiHost,
      imageHost: imageHost,
    );
  }
}
