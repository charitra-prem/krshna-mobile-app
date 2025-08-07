import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class ServerStatus extends StatelessWidget {
  final Map<String, bool> serverConnections;
  final Function(String) onReconnect;

  const ServerStatus({
    super.key,
    required this.serverConnections,
    required this.onReconnect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_outlined,
                color: Colors.grey.shade600,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'MCP Servers',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...serverConnections.entries.map((entry) {
            return ServerStatusItem(
              name: entry.key,
              isConnected: entry.value,
              onReconnect: () => onReconnect(entry.key),
            );
          }).toList(),
        ],
      ),
    );
  }
}

class ServerStatusItem extends StatelessWidget {
  final String name;
  final bool isConnected;
  final VoidCallback onReconnect;

  const ServerStatusItem({
    super.key,
    required this.name,
    required this.isConnected,
    required this.onReconnect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isConnected ? Colors.green : Colors.red,
            ),
          )
              .animate(target: isConnected ? 0 : 1)
              .scale(begin: const Offset(1, 1), end: const Offset(1.2, 1.2))
              .then()
              .scale(begin: const Offset(1.2, 1.2), end: const Offset(1, 1)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Text(
            isConnected ? 'Connected' : 'Disconnected',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: isConnected ? Colors.green.shade600 : Colors.red.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (!isConnected) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onReconnect,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Retry',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).primaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
