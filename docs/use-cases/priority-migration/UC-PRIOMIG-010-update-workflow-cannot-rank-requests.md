# UC-PRIOMIG-010: the update workflow cannot rank requests, and the documentation says what to do

**Covers:** FR-PRIOMIG-005, FR-PRIOMIG-016, FR-PRIOMIG-019, FR-PRIOMIG-020

## Actor

Owner of a project whose `factory-update` workflow opens the update pull request.

## Preconditions

- The project has the factory installed on a version older than the migration release (1.2).
- Open owner request #11 has no MoSCoW label and no old priority label.
- The `factory-update` workflow installs neither `claude` nor its credentials.

## Main flow

1. The `factory-update` workflow runs `factory update`, which makes the migration.
2. The ranking agent cannot run, so #11 stays without a MoSCoW label and the notice in the update pull request lists it `no priority` with the reason.
3. The owner opens "From 1.1 to 1.2" in `core/docs/UPDATING.md` (or the upgrade notes of the newest release in `CHANGELOG.md`).
4. It says that the workflow cannot run the ranking agent, that requests without a priority are then listed `no priority`, and that this is expected.
5. The owner, before merging the pull request, runs `factory update` locally with `claude` signed in; the ranking agent proposes a priority for #11.

## Alternative and error flows

- **5a. The owner does not run it locally:** the owner labels each request listed `no priority` by hand with one MoSCoW label.
- **5b. The pull request is already merged:** the migration does not run again; the owner labels the requests by hand.

## Postconditions

- The owner knows the workflow result is expected and how to give each listed request a priority.
- The documentation does not suggest that the workflow gives these requests a priority.
