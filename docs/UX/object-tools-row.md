# Object tools row (`Other {Object} tools:`)

**Status:** Pattern locked. **Canonical examples:** Positions index (`app/views/organizations/positions/index.html.haml`) and Abilities index (`app/views/organizations/abilities/index.html.haml`) via `shared/object_tools_row`.

## When to use

Use this on object List (and optionally Health) pages that have **related page-level tools** beyond Customize View — such as proposed-create queues, comparison/eligibility tools, surveys, talent density, or CSV exports.

If an object has no extra tools, `shared/object_tools_row` renders nothing. **Never hide a tool because of who the user is.** When the current user can't use a tool — missing permission, not an active employee, no direct reports — keep it in the strip as a disabled muted item (`disabled: true`, `disabled_reason: "..."`) with a same-color `bi-exclamation-triangle` icon whose hover tooltip explains why (avoid `text-warning` so disabled tools don't visually distract from the page). The strip should list the same tools for everyone.

## Pattern

1. Render `shared/object_tools_row` directly above the Spotlight card (after `header_action`, and after any page-help collapse so expanding help doesn't push it around).
2. **Always capitalize the singular object name** in `object_label` (e.g. `"Ability"`, `"Assignment"`, `"Position"`, `"Seat"`, `"Teammate"`), so the callout reads **`Other Ability tools:`**, **`Other Position tools:`**, etc.
3. Keep `Customize View` as a standalone outline button in `content_for :header_action`, and keep primary create (`+`) in the object-lens trailing cluster. The create dropdown holds only create/suggest actions; proposed-create queues (`Proposed Seats`, `Proposed Assignments`, …) go in this tools row.
4. Do **not** add a mid-page Filter/Sort or Download all row. Filter/Sort is already covered by header **Customize View** and the spotlight footer's **Modify Filters**; downloads belong in this tools row.
5. Pass each tool as `{ label:, path:, icon: nil, summary: nil, disabled: false, disabled_reason: nil }`. Provide a concise `summary` so hovering shows a Bootstrap tooltip explaining what the tool does.
6. No Beta badges in the strip; Beta badges stay on the tool pages themselves.

## Shared partial

```haml
- ability_tools = []
- ability_tools << { label: "Proposed Abilities", path: organization_maap_ability_creates_path(@organization), icon: "bi-lightbulb", summary: "Review proposed new abilities awaiting approval." }
= render "shared/object_tools_row", object_label: "Ability", tools: ability_tools
```

## Related

- [object-lens-header-actions.md](object-lens-header-actions.md)
- [spotlight-footer.md](spotlight-footer.md)
