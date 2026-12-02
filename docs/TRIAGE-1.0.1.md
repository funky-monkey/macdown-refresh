# Issue triage for 1.0.1

Source: the 528 open issues on [MacDownApp/macdown](https://github.com/MacDownApp/macdown/issues) (snapshot taken during the 1.0.1 work). Issues live in the upstream repository, so none were closed there; this file is the record.

## Resolved by this release

- **Apple Silicon / architecture (#1377)**: #1331, #1375, #1384
- **Xcode / clean build failures (#1377, #1385)**: #1051, #1072
- **Preview flashing / flicker (#1288)**: #1104, #1057
- **PDF margins, print and export (#1363, #1176)**: #374, #307, #817
- **Open Recent empty / blank (#1360)**: #1356, #1334
- **Mermaid (#1252, #1165)**: #1157, #1341, #1343
- **French localization (#1274)**: #1004
- **Shell utility install silently failing (fixed in this release)**: #990, #1326

These are expected to be resolved by the listed changes but were not individually re-tested against each report.

## Duplicate groups

- **Hang / beachball when saving or closing**: #263, #608, #609, #636
- **Mermaid not rendering / outdated**: #1157, #1341, #1343
- **Dollar sign breaks highlighting or rendering**: #489, #1359, #385
- **Reload file after external change**: #630, #1372
- **Project status / successor / rewrites**: #1335, #1357, #1389, #1390, #1383
- **Open folder / browse mode**: #1336, #1358
- **Strikethrough**: #611, #1324
- **Code block wrapping / font**: #1032, #1350

## Known issues (not fixed in 1.0.1)

- 95 issues labelled `bug`, 184 `enhancement`, 48 `upstream` (bugs in bundled libraries such as hoedown, peg-markdown-highlight, MathJax).
- Not triaged individually: the 2014-2019 backlog. Many predate macOS 11 and may no longer apply; reports are welcome with reproduction on macOS 26.
- Needs UI work in Interface Builder: scroll-sync-on-render option (upstream #1151).
- Swift conversion is planned for 1.1.0.
