import 'package:equatable/equatable.dart';

/// Represents a single tool execution step within a conversational turn.
class ToolTask extends Equatable {
  final String id;
  final String name;
  final String label;
  final String status; // 'running', 'done', 'error'
  final String? result;

  const ToolTask({
    required this.id,
    required this.name,
    required this.label,
    required this.status,
    this.result,
  });

  ToolTask copyWith({
    String? id,
    String? name,
    String? label,
    String? status,
    String? result,
  }) {
    return ToolTask(
      id: id ?? this.id,
      name: name ?? this.name,
      label: label ?? this.label,
      status: status ?? this.status,
      result: result ?? this.result,
    );
  }

  @override
  List<Object?> get props => [id, name, label, status, result];
}

/// Represents a single chat message inside LocaLLM conversation history.
class ChatMessage extends Equatable {
  final String id;
  final String role; // 'user', 'assistant'
  final String content;
  final String? reasoning; // Captured from <think> tags or gateway reasoning_content
  final List<ToolTask> toolQueue; // Live tool execution state
  final bool isStreaming;
  final String? engineLabel; // e.g. 'Vercel AI Gateway', 'On-Device GGUF', 'Offline SQLite'

  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.reasoning,
    this.toolQueue = const [],
    this.isStreaming = false,
    this.engineLabel,
  });

  ChatMessage copyWith({
    String? id,
    String? role,
    String? content,
    String? reasoning,
    List<ToolTask>? toolQueue,
    bool? isStreaming,
    String? engineLabel,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      reasoning: reasoning ?? this.reasoning,
      toolQueue: toolQueue ?? this.toolQueue,
      isStreaming: isStreaming ?? this.isStreaming,
      engineLabel: engineLabel ?? this.engineLabel,
    );
  }

  @override
  List<Object?> get props => [
        id,
        role,
        content,
        reasoning,
        toolQueue,
        isStreaming,
        engineLabel,
      ];
}
