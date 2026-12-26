# frozen_string_literal: true

require_relative '../../../rails_helper'

RSpec.describe 'custom_fields/formats/_default_dependencies', type: :view do
  let(:parent_field) { build_stubbed_field('Country', %w[Belgium]) }
  let(:custom_field) { build_stubbed_field('City', %w[Ghent], 'Belgium' => %w[Ghent]) }

  def build_stubbed_field(name, values, dependencies = {})
    instance_double(CustomField, name: name, possible_values_options: values, value_dependencies: dependencies,
                                 default_value_dependencies: {}, multiple?: false)
  end

  # Core's own text: in a Redmine with only this plugin every header must exist
  { en: 'Default value', nl: 'Standaardwaarde' }.each do |locale, header|
    it "names the column of the default values in #{locale}" do
      I18n.with_locale(locale) do
        render partial: 'custom_fields/formats/default_dependencies',
               locals: { parent_field: parent_field, custom_field: custom_field }
      end

      headers = Nokogiri::HTML(rendered).css('thead th').map(&:text)
      expect(headers).to eq(['Country', header])
    end
  end
end
