require 'rails_helper'

# The happy paths (list, show, create, update, delete) are covered on real
# records in spec/requests/depending_custom_fields_api_spec.rb. This file keeps
# the authentication and failure paths, now against the real controller.
RSpec.describe 'DependingCustomFields API', type: :request do
  let(:admin_headers) { { 'X-Redmine-API-Key' => User.find(1).api_key } }

  before { Setting.rest_api_enabled = '1' }

  after { Setting.clear_cache }

  describe 'authentication' do
    it 'requires login' do
      get '/depending_custom_fields.json'
      expect(response).to have_http_status(:unauthorized)
    end

    it 'answers 403 like Redmine core when the REST API is disabled' do
      Setting.rest_api_enabled = '0'
      get '/depending_custom_fields.json'
      expect(response).to have_http_status(:forbidden)
    end

    it 'denies non admin users' do
      user = dcf_create_user('plain')
      get '/depending_custom_fields.json', headers: { 'X-Redmine-API-Key' => user.api_key }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'GET /depending_custom_fields/:id' do
    it 'returns 404 when the field is missing' do
      get '/depending_custom_fields/0.json', headers: admin_headers
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)).to eq('errors' => ['Custom field not found'])
    end
  end

  describe 'POST /depending_custom_fields' do
    it 'returns the errors when the field is invalid' do
      expect {
        post '/depending_custom_fields.json',
             params: { custom_field: { name: '', type: 'IssueCustomField', field_format: 'list' } },
             headers: admin_headers
      }.not_to change { CustomField.count }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).not_to be_empty
    end
  end

  describe 'PUT /depending_custom_fields/:id' do
    it 'returns the errors when the update fails' do
      cf = IssueCustomField.create!(name: 'CF', field_format: 'list', possible_values: ['A'])
      put "/depending_custom_fields/#{cf.id}.json",
          params: { custom_field: { name: '' } },
          headers: admin_headers
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).not_to be_empty
      expect(cf.reload.name).to eq('CF')
    end
  end
end
