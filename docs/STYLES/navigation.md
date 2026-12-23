# Navigation Style Guide

This document defines the standard navigation patterns used throughout the OurGruuv application.

## Navigation Patterns

### View Switching
- Use dropdown buttons that show current state
- Button text should reflect current mode (e.g., "Management Mode", "Teammate Mode")
- Remove redundant labels - the button text IS the current state indicator

### Neighborhood series
A neighborhood is one Menu / nav item, then a fast switch among the pages that belong to that job.

- Land on a **Directory** that lists the sibling pages.
- Closed header reads `{Series} · {page}` (same H1 dropdown language as Object × Lens and Teammate × Modality).
- Series pages get page help after the page dropdown, then the primary action.
- Record pages keep their own title and crumbs back to the parent series page.
- Group by the user’s job, including a personal jump when that job starts in the neighborhood. A personal page may keep Teammate × Modality chrome; the series dropdown still jumps there.
- Current examples: **Inboxes**, **Huddles**, **`{company label pluralized} Center`**, **Insights**, **Admin** (company settings, bulk data, Value, Billing).
- **Explore MAAP** is a hub, not a series: one row per MAAP object (Milestones, Abilities, Assignments, Positions). The object name opens its List; small `List · Health · Insights` links open each allowed lens. Pages keep their Object × Lens header.
- `{Points} Center` Directory and dropdown include **My Balance** after a divider. My Balance stays a teammate page. **`{Points} Bank`** is the company bank-awards page. Live order on Directory currently lists Catalog, Leader Board, Bank, Economy, then My Balance. Keep that order until a later pass puts My Balance first or adds a Yours / Company cue.

### Left menu (default vertical navigation)
The default menu is a **flat list of single links** — one link per job. It is the global navigation; siblings live in the page header (series dropdowns, Object × Lens), which is the local navigation.

- **Every item is one link.** No collapsible sections in the default menu.
- **One item per neighborhood.** The item lands on the neighborhood's Directory, hub, or the object's List. Filter presets ("My team goals", "OGOs involving me"), create actions ("Add New …"), and tools are not menu items — they live in the page's header dropdowns, + button, filters, or `Other {Object} tools:` row.
- **Use a hub when a group has no single obvious landing page** (e.g. Explore MAAP). A hub lists each object once, with small lens links.
- **Order by job; least-used last** (Help Improve OG, Admin at the bottom). When the list gets long, group with short labels or dividers — not folders.
- **The menu is not a sitemap.** Long-tail pages are reached through Directories, Search **Go To**, and the Sitemap.

**Alternative: folder menu (planned, opt-in).** A separate `nav_layout` that shows the same top items as folders. Each folder's children are **exactly the links on that neighborhood's Directory or hub**, in the same order, and nothing else. It exists to test whether folders beat the flat default. It must never introduce a page that isn't on a Directory, so both menus stay derived from one structure.

### One home per page
- Each page has **one primary group** in a Directory. Don't list the same page under two groups or two series (avoid extreme polyhierarchy — NN/g).
- Other routes to the page come from switchers (Object × Lens, series dropdowns), breadcrumbs, the Sitemap, or a single "See also" link — not duplicate Directory rows or nav items.
- Breadcrumbs show the page's one canonical path.

### Sitemap inclusion
The Sitemap registry (`app/lib/organization_sitemap/registry.rb`) feeds the Sitemap page, Search **Go To**, Ask OG, and MCP `list_sitemap`. List **hubs**, not **instances**.

- **Include:** hubs and entry points — lists, directories, inboxes, series landings, health/insights pages, create forms that start with a picker.
- **Include:** the signed-in teammate's own pages, built from `ctx.teammate` (e.g. **My Growth**, **Grow by Abilities**, **My Balance**).
- **Exclude:** pages for a specific other person or record — another teammate's Grow by Abilities or calibration, a teammate + ability page, one goal, one OGO, bulk award for one employee. Reach those from lists, search, people pages, or peer navigation on the page itself.
- **Required for every new hub page:** add a registry entry in the same change with
  - a label that matches the page title,
  - a `policy` that matches the controller's `authorize` check,
  - a plain-language `goal`,
  - `synonyms` with the words users actually search for (avoid generic words that steal a better destination, e.g. "award" on bulk award),
  - a spec assertion in `spec/requests/organizations/sitemap_spec.rb`, `spec/services/agent_tools/list_sitemap_spec.rb`, or `spec/lib/organization_sitemap/builder_spec.rb`.

### Action queues vs reports
- **Action queues** (lists of people or items you act on, e.g. Nudge buttons) live in **Inboxes**: Coach Inbox, MAAP Cleanup, Expectations Compliance, Acknowledgement nudges.
- **Reports** (charts, trends, scorecards) live in **Insights** or the object's **Health** lens.
- When a queue and a report cover the same subject, cross-link them (e.g. Acknowledgement nudges ↔ Acknowledgements report) rather than listing either in both places.

### Object tools
- Object-specific tools (comparison, eligibility, surveys, proposals, downloads) are **not** Object × Lens lenses and don't get nav items. They live in the visible `Other {Object} tools:` row on the object's List page — see `docs/UX/object-tools-row.md`.
- Tool pages keep their own title and breadcrumbs back to the object List.

## Page context: return back vs hierarchy (authenticated v1)

Use `content_for :go_back_link` in layouts that yield it (authenticated vertical navigation).

### When the app has an explicit return URL

Use **`nav_return_back`** — left arrow (`bi-arrow-left`) and muted `go-back-link` styling (same arrow vocabulary as hierarchy **Back**). This is for in-app destinations passed as `return_url` / `return_text` (or equivalent) so the label matches where the user actually came from.

```haml
- content_for :go_back_link do
  = nav_return_back(url: @return_url, text: @return_text)
```

If `text` is omitted but `url` is present, the label defaults to **Return**.

### When there is no explicit return URL

Use **`nav_hierarchy_with_previous`** — on one row: optional **Back** (left arrow + the word “Back”, runs `history.back()`), a **|** separator with even spacing, then a **Bootstrap breadcrumb** (place names only; no arrow on the trail). Stimulus (`navigation-previous`) only reveals the Back + divider group when `window.history.length > 1` (heuristic; not perfect).

```haml
- content_for :go_back_link do
  = nav_hierarchy_with_previous(organization: @organization, crumbs: [{ label: "Goals", url: nil }])
```

- **`organization:`** (required) — the first breadcrumb segment is always this org’s **display name** linking to **Start Here** (`organization_start_here_path`).
- **`crumbs:`** — tail only (everything after that first segment). Array of `{ label:, url: }`; **last** crumb is the current page (`url: nil`). At least one tail crumb is required.
- **`nav_organization_breadcrumb_crumb(organization)`** — optional if you build crumbs manually elsewhere; hierarchy nav prepends the same segment automatically.
- Use **`aria-label="Breadcrumb"`** (handled by the helper) and `aria-current="page"` on the active item.

### Branching pattern (return if present, else hierarchy)

```haml
- content_for :go_back_link do
  - if @return_url.present? && @return_text.present?
    = nav_return_back(url: @return_url, text: @return_text)
  - else
    = nav_hierarchy_with_previous(organization: @organization, crumbs: [...])
```

### Legacy note

Older examples used a single `go-back-link` with "Back to …" for logical parents even when the user did not come from that page. **Do not** use that pattern for hierarchy-only navigation; use **`nav_hierarchy_with_previous`** instead.

### Out of v1 scope

Overlay layout, public MAAP, and other layouts may still use older patterns until migrated.

## Implementation Checklist

When creating or updating navigation, ensure:
- [ ] **Return mode:** `nav_return_back` only with explicit in-app `return_url`
- [ ] **Hierarchy mode:** `nav_hierarchy_with_previous` with accurate crumb labels
- [ ] **Breadcrumb:** accessible structure (`nav`, `ol.breadcrumb`, current item marked)
- [ ] **Browser Back:** understand JS guard limitations (Turbo/history stack)
- [ ] **Neighborhood series:** one Menu/nav landing on Directory; `{Series} · {page}` switcher; record pages keep own titles
- [ ] **One home per page:** one primary Directory group; queues in Inboxes, reports in Insights/Health; object tools in `Other {Object} tools:`
- [ ] **Left menu:** new pages get no menu item of their own — add them to a Directory or hub (the folder menu mirrors Directories)
- [ ] **Sitemap inclusion:** new hub pages get a registry entry (label = page title, matching policy, goal, synonyms, spec); per-person/per-record instance pages stay out
