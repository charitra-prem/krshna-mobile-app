// OAuth token models for different services

class GmailTokens {
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;
  final String scope;
  final String userEmail;
  final String userName;

  GmailTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
    required this.scope,
    required this.userEmail,
    required this.userName,
  });

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'refresh_token': refreshToken,
      'token_type': tokenType,
      'expires_in': expiresIn,
      'scope': scope,
      'user_email': userEmail,
      'user_name': userName,
    };
  }

  factory GmailTokens.fromJson(Map<String, dynamic> json) {
    return GmailTokens(
      accessToken: json['access_token'] ?? '',
      refreshToken: json['refresh_token'] ?? '',
      tokenType: json['token_type'] ?? 'Bearer',
      expiresIn: json['expires_in'] ?? 3600,
      scope: json['scope'] ?? '',
      userEmail: json['user_email'] ?? '',
      userName: json['user_name'] ?? '',
    );
  }
}

class SlackTokens {
  final String accessToken;
  final String tokenType;
  final String scope;
  final String userId;
  final String teamId;
  final String teamName;

  SlackTokens({
    required this.accessToken,
    required this.tokenType,
    required this.scope,
    required this.userId,
    required this.teamId,
    required this.teamName,
  });

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'token_type': tokenType,
      'scope': scope,
      'user_id': userId,
      'team_id': teamId,
      'team_name': teamName,
    };
  }

  factory SlackTokens.fromJson(Map<String, dynamic> json) {
    return SlackTokens(
      accessToken: json['access_token'] ?? '',
      tokenType: json['token_type'] ?? 'bearer',
      scope: json['scope'] ?? '',
      userId: json['user_id'] ?? '',
      teamId: json['team_id'] ?? '',
      teamName: json['team_name'] ?? '',
    );
  }
}

// Exception classes for OAuth flows
class SlackOAuthPendingException implements Exception {
  final String message;
  SlackOAuthPendingException(this.message);
  
  @override
  String toString() => message;
}

class GmailOAuthException implements Exception {
  final String message;
  GmailOAuthException(this.message);
  
  @override
  String toString() => message;
}
