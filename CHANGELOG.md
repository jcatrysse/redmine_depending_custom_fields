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

## 0.1.0

The dependency editor and the support for large lists. No migration, one new
setting (the maximum stored size of project changes).

* Added: Choosing the field itself or one of its dependent fields as 'Depends on' is refused (form error, HTTP 422 in the APIs).
* Added: The admin form warns about fields that are part of an existing circular dependency; such fields are treated as independent until the cycle is fixed.
* Added: Size validation against MySQL/MariaDB TEXT limits for List, Key/Value list and both depending formats; nothing is truncated anymore.
* Added: Rake tasks redmine:depending_custom_fields:report_sizes and redmine:depending_custom_fields:widen_core_columns (opt-in, dry run by default, CONFIRM=1 to apply).
* Added: A database storage usage line on the custom field form and project pages at 90 percent of the column limit.
* Added: Hints are announced to screen readers.
* Added: The value you last picked for each parent value comes back when you switch the parent back, also after the form refreshes.
* Added: A dependency editor replaces the checkbox matrix on the admin custom field form and on the project dependency page: collapsible sections per parent value, search, check or uncheck all shown, filters for values without links, counters, per-parent defaults inside each section and inactive values shown and kept.
* Added: CSV import of links (paste or file, preview with per-line errors, merge or replace, undo) and CSV export from the editor, with optional spreadsheet formula protection; 'Add missing child values' for List (depending) fields on the admin form.
* Added: The CSV import of Key/Value list fields also accepts #<id> cells (the number of a value); the export writes #<id> for values whose name is ambiguous, so the file imports again unchanged.
* Added: A save is refused when someone else changed the dependency mapping after the page was opened; the editor then shows the current version and your version (use, keep or export yours).
* Added: Search on the project values page for fields with more than 25 values, and pagination for fields with more than 500 values.
* Added: Sort A-Z / Sort Z-A buttons on the project values page; members with 'Manage custom fields' get the new action automatically.
* Added: Page-scoped save of Key/Value list values on paginated or filtered pages, with a warning before leaving unsaved changes.
* Added: Plugin setting for the maximum stored size of changes made in project settings (default 2,048 KiB).
* Changed: Stored values that no longer fit the parent are accepted on save until the parent changes; other values of a multi-value field can still be added or removed.
* Changed: Issue copies (single copy, bulk copy, project copy) keep such values when copied unchanged; project copy no longer skips those issues.
* Changed: On issues and projects, a parent field change is now refused while a dependent field that you cannot edit (read-only by workflow or hidden for your role) holds a value the new parent value does not allow (HTTP 422 in the REST API). A dependent field you can see reports is invalid; for one you cannot see, the error is shown on the parent field without naming it (or as a general error when you cannot see the parent field either or its value did not change). Other objects, except time entries, already refused such changes.
* Changed: The 'Depends on' select no longer offers the field's own dependent fields.
* Changed: Audit before/after values above 16 KB are stored shrunk with payload_truncated, payload_bytes and payload_sha256 of the full value.
* Changed: Dependent fields are never disabled. Disallowed options are hidden and disabled, and a hint under the field names the parent field.
* Changed: In bulk edit and the context-menu wizard, choosing a parent value keeps '(No change)' available on dependent fields; a per-parent default is preselected with a visible hint; a dependent field is cleared automatically only when the parent is '(none)' or its value allows nothing. Setting the parent back to '(No change)' restores the previous choice.
* Changed: The context-menu wizard opens every field on '(No change)'; saving without choosing changes nothing (it used to write the root field's default).
* Changed: Per-parent defaults are filled in on new records that are no copy and when the parent changes; they are no longer filled into empty fields of existing records when the form opens.
* Changed: Dependent fields whose parent is read-only on the form or not available for the tracker are filtered by the stored parent value and may be hidden when 'Hide when no valid options' is set.
* Changed: Dependent fields whose parent you cannot see are no longer filtered in the browser and the page no longer contains that parent's mapping; the server still validates them.
* Changed: 'Hide when no valid options' hides the field with its label while the parent offers no options, only on single-record forms, never while a stored non-matching value is shown and never in bulk edit.
* Changed: The context menu hides only dependent fields available for the selected issues and their parents; parents of unavailable fields come back with their full list; fields whose parent was deleted or that are part of a circular configuration show as plain lists.
* Changed: Context-menu responses include dependency data for the wizard fields and can be larger for very big mappings.
* Changed: The change event fires only when a value really changes; listen to the new dcf:updated event for option changes (see README Integration).
* Changed: Fields rendered without Redmine's custom field helpers are no longer filtered in the browser (see README Integration); the server still validates them.
* Changed: Without JavaScript, Key/Value list (depending) fields show all active values; the server still rejects invalid combinations.
* Changed: A required dependent field that is part of or below a circular configuration, depends on itself or depends on a field of another type or of a format it cannot depend on now needs a value like any required field, also in the REST API, email and imports (up to 0.0.16 a blank value was accepted while the stored parent allowed nothing for it).
* Changed: A blank required radio-style dependent field whose parent value offers options now needs a value on every save of the issue form, also when only a note is added, as a required drop-down already does.
* Changed: The admin form sends the dependency mapping as one field (custom_field[dependencies_json]) and is submitted as multipart/form-data while the editor is active.
* Changed: Saving the admin form without touching the dependencies leaves the stored mapping unchanged.
* Changed: Changing the parent field in the admin form removes links that do not match the new parent's values.
* Changed: The default value field stays visible until a parent field is chosen.
* Changed: Editor saves store defaults as one value for single-value fields and as a list for multi-value fields and normalize the order; API GET output can change after an editor save. The JSON API itself is unchanged.
* Changed: The dependency editors need JavaScript. Without it the admin form keeps the mapping unchanged and the project page disables Save.
* Changed: Links to values that no longer exist are reported by the editor and removed at the next editor save; project audit rows count them.
* Changed: Project dependency audit rows store a compact summary (counts, samples, SHA-256 of the mapping); sort and reorder audit rows store the SHA-256 of the order. The source and import details are reported by the browser and are informational.
* Changed: Drag-and-drop ordering is offered only for unfiltered lists with at most 500 values; redirects keep the search and the page; 'Show usage' reports exact counts.
* Changed: Values added or renamed in project settings are limited to 255 characters, and project-settings changes cannot grow a field beyond the new storage setting.
* Changed: The project dependency page shows the global/shared field warning, and a notice instead of the editor when the parent field is not available in the project or no longer exists.
* Changed: The admin form asks for confirmation before a format change that would discard unsaved dependency edits, warns before leaving with unsaved edits, and now places the dependency editor after 'Hide when no valid options' and the edit style.
* Changed: On the admin form of a List (depending) field without values yet, the dependency editor offers the CSV import (not the export) with 'Add missing child values' ticked, so a new field can be filled from a file.
* Changed: In bulk edit and the context-menu wizard, required dependent fields offer no '(none)', as in Redmine, and are not cleared when the parent is set to '(none)' or to a value that allows nothing; an issue whose required dependent field keeps a value the new parent value does not allow is not saved (is invalid), one where that field is blank is saved.
* Changed: In project settings, saving the dependencies (replace imports included) and sorting the values of a field shared with other projects or global need the confirmation checkbox, as rename and removal do; scripts post confirm=1.
* Changed: The context menu holds only the wizard entry; the wizard loads its fields when you open it, shows a loading text meanwhile and a short message when they cannot be loaded, and closes with Escape or its Cancel button.
* Changed: Copying a Key/Value list (depending) field starts the copy without links, because the links of the source name the source field's entries; link the copy's entries in the editor.
* Changed: In project settings, a change refused by the maximum stored size of the plugin settings names that size in KiB and explains that a field already larger than it may keep its size but not grow.
* Changed: A required dependent field whose parent value allows no value says that it stays empty and that the form can still be saved.
* Changed: The refusal caused by a dependent field you cannot see suggests keeping the current value or asking someone who can see all fields, and the wizard load error says that clicking the entry again retries.
* Changed: The context-menu wizard starts loading its fields when the pointer rests on its entry or the entry has the keyboard focus, so it usually opens at once; a click while they load waits for them, and nothing is loaded when the pointer only passes over an entry.
* Fixed: Key/Value list (depending): a disallowed new value gives one error instead of two, and the edit form no longer shows the stored value twice.
* Fixed: On MySQL/MariaDB, a value list or dependency mapping that is too large gives a clear validation error (HTTP 422 in the APIs, audited error in project settings) instead of an internal error or silent truncation.
* Fixed: A large mapping save on widened MySQL columns no longer rolls back because its audit row overflowed.
* Fixed: Error messages in project settings no longer interpret HTML in field names.
* Fixed: Stored values that do not match an unchanged parent stay selected, marked and saved instead of being removed silently on the next save; switching the parent back restores them.
* Fixed: Required radio-style dependent fields can be cleared.
* Fixed: No more browser errors with circular configurations.
* Fixed: The wizard reports server errors and stays open.
* Changed: The dependency mapping is no longer part of every page; a form holds the values of its own fields.
* Fixed: The context-menu wizard offers only fields you may edit on every selected issue; a field that is read-only for you on one of them is no longer shown (its value was not saved), and neither are the dependent fields below it.
* Fixed: Unticking every link clears the mapping; parent values containing [ or ] and mappings with more than about 4,000 links can be saved (admin form and project settings).
* Fixed: Links to inactive Key/Value list entries are kept on admin saves.
* Fixed: Correcting a failed dependency save in project settings and saving again no longer reports a conflict.
* Fixed: On MySQL/MariaDB, renaming a list value in project settings rewrites only the values stored exactly as that value, no longer those that differ only in case, accents or trailing spaces, and the usage counts of a rename or removal are exact.
* Fixed: On time entries, a parent field change is refused while a dependent field you cannot see holds a value the new parent value does not allow, on every supported Redmine version (Redmine 6.1 and 7.0 no longer check fields you cannot see); as on issues and projects, the error is shown on the parent field without naming that field, or as a general error when you cannot see the parent field either or its value did not change. This also applies to time entry bulk edit, the time entry context menu and REST updates (HTTP 422).
* Fixed: On Redmine 5.1 and 6.0, a time entry whose dependent field you can see under a parent field hidden for your role can be saved again while that parent is unchanged.
* Fixed: Imports and email accept labels of multi-value dependent fields that contain a comma (the longest label is matched first, as Redmine does), and an Extended user import cell such as '42 Jane Roe' no longer selects the user with id 42.
* Fixed: A project copy keeps the values of dependent fields that no longer fit an unchanged parent value, as an issue copy does.
* Fixed: In project settings, removing the default value of a Key/Value list also clears the default, an entry name longer than 60 characters is refused with a clear message, a list with a value stored twice can be reordered by drag and drop, the dependency page works with a standard parent field while standard fields are not managed in projects, and a closed project is called closed or archived.
* Fixed: The context-menu wizard saves a value named 'none', records its changes in the issue history and sends notifications as bulk edit does, is offered only when you may edit the selected issues for their trackers, and lists each error once with the numbers of its issues.
* Fixed: Dependent fields are indented on the correct side in right-to-left languages, and the dependency editor hides its toolbar while there are no values to link.
* Fixed: An Extended user field created through the API without show_active lists active users, as a field created in the administration does.
* Fixed: The project and administration audit logs show translated actions, statuses and refusal texts instead of internal keys and technical sizes; the stored entries are unchanged.
* Fixed: On Redmine 6.0 and later, the context-menu wizard entries show the submenu arrow of Redmine's own entries.
* Fixed: In the dependency editor, a parent value with links opens in the Linked view when the field has more child values than one page shows, and the check and uncheck buttons stay together.
* Fixed: Project settings show counts with thousands separators, page subtitles without extra parentheses, the values table left-aligned and without an empty drag column, the two sort buttons as one group, and say when drag and drop is not available for a large field.
* Fixed: Hints under dependent fields line up with their indented field on issue forms, in bulk edit and in the context-menu wizard, and the wizard has more space between fields and bold field names.
* Fixed: A new issue, time entry or project form shown again after a refused save keeps a dependent field you left blank instead of filling in its default value.
* Fixed: The confirmation panel in project settings shows its heading beside the warning icon and in the normal text color.
* Deprecated: DependingCustomFields.setup and requestSetup (aliases of DependingCustomFields.init) and CustomFieldVisibility; kept at least throughout 0.1.x, removable no earlier than 0.2.0.
* Deprecated: Posting value_dependencies / default_value_dependencies as nested params to the project dependency page; send dependencies_json (accepted throughout 0.1.x, removed no earlier than 0.2.0). The admin safe attributes value_dependencies and default_value_dependencies remain permanently.
* Removed: QueryCustomFieldColumnPatch (it had no effect on any supported Redmine version).
* Removed: window.DependingCustomFieldData, window.ContextMenuWizardConfig, MappingBuilder, ParentMenuBuilder, the after_custom_field_save dispatch, data-depending-* attributes, depending_cf_N ids, the hidden mirror inputs and the data-field-id attribute.
* Removed: Partials custom_fields/formats/_dependencies_matrix and _default_dependencies, CSS classes .dependencies-matrix*, .dependencies-defaults* and .dcf-dependencies-matrix, locale key text_dependency_matrix_help.
* Changed: The confirmation panel of a value rename or removal in project settings no longer names dependent fields you cannot see (not used in the project or hidden for your role); they are only counted.
* Changed: Versions, users, groups and documents no longer name a dependent field you cannot see in the error of a save; as on issues, projects and time entries, the error is shown on the parent field, or as a general error when you cannot see the parent field either or its value did not change.
* Changed: The project dependency page names the parent field and sends its values only when you can see that field (used in the project and visible for your role), and the audit summary of a refused project settings change no longer holds the id of a dependent field you cannot see.
* Changed: Extended user fields offer and list in filters only the users you may see (role setting Users visibility); administrators see every user, and a stored value is kept.
* API: The response shape is unchanged. New HTTP 422 reasons: circular parent and MySQL oversize; on core issue and project updates, a parent change blocked by a dependent field you cannot edit.
* Upgrade notes: On issues and projects a parent change is now refused while a dependent field you cannot edit holds a value the new parent value does not allow; this also applies to bulk edit, the context-menu wizard, email and REST updates. A new issue, a new project or a copy gets the default value of a dependent field you cannot edit, and so does an issue moved to a tracker or project where that field was not available; the save is refused when the parent value does not allow that default, and a project copy skips such an issue. Ask someone who may edit that field to change or clear it first, or an administrator to fix a default value the parent value does not allow.
* Upgrade notes: On MySQL servers running without strict mode, saves that used to be truncated silently are now refused. Core List and Key/Value list fields are checked too. The plugin never alters core tables; widening is an explicit rake task and running Redmine processes keep the old limit until restarted. Run report_sizes once after upgrading: fields reported CORRUPT or SUSPECT were truncated earlier and need their values restored from a backup.
* Upgrade notes: Restart Redmine. If automatic plugin asset mirroring (5.1) or redmine_detect_update (6.x/7.0) is disabled or assets are baked into an image, run rake redmine:plugins:assets (5.1) or rake assets:precompile (6.x/7.0). Reload open browser tabs. The cache key depending_custom_fields/mapping is no longer used; before downgrading to an earlier version on a persistent cache store, run bin/rails runner -e production "Rails.cache.delete('depending_custom_fields/mapping')" once.
* Upgrade notes: Links dropped by earlier versions (inactive Key/Value entries) cannot be restored. Links stored under parent values containing [ or ] were saved under corrupted keys by earlier versions; the editor lists them as orphans and they must be re-linked once. Copied Key/Value list (depending) fields made by earlier versions keep links to the source field's entries (no remap); they show as orphans and are removed at the first editor save. Reverse proxies may limit request bodies (nginx client_max_body_size is 1 MB by default): raise it for very large mappings. On PostgreSQL and SQLite, changes from project settings are limited by the new storage setting; the administration and the API are not. Restart Redmine after upgrading (new asset files).
* Upgrade notes: Members whose role has the permission 'Manage custom fields' (manage_project_custom_field_configuration) can now sort values A-Z/Z-A; the new action is granted without a role change.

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
* **The context menu wizard opens one issue on its own values.** It showed "(No
  change)" there as well; more issues still open on "(No change)". Only what you
  change is saved. No migration, no setting.
* **An error on saving is shown in the context menu wizard**, not in an alert.
* A context menu wizard that would end outside the window moves back into it, so
  its buttons stay in sight.
* The context menu wizard follows the colours of the Material theme, so it is
  readable in its dark mode.
* Removing a value nobody uses asks one question in the project settings. On a
  shared or global field, and for a value that dependencies name, the browser
  asked first and the confirmation panel asked again.
* The confirmation panel in the project settings names the value it removes, or
  the old and the new name of a rename, and has a **Cancel** link, which changes
  nothing.
