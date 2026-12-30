module ContextMenuWizardHelper
  # One issue opens on its stored value, more issues on '(no change)', never on
  # the default of the field.
  def render_custom_field(cf, issues)
    value = issues.one? ? issues.first.custom_field_value(cf) : nil
    html = custom_field_tag_for_bulk_edit('issue', cf, issues, value)
    html.sub(/<select/, "<select data-field-id='#{cf.id}'").html_safe
  end
end
