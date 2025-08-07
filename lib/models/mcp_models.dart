import 'package:json_annotation/json_annotation.dart';

part 'mcp_models.g.dart';

@JsonSerializable()
class McpRequest {
  final String jsonrpc;
  final String method;
  final Map<String, dynamic>? params;
  final String? id;

  McpRequest({
    this.jsonrpc = '2.0',
    required this.method,
    this.params,
    this.id,
  });

  factory McpRequest.fromJson(Map<String, dynamic> json) =>
      _$McpRequestFromJson(json);
  Map<String, dynamic> toJson() => _$McpRequestToJson(this);
}

@JsonSerializable()
class McpResponse {
  final String jsonrpc;
  final String? id;
  final Map<String, dynamic>? result;
  final McpError? error;

  McpResponse({
    this.jsonrpc = '2.0',
    this.id,
    this.result,
    this.error,
  });

  factory McpResponse.fromJson(Map<String, dynamic> json) =>
      _$McpResponseFromJson(json);
  Map<String, dynamic> toJson() => _$McpResponseToJson(this);
}

@JsonSerializable()
class McpError {
  final int code;
  final String message;
  final dynamic data;

  McpError({
    required this.code,
    required this.message,
    this.data,
  });

  factory McpError.fromJson(Map<String, dynamic> json) =>
      _$McpErrorFromJson(json);
  Map<String, dynamic> toJson() => _$McpErrorToJson(this);
}

@JsonSerializable()
class McpTool {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;

  McpTool({
    required this.name,
    required this.description,
    required this.inputSchema,
  });

  factory McpTool.fromJson(Map<String, dynamic> json) =>
      _$McpToolFromJson(json);
  Map<String, dynamic> toJson() => _$McpToolToJson(this);
}

@JsonSerializable()
class McpResource {
  final String uri;
  final String name;
  final String? description;
  final String? mimeType;

  McpResource({
    required this.uri,
    required this.name,
    this.description,
    this.mimeType,
  });

  factory McpResource.fromJson(Map<String, dynamic> json) =>
      _$McpResourceFromJson(json);
  Map<String, dynamic> toJson() => _$McpResourceToJson(this);
}
