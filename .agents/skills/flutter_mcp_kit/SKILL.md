---
name: flutter_mcp_kit
description: OpenCode skill for delegating security analysis and code fixes via Flutter MCP Kit and SecureApps MCP server.
---

# Flutter MCP Kit & OpenCode Subagent Skill

This skill provides instructions for OpenCode subagents to delegate security analysis, run scans, query vulnerabilities, and generate patches using `flutter_mcp_kit` and `secureapps_mcp`.

---

## 1. Triggering MCP Scans

Subagents can execute security scans on target directories or APK files via `bin/mcp_server.dart`:

```bash
dart run bin/mcp_server.dart
```

Tool call example:
```json
{
  "jsonrpc": "2.0",
  "method": "tools/call",
  "params": {
    "name": "run_scan",
    "arguments": {
      "target": "."
    }
  },
  "id": 1
}
```

---

## 2. Generating Automated Fixes

To request automated code fix advice for any finding:

```json
{
  "jsonrpc": "2.0",
  "method": "tools/call",
  "params": {
    "name": "suggest_fix",
    "arguments": {
      "ruleId": "VBY-SEC-013"
    }
  },
  "id": 2
}
```

---

## 3. Subagent Memory Rules

- Read `.agents/memory.md` prior to executing tasks.
- Log new rules or architectural modifications into `.agents/memory.md`.
