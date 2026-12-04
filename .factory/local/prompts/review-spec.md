## Version step

Every change is released on its own, with the step chosen in `core/VERSION` and the top entry of `CHANGELOG.md`. Check that step against the compatibility rules of `docs/RELEASING.md`: a change that makes a project or a change in flight stop working without action is major, something new a project can use is minor, the rest is patch. A step smaller than the change needs is a blocking finding; name the rule it breaks. Check that the entry says what the change does for a project and has `### Upgrade notes` whenever a project must act.
