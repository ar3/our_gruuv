# Index Page Style Guide

This document defines the standard style guide for all index pages in the OurGruuv application.

## Required Elements

### 1. Page Title
- **REQUIRED**: Every page MUST include `content_for :title` at the top of the view file
- **Purpose**: Provides descriptive page titles for browser tabs and page visit tracking
- **Format**: Use descriptive, concise titles (3-8 words)
- **Pattern**: For index pages, use the resource name (e.g., "Positions", "Observations", "Assignments")
- **Placement**: Must be the first line in the view file (before any other content_for blocks)

```haml
- content_for :title, "Positions"
```

**Examples:**
- Index pages: `"Positions"`, `"Observations"`, `"Assignments"`
- Dashboard: `"#{@organization.display_name} Dashboard"`
- Custom pages: `"Customize View"`, `"Manage Assignments"`

**Note**: Page titles are automatically tracked in `PageVisit` records and appear in browser tabs. Always include a descriptive title for every page.

### 2. Page context (`go_back_link`)
- Use `content_for :go_back_link` for top-of-page navigation.
- **Do not** default to “Back to …” + arrow for a logical parent unless you also pass an explicit `return_url` (see [navigation.md](navigation.md): **`nav_return_back`** vs **`nav_hierarchy_with_previous`**).

### 2. Header Section
- **Title**: Use `content_for :header` with a flex container
- **Plus Button**: Add a plus button next to the title for creating new objects
- **Authorization**: Include conditional logic for permission-based button states

```haml
- content_for :header do
  .d-flex.align-items-center
    %h1.mb-0.me-2
      [Page Title]
    .d-flex.align-items-center
      - if policy([Model]).create?
        = link_to new_[resource]_path, class: "btn btn-primary ml-2" do
          %i.bi.bi-plus
      - else
        .btn.btn-primary.disabled{style: "opacity: 0.6; cursor: not-allowed;"}
          %i.bi.bi-plus
        %i.bi.bi-exclamation-triangle.text-warning.ms-2{"data-bs-toggle" => "tooltip", "data-bs-title" => "You need [specific permission] to perform this action"}
```

### 3. Header Action Section

Secondary page chrome lives in `content_for :header_action` (not in the object-lens trailing cluster — that is for page help + primary create/edit).

#### Customize View only

When Customize View is the only secondary control, keep a standalone outline button:

```haml
- content_for :header_action do
  - customize_params = params.except(:controller, :action, :page).permit!.to_h
  = link_to customize_view_organization_…_path(@organization, customize_params), class: "btn btn-outline-secondary" do
    %i.bi.bi-sliders.me-2
    Customize View
```

#### Other {Object} tools (related tools, proposals, downloads)

Related pages and exports for the object (proposed-create queues, comparison tools, surveys, CSV downloads, etc.) go in the visible **`Other {Object} tools:`** row rendered by `shared/object_tools_row`, directly above the Spotlight card. Keep the standalone **Customize View** button in the header. Capitalize the object name (`Other Ability tools:`).

**Canonical examples / full write-up:** Positions and Abilities indexes · `docs/UX/object-tools-row.md` · partial `shared/object_tools_row`.

#### More actions (legacy)

`shared/index_more_actions` (Customize View + divider + other actions in a header dropdown) is the earlier pattern — see `docs/UX/index-more-actions.md`. Prefer the object tools row on List pages; migrate when touching a page.

```haml
- content_for :header_action do
  - customize_params = params.except(:controller, :action, :page).permit!.to_h
  = render "shared/index_more_actions",
           customize_path: customize_view_organization_…_path(@organization, customize_params),
           actions: …_index_other_actions(@organization)
```

Do not bury the primary create (`+`) inside More actions. Footer **Modify Filters** still links to Customize View.

### 4. Spotlight Section (Optional)
- **Purpose**: Provide key insights and data overview for the resource
- **Placement**: Between header actions and main content
- **Structure**: Card with header, body, and footer
- **Implementation**: Use partials in `spotlights/` folder

```haml
= render 'upload_events/spotlights/upload_data_overview'
```

**Spotlight Structure:**
```haml
/ Spotlight Section
.row.justify-content-center.mb-4
  .col-lg-12
    .card.border-0.shadow-sm
      .card-body
        .row
          .col-md-8
            / Main statistics/metrics area
            .row.text-center
              .col-3
                .h3.text-primary= @spotlight_stats[:metric1]
                %small.text-muted Metric Label
              / Additional metrics...
            / Additional breakdown sections...
          .col-md-4
            / Action alerts or status messages
            - if condition
              .alert.alert-warning.small
                %i.bi.bi-icon.me-2
                %strong Action message
      .card-footer.bg-light
        .row.align-items-start
          .col-md-6
            / Line 1: Filters + grey display-only pills + Modify Filters
            / Lines 2–3: up to two compact quick-filter button groups
          .col-md-6.text-end
            / View → Sort field + direction icon → Spotlight
```

**Spotlight Guidelines:**
- **No Header**: Spotlight name is shown in footer only - cleaner visual design
- **Main Area**: Focus on key metrics that answer "what is the user trying to accomplish?"
- **Alerts**: Use contextual alerts (warning/success/info) to guide user actions
- **Footer**: Three lines per side. Left = filter pills + Modify Filters + up to two quick-filter groups; right = View / Sort+direction / Spotlight — see below
- **Responsive**: Use Bootstrap grid system for mobile compatibility
- **Data**: Controller should provide `@spotlight_stats` hash with relevant metrics
- **Clean Design**: Minimal visual elements to avoid competing with page header

#### Spotlight footer (required on index spotlights)

**Canonical example:** Observations index (`app/views/organizations/observations/index.html.haml`). Full write-up: `docs/UX/spotlight-footer.md`.

**Left** (three lines)

- Line 1: `Filters:` + **grey display-only** pills built from query params via a resource FilterDisplay helper/class (human labels only—no ids / `Type_123`), plus **Modify Filters** linking to Customize View.
- Multi-value params → one pill per value. Do **not** show a “Customized view” pill (that label belongs only on the header owner dropdown).
- Lines 2–3: up to two page-specific quick-filter button groups (Observations: draft status, then privacy; Teams: membership, then team type; Clarity Library: drafts, then relevant to me; Assignments: membership only; Abilities: attainment, then position-required; Celebrate milestones: All/My milestones, then timeframe; Teammates/Employees: none—empty lines; Seats: seat status, then has direct reports; Positions: titles by position count, then positions by assignments). Use **`btn-group-xs`** (custom compact size) and wrap each group in **`spotlight-footer-quick-filter`**. Keep tighter padding inside the buttons and more margin between stacked groups so they stay distinct.
- Goals also duplicates the header primary filter between the filter line and the draft buttons, using the same muted underlined dropdown style as View / Sort / Spotlight. The header dropdown stays.

**Right** (stacked, end-aligned, three lines)

- **View** → **Sort** (field dropdown + direction icon on the same line) → **Spotlight**.
- View and Spotlight are muted underlined link-style dropdowns. Sort field uses the same dropdown pattern; direction is an icon toggle with an outcome-language accessible name.
- Options are `link_to`s that preserve other query params and change only that key.
- Optional `dropdown-header` groups for long lists; mark the active item with `dropdown-item active`.

**Upgrade reminder:** When you next focus an index with a legacy footer (static View/Sort text, slash-separated Filters), migrate to this full pattern in that same change—not View-only.

**Out of scope unless asked:** interactive filter pills; batch-migrating every index; replacing Customize View.

### 5. Bulk Action Row (Optional)

Do **not** add a row just for **Filter/Sort** or **Download all**. Filter/Sort duplicates the header **Customize View** button and the spotlight footer's **Modify Filters** link; downloads and related pages belong in the **`Other {Object} tools:`** row (§3, `docs/UX/object-tools-row.md`). Remove legacy Filter/Sort rows when touching an index.

A bordered bulk-action row remains optional only for list-scoped controls that fit neither place (e.g. selection-dependent batch tools). When used:

- **Styling**: Use a bordered band with `border-top border-bottom py-3 my-3` for visual separation
- **Buttons**: **All buttons in the bulk action row MUST use secondary styling** so the row reads as supporting actions, not primary CTAs
  - Use `btn btn-sm btn-outline-secondary` for every button in this row
  - Do not use `btn-outline-primary` or `btn-primary` in the bulk action row
- **Layout**: Left-aligned group and right-aligned group using `d-flex justify-content-between` with `gap-2`

```haml
.border-top.border-bottom.py-3.my-3
  .row.justify-content-center
    .col-lg-12
      .d-flex.flex-wrap.justify-content-between.align-items-center.gap-2
        .d-flex.gap-2.align-items-center
          / ... left-side list-scoped batch actions
        .d-flex.gap-2.align-items-center
          / ... right-side list-scoped batch actions
```

### 6. Main Content Area
- **Container**: Use `.row.justify-content-center` with `.col-lg-12`
- **Table View**: Default to table view with responsive wrapper
- **Empty State**: Use alert with info styling and call-to-action

```haml
.row.justify-content-center
  .col-lg-12
    - if @[resources].any?
      .table-responsive
        %table.table.table-hover
          %thead
            %tr
              %th [Column Headers]
          %tbody
            - @[resources].each do |[resource]|
              %tr
                %td [Content]
                %td
                  .btn-group.btn-group-sm
                    = link_to [resource]_path([resource]), class: "btn btn-outline-primary" do
                      %i.bi.bi-eye
                    = link_to edit_[resource]_path([resource]), class: "btn btn-outline-secondary" do
                      %i.bi.bi-pencil
                    = link_to [resource]_path([resource]), method: :delete, class: "btn btn-outline-danger", data: { confirm: "Are you sure?" } do
                      %i.bi.bi-trash
    - else
      .alert.alert-info
        %h6.mb-2
          %i.bi.bi-info-circle.me-2
          No [Resources] Created
        %p.mb-2 
          [Description of what to do next]
          = link_to "Create First [Resource]", new_[resource]_path, class: "btn btn-primary btn-sm"
```

### 7. Filter & Sort Modal
- **Modal ID**: Use `#[resource]FilterModal`
- **Title**: Include "(coming soon)" in the title
- **Disabled Save Button**: The "Apply Filters" button should be disabled
- **Sections**: Include Filters, Sort Options, View Style, and Spotlight

```haml
/ Modal for Filter & Sort
#[resource]FilterModal.modal.fade{"aria-hidden" => "true", "aria-labelledby" => "[resource]FilterModalLabel", tabindex: "-1"}
  .modal-dialog.modal-lg
    .modal-content
      .modal-header
        %h5.modal-title#[resource]FilterModalLabel
          %i.bi.bi-funnel.me-2
          Filter & Sort [Resources] (coming soon)
        %button.btn-close{"aria-label" => "Close", "data-bs-dismiss" => "modal", type: "button"}
      .modal-body
        .row
          .col-md-6
            %h6.mb-3
              %i.bi.bi-funnel.me-2
              Filters
            [Filter options specific to the resource]
          .col-md-6
            %h6.mb-3
              %i.bi.bi-sort-down.me-2
              Sort Options
            [Sort options specific to the resource]
            .mb-3
              %label.form-label View Style
              .form-check
                %input.form-check-input{checked: "checked", type: "radio", name: "viewStyle", value: "table"}
                %label.form-check-label
                  %i.bi.bi-table.me-2
                  Table View
              .form-check
                %input.form-check-input{type: "radio", name: "viewStyle", value: "cards"}
                %label.form-check-label
                  %i.bi.bi-grid.me-2
                  Card View
              .form-check
                %input.form-check-input{type: "radio", name: "viewStyle", value: "list"}
                %label.form-check-label
                  %i.bi.bi-list.me-2
                  List View
            .mb-3
              %label.form-label Spotlight
              %select.form-select
                %option No Spotlight
                %option [Resource-specific spotlight options]
      .modal-footer
        %button.btn.btn-secondary{"data-bs-dismiss" => "modal", type: "button"} Cancel
        %button.btn.btn-primary.disabled{type: "button"}
          %i.bi.bi-check.me-2
          Apply Filters
```

## Standard Actions

### Table Actions
- **View**: `btn-outline-primary` with `bi-eye` icon
- **Edit**: `btn-outline-secondary` with `bi-pencil` icon  
- **Delete**: `btn-outline-danger` with `bi-trash` icon
- **Group**: Use `.btn-group.btn-group-sm` for action buttons

### Icons
- **Plus**: `bi-plus` for create buttons
- **Filter**: `bi-funnel` for filter buttons
- **View**: `bi-eye` for view actions
- **Edit**: `bi-pencil` for edit actions
- **Delete**: `bi-trash` for delete actions
- **Table**: `bi-table` for table view
- **Cards**: `bi-grid` for card view
- **List**: `bi-list` for list view
- **Info**: `bi-info-circle` for empty states

## Implementation Notes

1. **Page Title**: Always include `content_for :title` as the first line of every view file (REQUIRED)
2. **Modal Functionality**: The modal doesn't need to work initially - just the UI structure
3. **Save Button**: Always disable the "Apply Filters" button in the modal
4. **Responsive**: Use Bootstrap responsive classes for mobile compatibility
5. **Accessibility**: Include proper ARIA labels and semantic HTML
6. **Consistency**: Follow the same pattern across all index pages
7. **Back Link Styling**: Use the `go-back-link` CSS class instead of inline styles for consistency
8. **Header Layout**: Use `.d-flex.align-items-center` with proper spacing (`me-2` on title, `ml-2` on button)
9. **Authorization**: Always include conditional logic for create button permissions with tooltip warnings

## Examples

- **Seats Index**: `/app/views/organizations/seats/index.html.haml`
- **Positions Index**: `/app/views/organizations/positions/index.html.haml`

## Future Enhancements

When implementing the modal functionality:
1. Add JavaScript for filter/sort logic
2. Implement view style switching
3. Add spotlight functionality
4. Enable the "Apply Filters" button
5. Add URL parameter persistence for filters
