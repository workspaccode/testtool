import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../../../services/ai/ai_models.dart';
import '../../../../theme/app_tokens.dart';
import '../../../../theme/typography.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space2),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) _avatar(context, isUser),
          const SizedBox(width: AppTokens.space2),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.all(AppTokens.space3),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.accent(context).withValues(alpha: 0.15)
                    : AppColors.surface(context),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(AppTokens.radiusXl),
                  topRight: const Radius.circular(AppTokens.radiusXl),
                  bottomLeft: Radius.circular(
                    isUser ? AppTokens.radiusXl : AppTokens.radiusSm,
                  ),
                  bottomRight: Radius.circular(
                    isUser ? AppTokens.radiusSm : AppTokens.radiusXl,
                  ),
                ),
                border: Border.all(
                  color: isUser
                      ? AppColors.accent(
                          context,
                        ).withValues(alpha: AppTokens.severityBorderAlpha)
                      : AppColors.hairline(context),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isUser)
                    Text(
                      message.content,
                      style: SecureappsTypography.bodyMd(
                        color: AppColors.textPrimary(context),
                      ),
                    )
                  else
                    MarkdownBody(
                      data: message.content,
                      selectable: true,
                      styleSheet:
                          MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: SecureappsTypography.bodyMd(
                              color: AppColors.textPrimary(context),
                            ),
                            code:
                                SecureappsTypography.codeSm(
                                  color: AppColors.codeText(context),
                                ).copyWith(
                                  backgroundColor: AppColors.codeBg(context),
                                ),
                          ),
                    ),
                  if (message.timestamp != null) ...[
                    const SizedBox(height: AppTokens.space1),
                    Text(
                      _formatTime(message.timestamp!),
                      style: SecureappsTypography.labelSm(
                        color: AppColors.textTertiary(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isUser) const SizedBox(width: AppTokens.space2),
          if (isUser) _avatar(context, isUser),
        ],
      ),
    );
  }

  Widget _avatar(BuildContext context, bool isUser) {
    return CircleAvatar(
      radius: 14,
      backgroundColor: isUser
          ? AppColors.accent(context)
          : AppColors.surfaceAlt(context),
      child: Icon(
        isUser ? Icons.person : Icons.auto_awesome,
        size: 16,
        color: isUser
            ? AppColors.onAccent(context)
            : AppColors.textSecondary(context),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
