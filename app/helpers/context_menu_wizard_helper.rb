module ContextMenuWizardHelper
  # Opens on '(no change)', never on the default of the field: a save would write
  # it over the value of the issue.
  def render_custom_field(cf, issues)
    html = custom_field_tag_for_bulk_edit('issue', cf, issues, nil)
    html.sub(/<select/, "<select data-field-id='#{cf.id}'").html_safe
  end
end
