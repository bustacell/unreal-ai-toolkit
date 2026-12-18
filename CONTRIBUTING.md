# Contributing

Thanks for looking. This is a small fan project; issues and pull requests are welcome.

- **Never include game content** (maps, textures, sounds, music, extracted packages) or rendered floor plans of stock
  maps. The repository ships code and documentation only.
- **Never include other people's names** or your own private paths. Enable the privacy hook once per clone:
  `git config core.hooksPath .githooks`, and add your private terms to `config.json` (`"privateTerms": [...]`).
- Keep Unreal code here; UT99, UT2003 and UT2004 code belong in their own toolkits.
- Describe how you tested: which maps, which Unreal version (patch 227, original 2xx, Unreal Gold or separate
  Return to Na Pali).
- `CLAUDE.md` lists the binary-format and editor traps that are already solved. Please read it before debugging.
- Keep `.agents/skills` (Codex) and `.claude/skills` (Claude Code) in sync.
