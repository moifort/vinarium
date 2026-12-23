# Dependency upgrade: the report

Complements [the shared routine](../../stack/routines/dependency-upgrade.md), which still applies
in full. The report is in French.

## « Apports utiles »

Every report has this section: one table row per version merged or still open, so the person
knows what an upgrade brings without reading its release notes.

| Column | Content |
|---|---|
| Version | The dependency, its old and new versions, and its state: in production, or open with the PR link |
| Apports utiles | One to three short sentences on what the version changes for Vinarium |

- Read the release notes of every version between the old and the new one, never from memory,
  and compare them with what the code really uses.
- Keep only what matters here: a fix, a security or reliability gain, a new capability, a
  stricter behaviour. Leave out what concerns frameworks or features Vinarium does not use.
- When nothing matters, say so plainly: « Presque rien pour Vinarium, l'intérêt est de rester à
  jour. » Never inflate an upgrade.
- Plain words, the effect before the mechanism.
- Say above the table whether any version changes the app for the people using it.
