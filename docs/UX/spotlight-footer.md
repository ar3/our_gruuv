# Spotlight footer (index pages)

**Status:** Pattern locked. **Canonical example:** Observations index (`organizations/observations/index` spotlight `.card-footer`). Goals index, goals list embeds, the Teams index, the Clarity Library index, the Assignments index, the Abilities index, Celebrate milestones, the Teammates (Employees) list, the Seats index, and the Positions index also follow this pattern. Adopt on other indexes when that page is the focus—do not batch-migrate unless asked. Other already-upgraded indexes keep the previous four-line right column until their later migration phase.

**Style guide:** `docs/STYLES/index-pages.md` (Spotlight footer)  
**Cursor rule:** `.cursor/rules/spotlight-footer.mdc`  
**View-only pointer (legacy):** `docs/UX/spotlight-footer-view-switcher.md` → redirects readers here

## Layout

Two columns inside `.card-footer.bg-light`. Default to **three lines on each side**, with compact row padding so left button groups line up with the right-side choosers.

| Side | Content (top → bottom) |
|------|-------------------------|
| **Left** | Line 1: `Filters:` + grey display-only pills + **Modify Filters** (Customize View). Lines 2–3: up to two of the page’s most popular filters as compact button groups. Goals also duplicates the header primary filter between the filter line and the draft buttons, styled like View / Sort / Spotlight. |
| **Right** (end-aligned) | **View** · **Sort** (field dropdown + direction icon on the same line) · **Spotlight** |

```
Filters:  [pill] [pill] [pill]   Modify Filters
          [Only Drafts | Only Published | Drafts + Published]
          [Only Public | Only Private | All Privacy Levels]

                         View: Large list ▾
                         Sort: Observed date ▾  [direction icon]
                         Spotlight: Most observed ▾
```

If a page has only one popular quick filter, leave the unused left line empty rather than inventing a control. If a page has no quick filters, keep the three-line rhythm with empty lines or a single caption only when needed.

## Left: filter pills (display-only)

- Label: muted `Filters:` (funnel icon optional).
- Pills: Bootstrap grey/secondary rounded pills (`badge rounded-pill text-bg-secondary` or equivalent muted grey)—**not** primary/info colored, **not** interactive (no ×, no dropdown on the pill).
- **Source of truth:** query params (what the filter engine actually received), not the header “for …” dropdown’s synthetic “Customized view” label.
- **Do not** emit a “Customized view” pill. Multi structural owners appear as **one pill per owner key**, each with a human name (company / department / team)—never raw ids.
- Every applied filter param that is not chrome (see skip list) should become one or more pills via a **display helper/class**.
- Empty state: if no filter params remain after skips, show a single muted pill or text like `None` / `All` (page may choose; Observations uses `All observations`).
- **Modify Filters** sits on this same first line and goes to Customize View, preserving current query params. The header Customize control may remain.

### Display helper / class (required)

Each resource should expose something like `Observations::IndexFilterDisplay` or `Goals::IndexFilterDisplay` that:

1. **Accepts** the same filter inputs the index query uses (query params / filter hash the engine understands).
2. **Returns** an ordered list of human-readable pill labels (and optional stable keys for specs).
3. **Never** surfaces bare numeric ids or `Type_123` tokens in the UI.
4. Skips non-filter chrome params:

   `view`, `sort`, `direction`, `spotlight`, `page`, `controller`, `action`, `organization_id`, `id`, `return_url`, `return_text`, authenticity / form noise.

Multi-value params (`status[]`, `goal_type[]`, `owner_keys[]`, `privacy[]`) → **separate pill per value**, each labeled clearly (e.g. status values prefixed or worded so “Draft” isn’t confused with a person named Draft).

## Left: on-page quick filters

On lines 2 and 3, keep **page-specific** controls (Observations: draft status, then privacy). These are **not** the same as the grey pills—they are interactive presets.

**Quick-filter sizing (required):** Bootstrap 5 has no native extra-small buttons. Footer quick filters use the custom **`btn-group-xs`** size (`btn-xs` on the buttons): tighter inner padding and a slightly smaller font, kept near a 24px target height.

Wrap each group in **`spotlight-footer-quick-filter`**. Use less padding inside the buttons and more margin between stacked groups (`mt-2`, plus the adjacent-group gap in CSS) so two groups on top of each other read as separate filters, not one jumble of options.

Do not use `btn-group-sm` for these footer quick filters on pages that follow this standard.

The same filters should also be settable in Customize View. Do not repeat a “Same … filter can be set in Customize View” caption under each group; **Modify Filters** is the path to the full form.

## Right: View, Sort + direction, Spotlight

Three lines:

- **View** and **Spotlight**: muted label + underlined `btn-link` toggle showing the **current** human label. Options are `link_to`s that **preserve** other query params and change only that one key (`view` or `spotlight`).
- **Sort**: muted `Sort:` + field dropdown, plus an adjacent direction icon button on the **same** line. The icon toggles ascending/descending for the current field. Give it an accessible name and tooltip in outcome language for that field (for example “Newest first” / “Oldest first”, “A to Z” / “Z to A”). Disable the toggle when a sort has no reverse.
- `dropdown-menu` (use `dropdown-menu-end` when right-aligned); `dropdown-item active` on the current value.
- Optional `dropdown-header` groups when the option list is large (e.g. View style families).
- Choosing a sort field preserves the other query params and sets `sort` (and `direction` when the page stores direction separately).

## Shared answers for every index

These are settled for later footer migrations:

- Three lines per side.
- Filter row: pills + **Modify Filters**; header Customize may remain.
- Up to two popular quick filters; one filter is enough; unused line stays empty.
- Quick filters use `btn-group-xs` + `spotlight-footer-quick-filter`, with more gap between stacked groups.
- Omit “Same … can be set in Customize View” under footer chips.
- Right column: View → Sort + direction icon → Spotlight.
- Direction uses an outcome-language label; disable the toggle when reverse is meaningless.
- Pills stay grey, display-only, with human labels.
- Header primary-filter dropdowns stay in place. Goals also shows the same primary filter in the footer, between the filter line and the draft buttons, using the View / Sort / Spotlight dropdown style.
- Shared chips reused outside a spotlight footer keep their existing page treatment unless that page is in scope.
- Extra actions such as “Save as default…” belong with the **View** control (in the View menu), because they persist view settings. Show them only when the current view is not already the saved default.
- Embeds of the same list use the same footer chrome, including right-side choosers. Show filter rows only when that embed already shows filters.

## Out of scope (unless product asks)

- Making grey filter pills interactive (dropdown or removable)—deferred; too many on-page filter surfaces already.
- Batch-migrating every index in one change.
- Replacing Customize View; footer switches are shortcuts for single-select chrome (view/sort/direction/spotlight) plus the page’s popular quick filters. Header Customize View stays a standalone button; related tools go in the `Other {Object} tools:` row — see `docs/UX/object-tools-row.md`.
- Removing a header primary-filter dropdown after it has been duplicated in the footer.

## Checklist when upgrading another index

1. Read this doc + `docs/STYLES/index-pages.md` spotlight footer section.
2. Add or reuse a **FilterDisplay** helper/class for that resource’s query params → pill labels.
3. Rebuild spotlight `.card-footer`: three lines per side; left pills + Modify Filters + up to two `btn-group-xs` quick-filter groups wrapped in `spotlight-footer-quick-filter`; right View → Sort+direction → Spotlight.
4. Request spec: pills show human labels (no `Type_id`); each right-side control changes only its param; direction toggle is present when direction applies.
5. Leave other indexes alone until focused.
