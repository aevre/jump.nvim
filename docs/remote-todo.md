# Remote TODO

- [ ] Prototype an opt-in operator-pending mapping for Remote yank in the same buffer: start `y`, locate a target with Search, then enter a text object such as `iw` at the target.
- [ ] Return to the original window, cursor, and view when the yank completes. Verify cancellation before and after target selection, explicit registers, counts, and that native motions still work.
- [ ] Add remote delete after validating the yank lifecycle. For change, return only after the remote Insert session ends. Defer cross-window and cross-buffer targets until restoration is reliable.
- [ ] Design origin-to-target operator ranges separately from Remote edits; define inclusivity and test both directions and multiline ranges.
- [ ] Prototype dot repeat separately. Store the action and query, never the displayed label. Do not edit when the target is missing or ambiguous. Preserve native repeat after unrelated edits.
