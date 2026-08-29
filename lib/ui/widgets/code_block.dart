import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Code / evidence viewer with optional title bar, language label, copy
/// button, line numbers, and horizontal scroll. Theme-aware: GitHub-dark in
/// dark mode, GitHub-light in light mode.
class CodeBlock extends StatelessWidget {
  const CodeBlock({
    super.key,
    required this.code,
    this.language,
    this.title,
    this.startLineNumber,
  });

  final String code;
  final String? language;
  final String? title;
  final int? startLineNumber;

  @override
  Widget build(BuildContext context) {
    final lines = code.split('\n');
    final start = startLineNumber ?? 1;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.codeBg(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairlineStrong(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || language != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space3,
                vertical: AppTokens.space2,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTokens.radiusLg - 1),
                ),
                border: Border(
                  bottom: BorderSide(color: AppColors.hairline(context)),
                ),
              ),
              child: Row(
                children: [
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        style: SecureappsTypography.codeSm(
                          color: AppColors.textSecondary(context),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (language != null)
                    Text(
                      language!.toUpperCase(),
                      style: SecureappsTypography.labelSm(
                        color: AppColors.textTertiary(context),
                      ),
                    ),
                  const SizedBox(width: AppTokens.space2),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied code to clipboard'),
                        ),
                      );
                    },
                    child: Icon(
                      Icons.copy,
                      size: 14,
                      color: AppColors.textTertiary(context),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppTokens.space3),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(lines.length, (i) {
                  final lineNum = start + i;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 36,
                        child: Text(
                          '$lineNum',
                          style: SecureappsTypography.codeSm(
                            color: AppColors.textTertiary(context),
                          ),
                        ),
                      ),
                      Text(
                        lines[i],
                        style: SecureappsTypography.codeMd(
                          color: AppColors.codeText(context),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
