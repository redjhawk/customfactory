# UC-ISSUEID-273-07: Learn the identifier forms from the documentation

**Covers:** FR-ISSUEID-012, FR-ISSUEID-013, FR-ISSUEID-014

## Actor

Owner or maintainer of a project that uses the factory, including one that updates to this release.

## Preconditions

- The documentation and the changelog fragment of this change are published.

## Main flow

1. The actor reads `core/docs/WORKFLOW.md` or `docs/FUNCTIONAL_SPECIFICATIONS.md`.
2. They find that new identifiers take the issue-numbered form (`FR-<SUBJECT>-<issue>-NN`) and that the sequential form stays valid.
3. They read `core/docs/UPDATING.md` and learn that updating needs no renumbering: existing identifiers stay valid, only new ones take the new form.
4. They read the changelog fragment: new identifiers carry their issue number, existing ones keep theirs, the gates accept both forms.

## Alternative and error flows

- **1a. Another guide shows an identifier:** it shows the issue-numbered form for new identifiers and notes the old form.

## Postconditions

- The actor knows what form to expect and that nothing has to be renumbered.
