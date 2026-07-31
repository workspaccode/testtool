import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/colors.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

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
        color: SecureappsColors.darkCodeBg,
        borderRadius: BorderRadius.circular(SecureappsTokens.radiusMd),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || language != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: SecureappsTokens.space3,
                vertical: SecureappsTokens.space2,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(SecureappsTokens.radiusMd - 1),
                ),
              ),
              child: Row(
                children: [
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        style: SecureappsTypography.codeSm(color: SecureappsColors.darkCodeText),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (language != null)
                    Text(
                      language!.toUpperCase(),
                      style: SecureappsTypography.labelSm(color: SecureappsColors.slate400),
                    ),
                  const SizedBox(width: SecureappsTokens.space2),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied code to clipboard')),
                      );
                    },
                    child: const Icon(Icons.copy, size: 14, color: SecureappsColors.slate400),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(SecureappsTokens.space3),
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
                          style: SecureappsTypography.codeSm(color: SecureappsColors.slate600),
                        ),
                      ),
                      Text(
                        lines[i],
                        style: SecureappsTypography.codeMd(color: SecureappsColors.darkCodeText),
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
