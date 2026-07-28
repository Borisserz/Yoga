# KI: Code Graph / Навигация по коду — Yoga1

## Prefer before broad grep
1. **codebase-memory-mcp**: `search_graph` → `get_code_snippet` (project: `Yoga1`)
2. **code-review-graph**: impact / flows / architecture before sweeping `grep`/`glob`
3. Grep/glob only for configs, error strings, or when MCP returns thin results

## Project
- **Name:** Yoga1
- **Primary app language:** English (UI strings / product copy)
- **Shared Firebase:** do not break sister apps — treat Auth/Firestore/Remote Config changes as multi-app surface

## Index notes
- code-review-graph: full rebuild + postprocess when stats look tiny (e.g. ~9 files)
- codebase-memory: re-index `moderate` + `persistence=true` if architecture/search smoke looks stale
- Do not force-commit `.codebase-memory/` artifacts or secrets
