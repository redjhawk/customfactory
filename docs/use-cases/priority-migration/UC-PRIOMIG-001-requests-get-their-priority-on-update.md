# UC-PRIOMIG-001: open requests keep or get a priority on update

**Covers:** FR-PRIOMIG-001, FR-PRIOMIG-002, FR-PRIOMIG-003, FR-PRIOMIG-004, FR-PRIOMIG-006, FR-PRIOMIG-012

## Actor

Owner (running `factory update`, or merging the update pull request the `factory-update` workflow opens).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Open owner requests exist: #10 with `priority:high` only, #12 with `priority:could` and `priority:low`, #13 with `priority:must` and `priority:should`, #15 with `priority:low` only.
- An AI request #131 has no priority label (the owner removed it), and a closed request has `priority:high`.

## Main flow

1. The owner runs `factory update`; the installed version is the migration release or later.
2. The factory installs the files, then reads the issues of the repository on GitHub.
3. #10 gets `priority:must` and loses `priority:high`. #15 gets `priority:could` and loses `priority:low`.
4. #12 keeps `priority:could` and loses `priority:low`.
5. #13 keeps both MoSCoW labels and has no old priority label to lose.
6. #131 and the closed request are not changed.
7. The update notice has a `## Migration to request priorities` section listing `#10 must: was priority:high`, `#15 could: was priority:low`, `#12 could: kept, already labelled`, `#13 conflicting priority labels: label it with one priority`.
8. The owner reads the section and fixes #13.

## Alternative and error flows

- **3a. A request has both `priority:high` and `priority:low` and no MoSCoW label:** it is handled by the ranking agent (UC-PRIOMIG-002).
- **5a. A conflicting request also has an old priority label:** the old label is removed, the MoSCoW labels stay.
- **3b. A label change is refused:** see UC-PRIOMIG-007.

## Postconditions

- Every open owner request with a single old priority label or a single MoSCoW label has exactly one MoSCoW label, except those listed as conflicting.
- No priority label of an AI request, a closed issue or a non-request issue changed.
- The notice lists each open owner request with its priority and a one-line reason.
