require 'rails_helper'

RSpec.describe 'DependingCustomFields API cache', type: :request do
  let(:headers) { { 'X-Redmine-API-Key' => User.find(1).api_key } }

  before do
    Setting.rest_api_enabled = '1'
    @events = []
    @subscriber = ActiveSupport::Notifications.subscribe('cache_delete.active_support') do |*args|
      event = ActiveSupport::Notifications::Event.new(*args)
      @events << event.payload[:key]
    end
  end

  after do
    ActiveSupport::Notifications.unsubscribe(@subscriber)
    Setting.clear_cache
  end

  # The test cache store is a null store, which does not instrument delete_matched.
  def spy_on_delete_matched
    allow(Rails.cache).to receive(:delete_matched).and_call_original
  end

  it 'clears cache on create' do
    spy_on_delete_matched
    post '/depending_custom_fields',
         params: { custom_field: { name: 'CF', type: 'IssueCustomField', field_format: 'depending_list', possible_values: ['A', 'B'] } },
         headers: headers
    expect(response).to have_http_status(:created)
    expect(@events).to include('depending_custom_fields/mapping')
    expect(Rails.cache).to have_received(:delete_matched).with('dcf/*')
  end

  it 'clears cache on update' do
    cf = IssueCustomField.create!(name: 'CF', field_format: 'depending_list', possible_values: ['A'])
    @events.clear
    spy_on_delete_matched
    put "/depending_custom_fields/#{cf.id}",
        params: { custom_field: { possible_values: ['A', 'B'] } },
        headers: headers
    expect(response).to have_http_status(:ok)
    expect(@events).to include('depending_custom_fields/mapping')
    expect(Rails.cache).to have_received(:delete_matched).with('dcf/*')
  end
end
