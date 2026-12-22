# Index More actions (header overflow)

> **Superseded on List pages** by the visible `Other {Object} tools:` row — see [object-tools-row.md](object-tools-row.md). Positions and Abilities now use that row. Keep this doc for pages still on `shared/index_more_actions` until they are migrated.

**Status:** Legacy. **Former canonical example:** Positions index (now on `shared/object_tools_row`).  
**Cursor rule:** `.cursor/rules/index-more-actions.mdc`  
**Style guide:** `docs/STYLES/index-pages.md` (Header — More actions)

## When to use

Use this when an index has **page-level secondary actions** beyond Customize View — the links formerly shown as a mid-page **Other actions** strip (related admin pages, CSV downloads, refresh tools, etc.).

Do **not** invent a More actions menu when the only secondary control is Customize View — keep the standalone outline **Customize View** button.

## Pattern

1. Keep the **primary create** control (`+` / Add new) in the object-lens trailing cluster — never inside More actions.
2. In `content_for :header_action`, replace the standalone Customize View button with a **More actions** dropdown (`btn btn-outline-secondary dropdown-toggle`).
3. Menu contents, top → bottom:
   - **Customize View** (sliders icon) — first item when the page has Customize View
   - Divider (when both Customize and other actions are present)
   - Former Other actions entries (icons + labels; disabled + permission warning when needed)
4. Remove the mid-page **Other actions** label / link grid from `organizations/health/dashboard_toolbar` (or stop passing `other_actions:` when the toolbar is only used for that strip).
5. Footer **Modify Filters** still links to Customize View — that stays.

## Shared partial

```haml
- content_for :header_action do
  - customize_params = params.except(:controller, :action, :page).permit!.to_h
  = render "shared/index_more_actions",
           customize_path: customize_view_organization_…_path(@organization, customize_params),
           actions: …_index_other_actions(@organization)
```

Action hashes match the former dashboard-toolbar shape: `{ label:, path:, icon:, method:, disabled:, title:, show_permission_warning:, html: }`.

## Why

Page-wide secondary actions belong in the **page header overflow**, not a content-toolbar strip (PatternFly / Fiori / Cloudscape). Primary create stays visible; Customize View and rarer navigation/export stay one click away without competing with the list.

## Migrate when touching

If you edit an index that still shows a mid-page **Other actions** strip (or a standalone Customize View **plus** a separate Other actions block), move them into **More actions** in the same change when practical.

Related: [object-lens-header-actions.md](object-lens-header-actions.md), [spotlight-footer.md](spotlight-footer.md).
