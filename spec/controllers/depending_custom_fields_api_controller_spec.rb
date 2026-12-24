require_relative '../rails_helper'

RSpec.describe DependingCustomFieldsApiController, type: :controller do
  render_views

  describe '#index' do
    before do
      CustomField.delete_all
      @cf1 = CustomField.create!(name: 'Field 1', field_format: 'list', type: 'IssueCustomField', possible_values: ['a'])
      @cf2 = CustomField.create!(name: 'Field 2', field_format: 'list', type: 'IssueCustomField', possible_values: ['b'])
    end

    def count_queries(on: '')
      queries = 0
      callback = lambda do |*_, payload|
        next if payload[:name] =~ /SCHEMA|CACHE/ || payload[:sql].exclude?(on)
        queries += 1
      end
      ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
        yield
      end
      queries
    end

    # On the custom field tables: other plugins add queries of their own to a request.
    it 'limits the number of queries when returning multiple fields' do
      expect(count_queries(on: 'custom_field') { get :index }).to be_between(1, 5)
    end

    it 'does not query more when returning more fields' do
      get :index # fills the caches a first request fills
      for_two = count_queries { get :index }
      3.times do |i|
        CustomField.create!(name: "More #{i}", field_format: 'list', type: 'IssueCustomField', possible_values: ['a'])
      end
      for_five = count_queries { get :index }

      expect(response.parsed_body.size).to eq(5)
      expect(for_five).to eq(for_two)
    end
  end

  describe '#custom_field_class' do
    before do
      stub_const('IssueCustomField', Class.new)
      stub_const('UserCustomField', Class.new)
      stub_const('TimeEntryCustomField', Class.new)
      stub_const(
        'DependingCustomFieldsApiController::CUSTOM_FIELD_CLASS_MAP',
        {
          'IssueCustomField' => IssueCustomField,
          'UserCustomField' => UserCustomField,
          'TimeEntryCustomField' => TimeEntryCustomField
        }
      )
    end

    it 'returns the class when allowed for list format' do
      controller.params = { custom_field: { type: 'UserCustomField', field_format: 'list' } }
      expect(controller.send(:custom_field_class)).to eq(UserCustomField)
    end

    it 'returns the class when allowed for enumeration format' do
      controller.params = { custom_field: { type: 'TimeEntryCustomField', field_format: 'enumeration' } }
      expect(controller.send(:custom_field_class)).to eq(TimeEntryCustomField)
    end

    it 'falls back when type is not allowed for the format' do
      controller.params = { custom_field: { type: 'UserCustomField', field_format: 'enumeration' } }
      expect(controller.send(:custom_field_class)).to eq(CustomField)
    end

    it 'falls back when constant is unknown' do
      controller.params = { custom_field: { type: 'UnknownClass', field_format: 'list' } }
      expect(controller.send(:custom_field_class)).to eq(CustomField)
    end
  end
end
