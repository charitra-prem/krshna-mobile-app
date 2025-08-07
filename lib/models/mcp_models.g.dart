// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mcp_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

McpRequest _$McpRequestFromJson(Map<String, dynamic> json) => McpRequest(
  jsonrpc: json['jsonrpc'] as String? ?? '2.0',
  method: json['method'] as String,
  params: json['params'] as Map<String, dynamic>?,
  id: json['id'] as String?,
);

Map<String, dynamic> _$McpRequestToJson(McpRequest instance) =>
    <String, dynamic>{
      'jsonrpc': instance.jsonrpc,
      'method': instance.method,
      'params': instance.params,
      'id': instance.id,
    };

McpResponse _$McpResponseFromJson(Map<String, dynamic> json) => McpResponse(
  jsonrpc: json['jsonrpc'] as String? ?? '2.0',
  id: json['id'] as String?,
  result: json['result'] as Map<String, dynamic>?,
  error: json['error'] == null
      ? null
      : McpError.fromJson(json['error'] as Map<String, dynamic>),
);

Map<String, dynamic> _$McpResponseToJson(McpResponse instance) =>
    <String, dynamic>{
      'jsonrpc': instance.jsonrpc,
      'id': instance.id,
      'result': instance.result,
      'error': instance.error,
    };

McpError _$McpErrorFromJson(Map<String, dynamic> json) => McpError(
  code: (json['code'] as num).toInt(),
  message: json['message'] as String,
  data: json['data'],
);

Map<String, dynamic> _$McpErrorToJson(McpError instance) => <String, dynamic>{
  'code': instance.code,
  'message': instance.message,
  'data': instance.data,
};

McpTool _$McpToolFromJson(Map<String, dynamic> json) => McpTool(
  name: json['name'] as String,
  description: json['description'] as String,
  inputSchema: json['inputSchema'] as Map<String, dynamic>,
);

Map<String, dynamic> _$McpToolToJson(McpTool instance) => <String, dynamic>{
  'name': instance.name,
  'description': instance.description,
  'inputSchema': instance.inputSchema,
};

McpResource _$McpResourceFromJson(Map<String, dynamic> json) => McpResource(
  uri: json['uri'] as String,
  name: json['name'] as String,
  description: json['description'] as String?,
  mimeType: json['mimeType'] as String?,
);

Map<String, dynamic> _$McpResourceToJson(McpResource instance) =>
    <String, dynamic>{
      'uri': instance.uri,
      'name': instance.name,
      'description': instance.description,
      'mimeType': instance.mimeType,
    };
