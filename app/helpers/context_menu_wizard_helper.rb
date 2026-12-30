module ContextMenuWizardHelper
  # Core's bulk tag of +cf+ for the selected +issues+ (the format's
  # bulk_edit_tag adds the data-dcf-* bulk attributes). One issue opens on its
  # stored value, never on the default of the field; for more issues the value
  # is nil, so every wizard field, the root included, opens on '(no change)'.
  def render_custom_field(cf, issues)
    value = issues.one? ? issues.first.custom_field_value(cf) : nil
    custom_field_tag_for_bulk_edit('issue', cf, issues, value)
  end
end
