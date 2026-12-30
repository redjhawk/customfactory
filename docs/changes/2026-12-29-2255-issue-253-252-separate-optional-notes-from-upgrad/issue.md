# Issue #253 [#252] Separate optional notes from upgrade notes, and hold an update only for the latter

Part of #252

**Outcome**
A project with `FACTORY_UPDATES=auto` gets every release that needs nothing from its owner without waiting for them, and still stops when the owner must act.

**Situation**
A change leaves a fragment in `changelog.d/` with an optional `### Upgrade notes` section, described as what a project "must or may do". The release gathers these notes in the changelog, and the `factory-update` workflow holds the update for the owner as soon as one version of it has that section. Optional notes hold it just like required actions: v1.6.0 was held although none of its three notes needed an action.

**Visible behavior**
- A release with only optional notes, `FACTORY_UPDATES=auto`, no file to merge by hand → the update merges itself once its checks pass, and its pull request and notice show the notes.
- A release with an action the owner must take → the pull request stays open and the notice says that a decision is needed, as today.
- A fragment with a malformed or empty notes section → the release check refuses it and names the file.

**Decision rules**
1. A fragment has two separate kinds of notes: *Upgrade notes*, what a project must do, and *Optional notes*, what it may do or should know. Both sections are optional.
2. Only *Upgrade notes* hold an automatic update. Files to merge by hand and failing checks hold it as today.
3. An update across several versions is held when any of them has *Upgrade notes*.
4. A change that the update itself makes in the project, such as a workflow file it replaces, is not something the owner must do.
5. Releases already published keep their notes and their meaning: every *Upgrade notes* section of theirs still holds.
6. The changelog entry shows upgrade notes first, then optional notes, then changes. The update's pull request and notice show both kinds under their own heading.
7. With `FACTORY_UPDATES=pr` nothing merges by itself, as today.

**Acceptance examples**
- A release whose only note is "Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries", written as an optional note, `auto` → merged after the checks pass; the notice shows the note.
- A release with "Give `FACTORY_TOKEN` the Actions permission" as an upgrade note → held, "Your decision is needed".
- Installed 1.6.0, latest 1.8.0; 1.7.0 has upgrade notes, 1.8.0 only optional ones → held.
- Two pending fragments, one with an optional note and one with an upgrade note → the changelog entry has both sections, upgrade notes first.
- A fragment with an *Optional notes* heading and no item → the check fails and names the file.

**Feature path**
1. A change with an optional note is merged and released.
2. The `factory-update` workflow of a project with `FACTORY_UPDATES=auto` opens the update.
3. Its checks pass → it merges itself; the owner reads the optional note in the closed notice.

**Out of scope**
- Rewriting the notes of releases already published.
- Carrying out the actions of upgrade notes automatically.

**Documentation**
- `changelog.d/README.md` and `docs/RELEASING.md`: the two kinds of notes, how to choose, and rule 4 with an example.
- `core/docs/UPDATING.md`: that only upgrade notes hold an automatic update, and where optional notes appear.
- The header comment of `templates/github/workflows/factory-update.yml`: the same in one sentence.
- The factory's own implement and review prompts of this repository (`.factory/local/prompts/`), which tell agents how to write a fragment: when a stage may not edit them, leave it as a manual follow-up.
- A `changelog.d/` fragment saying that optional notes no longer hold an automatic update.

**Depends on**
- nothing


## Comments by trusted authors

