require_relative '../rails_helper'

RSpec.describe ContextMenuWizardHelper do
  let(:helper_object) do
    Class.new do
      include ContextMenuWizardHelper
    end.new
  end

  describe '#render_custom_field' do
    let(:cf) { build_custom_field(id: 5, default_value: 'foo') }
    let(:issues) { [instance_double(Issue), instance_double(Issue)] }

    it 'injects the data-field-id attribute into the select tag' do
      allow(helper_object).to receive(:custom_field_tag_for_bulk_edit)
        .with('issue', cf, issues, nil)
        .and_return("<select name='cf'></select>")

      html = helper_object.render_custom_field(cf, issues)
      expect(html).to include("data-field-id='5'")
    end

    it 'opens one issue on its stored value, not on the default of the field' do
      issue = instance_double(Issue)
      allow(issue).to receive(:custom_field_value).with(cf).and_return('bar')
      expect(helper_object).to receive(:custom_field_tag_for_bulk_edit)
        .with('issue', cf, [issue], 'bar')
        .and_return("<select name='cf'></select>")

      helper_object.render_custom_field(cf, [issue])
    end
  end
end
