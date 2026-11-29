# Developer & Agent Guidelines

1. **Always read ARCHITECTURE.md first**: Every change must align with the Modular Monolith principles and domain boundaries.
2. **Audit before modifying**: Always run baseline tests (`npx tsc --noEmit`, lint, build) before introducing changes.
3. **No assumptions or guessing**: If a table, API, schema attribute, or business rule is unknown or missing, report it as `UNKNOWN` rather than inventing fields.
4. **Strict Security Boundaries**:
   - Never expose `SUPABASE_SERVICE_ROLE_KEY` to the client.
   - User roles can only be updated by `super_admin` through `admin_set_role`. Users must never update their own role.
   - Enable RLS on every public table.
5. **Phase Discipline**: Only implement the current phase. Do not begin work on subsequent phases without explicit confirmation.
6. **No commits or pushes without user review**: Present all completed work and wait for explicit confirmation from the user before executing git commits or pushes.
