import '../../domain/models/scan_result.dart';
import '../../domain/models/vulnerability.dart';

class HtmlExporter {
  static String export(ScanResult r) {
    final buf = StringBuffer();
    buf.writeln('<!doctype html>');
    buf.writeln('<html lang="en"><head>');
    buf.writeln('<meta charset="utf-8">');
    buf.writeln('<title>Secureapps report ${_e(r.runId)}</title>');
    buf.writeln('<meta charset="UTF-8">');
    buf.writeln(_css);
    buf.writeln('</head><body>');
    buf.writeln('<header><h1>Secureapps report</h1>');
    buf.writeln('<p class="meta">Run <code>${_e(r.runId)}</code> · ${_e(r.startedAt.toIso8601String())} → ${_e(r.finishedAt.toIso8601String())} · ${r.findings.length} findings</p>');
    buf.writeln('</header>');

    buf.writeln('<section class="summary"><div class="grid">');
    buf.writeln(_sevCard('critical', r.counts.critical));
    buf.writeln(_sevCard('high', r.counts.high));
    buf.writeln(_sevCard('medium', r.counts.medium));
    buf.writeln(_sevCard('low', r.counts.low));
    buf.writeln(_sevCard('info', r.counts.info));
    buf.writeln('</div></section>');

    buf.writeln('<section class="outcomes"><h2>Scanner outcomes</h2><table><thead><tr>');
    buf.writeln('<th>Scanner</th><th>Status</th><th>Duration</th><th>Findings</th><th>Notes</th>');
    buf.writeln('</tr></thead><tbody>');
    for (final o in r.outcomes) {
      buf.writeln('<tr>');
      buf.writeln('<td><code>${_e(o.scannerName)}</code></td>');
      buf.writeln('<td><span class="status status-${o.status.name}">${o.status.name}</span></td>');
      buf.writeln('<td>${o.duration.inMilliseconds} ms</td>');
      buf.writeln('<td>${o.findingsCount}</td>');
      buf.writeln('<td>${_e(o.errorMessage ?? "")}</td>');
      buf.writeln('</tr>');
    }
    buf.writeln('</tbody></table></section>');

    final sorted = [...r.findings]..sort((a, b) => b.severity.score.compareTo(a.severity.score));
    buf.writeln('<section class="findings"><h2>Findings</h2>');
    for (final f in sorted) {
      buf.writeln(_findingBlock(f));
    }
    buf.writeln('</section>');

    buf.writeln('</body></html>');
    return buf.toString();
  }

  static String _findingBlock(Vulnerability f) {
    final buf = StringBuffer();
    buf.writeln('<article class="finding sev-${f.severity.name}">');
    buf.writeln('<header><span class="badge sev-${f.severity.name}">${f.severity.name.toUpperCase()}</span>');
    buf.writeln('<code>${_e(f.ruleId)}</code>');
    if (f.cvssScore != null) buf.writeln('<span class="cvss">CVSS ${f.cvssScore!.toStringAsFixed(1)}</span>');
    buf.writeln('<h3>${_e(f.title)}</h3></header>');
    if (f.affectedPackage != null) {
      buf.writeln('<p class="pkg"><strong>Package:</strong> <code>${_e(f.affectedPackage!)}@${_e(f.affectedVersion ?? "?")}</code>');
      if (f.fixedVersion != null) buf.writeln(' → <code class="fixed">${_e(f.fixedVersion!)}</code>');
      buf.writeln('</p>');
    }
    if (f.location != null) {
      buf.writeln('<p class="loc"><strong>Location:</strong> <code>${_e(f.location!.filePath)}:${f.location!.startLine ?? "?"}</code></p>');
    }
    buf.writeln('<p>${_e(f.description)}</p>');
    if (f.evidence?.snippet != null) {
      buf.writeln('<pre><code>${_e(f.evidence!.snippet!)}</code></pre>');
    }
    if (f.remediation != null) {
      buf.writeln('<p class="remediation"><strong>Fix:</strong> ${_e(f.remediation!)}</p>');
    }
    if (f.references.isNotEmpty) {
      buf.writeln('<ul class="refs">');
      for (final r in f.references) {
        buf.writeln('<li><a href="${_e(r)}" target="_blank" rel="noopener">${_e(r)}</a></li>');
      }
      buf.writeln('</ul>');
    }
    buf.writeln('</article>');
    return buf.toString();
  }

  static String _sevCard(String name, int count) =>
      '<div class="card sev-$name"><div class="count">$count</div><div class="label">${name.toUpperCase()}</div></div>';

  static String _e(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static const _css = '''
<style>
  :root {
    --bg: #0e1116; --fg: #e6edf3; --muted: #8b949e;
    --card: #161b22; --border: #30363d;
    --critical: #b00020; --high: #e65100; --medium: #f9a825;
    --low: #1976d2; --info: #616161;
  }
  * { box-sizing: border-box; }
  body { font-family: -apple-system, "Segoe UI", sans-serif; background: var(--bg); color: var(--fg); margin: 0; padding: 0 32px 64px; }
  header { padding: 32px 0 16px; }
  h1 { margin: 0 0 6px; }
  .meta { color: var(--muted); margin: 0; font-size: 14px; }
  h2 { margin-top: 32px; border-bottom: 1px solid var(--border); padding-bottom: 6px; }
  .grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 12px; margin: 16px 0; }
  .card { padding: 20px; border-radius: 10px; background: var(--card); border-left: 4px solid; text-align: center; }
  .card.sev-critical { border-color: var(--critical); }
  .card.sev-high { border-color: var(--high); }
  .card.sev-medium { border-color: var(--medium); }
  .card.sev-low { border-color: var(--low); }
  .card.sev-info { border-color: var(--info); }
  .card .count { font-size: 32px; font-weight: 700; }
  .card .label { color: var(--muted); font-size: 12px; letter-spacing: 1px; margin-top: 4px; }
  table { width: 100%; border-collapse: collapse; }
  th, td { padding: 8px 12px; text-align: left; border-bottom: 1px solid var(--border); font-size: 13px; }
  th { color: var(--muted); font-weight: 600; }
  .status { padding: 2px 8px; border-radius: 999px; font-size: 11px; }
  .status-success { background: rgba(46,160,67,.2); color: #56d364; }
  .status-failed  { background: rgba(248,81,73,.2); color: #ff7b72; }
  .status-skipped { background: rgba(187,128,9,.2); color: #d29922; }
  .status-partial { background: rgba(187,128,9,.2); color: #d29922; }
  .finding { background: var(--card); border-radius: 10px; padding: 16px 20px; margin: 12px 0; border-left: 4px solid; }
  .finding.sev-critical { border-color: var(--critical); }
  .finding.sev-high { border-color: var(--high); }
  .finding.sev-medium { border-color: var(--medium); }
  .finding.sev-low { border-color: var(--low); }
  .finding.sev-info { border-color: var(--info); }
  .finding header { padding: 0; margin-bottom: 4px; display: flex; gap: 10px; flex-wrap: wrap; align-items: center; }
  .finding h3 { width: 100%; margin: 6px 0 4px; font-size: 16px; }
  .badge { padding: 2px 8px; border-radius: 999px; font-size: 11px; font-weight: 700; }
  .badge.sev-critical { background: rgba(176,0,32,.2); color: #ff8a90; }
  .badge.sev-high { background: rgba(230,81,0,.2); color: #ffae66; }
  .badge.sev-medium { background: rgba(249,168,37,.2); color: #ffd66b; }
  .badge.sev-low { background: rgba(25,118,210,.2); color: #79b8ff; }
  .badge.sev-info { background: rgba(97,97,97,.2); color: #c9d1d9; }
  .cvss { color: var(--muted); font-size: 12px; }
  .pkg, .loc { font-size: 13px; color: var(--muted); margin: 6px 0; }
  .fixed { color: #56d364; }
  pre { background: #0a0d12; padding: 10px; border-radius: 6px; overflow-x: auto; font-size: 12px; }
  code { font-family: "JetBrains Mono", "Consolas", monospace; }
  .remediation { background: rgba(46,160,67,.08); border-left: 3px solid #56d364; padding: 8px 12px; border-radius: 4px; }
  ul.refs { font-size: 12px; }
  ul.refs a { color: #79b8ff; }
</style>''';
}
