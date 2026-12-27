# Test fixtures

- `milk-tea.png` and `flowers.webp` are small synthetic photos generated for this repository (flat gouache-like shapes, not third-party imagery). They exercise PNG/WebP uploads and the photo palette sampler.
- `ai-cover.png` is a 512 px render of the repository's own `web/assets/demo-cat.svg`, returned by the mock Images Edits server in `tests/e2e.mjs`.

The oversize and malformed-file cases are created in memory/temp files by the e2e script, so no large fixture is committed.

