# Changelog

## 0.0.1

* Initial release with Extended user custom field format.

## 0.0.2

* Add context menu support
* Improve performance of custom field queries
* Refactor internals for better consistency and naming
* Replace Minitest with RSpec
* Add full test coverage including API and integration specs
* Improve visibility filtering and admin restrictions in API
* General code cleanup and optimizations

## 0.0.3

* Handle depending fields via Redmine mail handler
* Invalid combinations submitted via API or email are rejected server-side
* Ensure OWASP compliance (add class name mapping to API controller)

## 0.0.4

* Improve Redmine 6.0 compatibility
* Make default values configurable with parent / child relations

## 0.0.5

* Add option to hide depending fields when no valid options are available
* Issue import recognizes extended user values by full name and id

## 0.0.6

* Resolve error on saving new issue

## 0.0.7

* Resolve missing values on API GET output
* Resolve incorrect fields on API GET output

## 0.0.8

* Reworked JavaScript to handle checkboxes.
* Optimize default values handling.

## 0.0.9

* Refactor table layout in formats

## 0.0.10

* Fix internal server error (500) when opening the edit page of a depending
  enumeration custom field on Redmine 5.x/contexts where `sprite_icon` is not
  available by falling back to a plain labelled link directly in the view.


## 0.0.11

* Fix: required depending child fields no longer block saves when the parent's
  current value maps to zero allowed child options.  The suppression now applies
  at the `CustomField` model level (via `CustomFieldPatch#validate_custom_value`)
  so the independent `is_required?` guard in `CustomField#validate_custom_value`
  is correctly bypassed.  A non-blank value submitted despite no options being
  available is still rejected as invalid.
* Add admin warning in the custom-field edit view when a required depending field
  has parent values that carry no allowed child options.

## 0.0.12

* Add **project-level custom field configuration**: a new project permission
  `manage_project_custom_field_configuration` lets delegated (non-admin) project
  members manage the *values*, *enumeration values* and *dependency mappings* of
  custom fields relevant to their project, from a **Project → Settings → Custom
  field configuration** tab. Supported formats: standard `list` / `enumeration`
  and the plugin's `depending_list` / `depending_enumeration` (dependency
  mappings only apply to the two depending formats).
* Cross-project impact is made explicit (scope badges, warning banners, an impact
  panel listing affected dependent fields, and a required confirmation checkbox).
* Renaming/removing a value cascades correctly: list renames rewrite `CustomValue`
  rows and `default_value`; renames/removals of a value used as a *parent key*
  cascade into every depending child; enumeration removal deactivates in-use
  values and destroys unused ones.
* Every change — and every rejected attempt — is written to a new append-only
  `dcf_config_audit_events` table inside the same transaction as the change.
  A project-scoped audit view lives in the settings tab; an admin-only global
  view is available at `/dcf_config_audit`.
* Admin kill-switch `manage_standard_custom_fields` (default on) can exclude
  standard `list`/`enumeration` fields from delegation. Optional
  `block_removal_when_used` setting hardens value removal.
* Adds one additive migration (the plugin's first). The settings-tab is added via
  `alias_method` (no `prepend`, no `Rails.configuration.to_prepare`). The existing
  admin-only API is untouched.

## 0.0.13

* **Redmine 7.0 compatibility.** Fix a `LoadError`/`NameError` on boot under
  Redmine 7.0 (Rails 8.1 / Zeitwerk). The plugin's patch files used
  `require_dependency '<app class>'`, a classic-autoloader idiom that no longer
  resolves for controllers under Zeitwerk. These are removed; the target classes
  are now autoloaded by referencing their constants, which continues to work on
  Redmine 5.x and 6.x.
* Adapt to Redmine 7.0's split of `ContextMenusController#issues` into the
  namespaced `ContextMenus::IssuesController#index`. `init.rb` prepends onto
  whichever controller the running version provides, and the context-menu filter
  now recognises both routings.
* Add a GitHub Actions workflow running the plugin specs against Redmine 7.0.

## 0.0.14

* **Fix `AssociationNotFoundError` on the project custom-field configuration
  tab (GitHub #13).** `FieldRelevance.relevant_fields` preloaded `:projects`
  and `:enumerations` from the `CustomField` STI base while the result set
  mixed `IssueCustomField` and `ProjectCustomField` records. Since `:projects`
  is a habtm defined only on `IssueCustomField`, the Rails 7 preloader (Redmine
  6+) — which groups records by concrete class and requires the association on
  each — raised `Association named 'projects' was not found on
  ProjectCustomField`, producing a 500 on the settings tab. The two field types
  are now queried separately so `:projects` is preloaded only where it exists,
  keeping the N+1 optimisation intact.

## 0.0.15

* Drag-and-drop value ordering on the project custom-field configuration
  page
* Edit key-value (enumeration) values the way Redmine's own Administration
  screen does.

## Unreleased

* **Bulk edit keeps the values of multiple depending fields.** Issues and time
  entries. No migration, no setting.
* **The context menu wizard offers and saves the fields the user may edit**, as
  Redmine's own bulk edit does.
* **The context menu wizard records its changes in the history of the issue and
  sends the notifications**, as Redmine's own bulk edit does.
* The fields of the context menu wizard stay on the screen of a phone.
* **An import sets the extended user fields the importing user may edit**, as it
  does for the other custom fields.
* Remove the unused route `/depending_custom_fields/options`.
* A depending field can be saved with any cache store, Memcached included.
* Project → Settings → Custom field configuration lists and opens the fields
  that the roles of the user show, as the issue page does.
* The page head carries the values of the fields the user can have on a form: not
  of fields that no role of the user shows and, on a site that requires a login,
  before the login only those of the registration form.
* **Fix HTTP 500 on Project → Settings next to plugins that prepend
  `project_settings_tabs`** (redmine_agile, redmine_contacts). The settings-tab
  patch used an `alias_method` chain; loaded after their prepend, the alias
  captured their method instead of core's and the page raised
  `NoMethodError (super: no superclass method 'project_settings_tabs')` for
  everyone allowed to open it. dcf + redmine_agile alone reproduces it on
  Redmine 7.0-stable-GEOxyz. The patch is now prepended (rule for all GEOxyz
  plugins since 2026-10-07: `prepend` on methods other plugins also patch).
  Behaviour is unchanged: the tab only with
  `:manage_project_custom_field_configuration`, admins always. The specs that
  required `alias_method` are updated. No migration, no new setting.
* **Fix HTTP 500 on Project → Settings next to redmine_custom_workflows**
  (`undefined method 'dcf_relevant_custom_fields'` in the tab partial).
  custom_workflows builds ProjectsController's helper module before this plugin
  loads, and the dcf_* helpers included into ProjectsHelper did not reach it.
  They are now also registered with `ProjectsController.helper`.
* New spec `spec/patches/projects_helper_patch_spec.rb` (tab per user kind,
  prepend structure, composition with another plugin's prepend in both load
  orders and applied twice) and a browser scenario
  `test/e2e/project_settings_tab.mjs` with screenshots in `docs/e2e/`.
* Add the GEOxyz devkit (`.codex/`). See `docs/REDMINE7-MIGRATION.md`.
* **Context menu stays open while the parent/child wizard panel is in use**
  (`assets/javascripts/context_menu_wizard.js`). Core hides `#context-menu` on
  every click that reaches `document`. The panel stops its own clicks, but a
  press that starts in the panel and is released outside it (selecting text, a
  slipped select) is dispatched by the browser as a click on `body`, past the
  panel: the menu vanished and the panel stayed on screen alone (also on
  Redmine 5.1). The panel now swallows such a click in the capture phase, and it
  closes itself whenever the menu is hidden or removed, so it is never left
  alone. Clicking outside both, hovering another menu item and Save behave as
  before. No change to core, no migration, no setting. Browser scenario
  `test/e2e/wizard_menu.mjs` (seed: Hardware/Model and Region/Site fields in
  `test/e2e/seed.rb`), before and after screenshots in `docs/e2e/`.
* **Wizard panel no longer closes the moment the pointer crosses the next menu
  item.** Moving diagonally from "Hardware (Parent)" toward the panel passed
  over "Software (Parent)" and `mouseover` closed the panel at once. It now
  closes after 300 ms on another menu element; entering the panel or returning
  to the item cancels it. A core submenu item (`li.folder`, not ours) still
  closes the panel immediately, because the panel (z-index 10000) sits where
  that submenu opens. Scenario steps 7a to 7e in `test/e2e/wizard_menu.mjs`.
* **A closed project no longer shows an empty Settings page to whoever may edit
  the project.** `:manage_project_custom_field_configuration` is a read
  permission and mapped `projects/settings`, which made that page a read action
  for every role. The permission no longer maps it; the page opens for whoever
  sees the tab there, in a closed project as well. No migration, no setting.
* **The pages of a field offer no change in a closed project.** They showed the
  forms, which the server refused on saving. The values, the default and the
  dependencies are still shown. No migration, no setting.
* On a narrow screen the table of the project settings tab and the values of a
  field scroll in their box, as core's wide lists do.
* The pages of a field, its dependencies and the audit log keep Settings marked
  in the project menu, and their title leads back to the settings tab. The
  audit log scrolls sideways on a narrow screen.
* **An import names an unknown extended user instead of leaving the field
  empty.** The row gets the error "is not included in the list". The import of
  time entries looks extended users up as the import of issues does.
* An issue whose extended user is deleted since can be changed again. A user
  that is added must still be one the form offers, through the form, bulk edit,
  the REST API and an import.
* **An extended user field says when the server checks its value**: only when it
  changes (the default, as before), or never. Also in the REST API as
  `value_check`. No migration.
* **The context menu wizard no longer writes a default value over the value of an
  issue.** A field with a default value opened on that default, so a save without
  a choice changed the issue. Every field now opens on "(No change)". No
  migration, no setting.
* The context menu wizard follows the colours of the Material theme, so it is
  readable in its dark mode.
* The issue list reads the users of its extended user columns with one query instead of
  one per cell. No migration, no setting.
