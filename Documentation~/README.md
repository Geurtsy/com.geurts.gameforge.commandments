# Geurts Game Forge Commandments Compatibility

Version **0.16.3**, Windows Unity **6000.6.3f1**. This package is now a passive Editor API adapter for existing Companion installations. God **0.29.0** owns viewing, acquisition, version checks, confirmed updates and status. For fresh installations, use God with its own prerequisites.

Update this package and God through their immutable Git releases, in either order. With older God the adapter reports the missing supported owner. New God blocks competing content work while an old Companion implementation remains installed. Package updates alone never acquire content or change saved module preferences, schema-3 consent, managed AI routes, AGENTS.md or game design.

The existing UPM ID `com.geurts.gameforge.documentation`, Editor assembly `Geurts.GameForge.Documentation.Editor`, public `DocumentationIntegration`, `Geurts.GameForge.Commandments.CommandmentsIntegration`, `BuildForgeIntegration`, and legacy window script GUID remain compatible. The adapter contains no updater, transport, automatic initializer, menu or command registrations. A restored old window offers only a handoff to God.

## Help

For ordinary use, open **Tools > Geurts Game Forge > Commandments** or **View Commandments** inside God. A restored legacy adapter window opens the same God view when the supported owner is installed. When the window reports an unavailable owner, install or update God with its licensed prerequisites. Local Commandments Markdown is readable while God is unavailable.

Use the manual **Update Geurts Game Forge Commandments** action only when you intend to replace local content. God's cancel-default schema-4 confirmation lists the documentation folder, three Copilot files and the managed block in root AGENTS.md. Save any edits you want to keep from the four complete replacement targets before confirming. The schema-4 action preserves instructions outside the managed block in root AGENTS.md and every unlisted path. Consult the [God-owned confirmation contract](https://github.com/Geurtsy/GeurtsGameForge_Commandments/blob/v0.81.36/GeurtsTechniques/GeurtsCommandmentsCompanionTechnique.md#5-explicit-in-editor-update) for target and consent details.

Custom Editor assemblies can keep this adapter while migrating to `Geurts.GameForge.God.Editor.CommandmentsIntegration` and `CommandmentsSetupIntegration`, in God's Editor assembly. Remove the adapter through UPM only after those references migrate. Its reflection forwarding introduces no God/vendor compile dependency and reports unavailable operations when God is absent. Never reference either Editor API from runtime assemblies.

Install or update explicitly through the immutable Git target in the [current catalogue](https://github.com/Geurtsy/GeurtsGameForge_Commandments/blob/main/GeurtsTechniques/GeurtsBrickCatalogue.json). The source Commandments remain independent at [GeurtsGameForge_Commandments](https://github.com/Geurtsy/GeurtsGameForge_Commandments), and local Markdown is readable without God or this adapter. See the authoritative [0.41.0 migration](https://github.com/Geurtsy/GeurtsGameForge_Commandments/blob/v0.41.0/Migrations/v0.41.0.md).

The prior validation records describe historical releases; they do not assign ongoing ownership to this adapter. Current behavior is covered by `Tests/Editor/CompatibilityTests.cs` and God's transferred acquisition/consent/boundary regressions and package-transition validation.

The restored handoff retains one native status and action across reconstruction, reports an unavailable God owner inline and reuses the current God theme when available. See the [scoped 0.15.3 validation](AuthoringValidation.md); full rendered/physical acceptance remains unverified.

<!-- GEURTS-RELEASE-CONTEXT:BEGIN -->
```json
{
  "packageId": "com.geurts.gameforge.documentation",
  "packageVersion": "0.16.3",
  "dependencies": {}
}
```
<!-- GEURTS-RELEASE-CONTEXT:END -->

## Explicit update policy

Both retained automatic update methods refuse locally with `InvalidOperationException`, without invoking consent callbacks or forwarding to God. This also protects callers paired with an older God owner. Manual Update still forwards to the God-owned cancel-default confirmation and guards. Adopt the God release that enforces this policy as well: updating this passive adapter cannot disable an older God dashboard updater. No dependency or schema change is introduced.
