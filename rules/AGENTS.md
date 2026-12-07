# pstack for Antigravity

The `pstack` plugin is active in this environment.

- **Entry point:** Use `/poteto-mode` for rigorous playbook-driven engineering, or invoke any specialized skill directly (`/how`, `/why`, `/architect`, `/arena`, `/pstack-swarm`, `/interrogate`, `/no-comments`, `/no-prose`, `/tdd`, `/reflect`, `/setup-pstack`, `/poteto-help`).
- **Model configuration:** If `~/.agents/pstack-models.md` exists, pstack skills read it to resolve per-role Antigravity model tiers (`inherit`, `pro`, `flash`, `flash_lite`). Run `/setup-pstack` to configure or update it.
- **Swarm naming:** To avoid colliding with Antigravity's built-in `/swarm` message-board tool, pstack's fan-out skill is named `/pstack-swarm`.
- **Context discipline:** Skills and `principle-*` leaves are loaded on demand via `read_file`. Do not preload them unnecessarily.
