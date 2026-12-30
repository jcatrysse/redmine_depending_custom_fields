# frozen_string_literal: true

require_relative '../rails_helper'

# The values of a depending field come with the field, in the form that shows it.
RSpec.describe 'Mapping in the page head', type: :request do
  fixtures :users

  let(:parent) { dcf_list_field(name: 'Head parent', values: ['Head parent value']) }

  before do
    child = dcf_list_field(format: 'depending_list', name: 'Head child', values: ['Head child value'], parent: parent)
    dcf_set_dependencies(child, value_dependencies: { 'Head parent value' => ['Head child value'] })
  end

  it 'is on no page, before the login and for an administrator' do
    ['/login', '/projects'].zip([User.anonymous, dcf_admin]).each do |path, user|
      allow(User).to receive(:current).and_return(user)
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('depending_custom_fields')
      expect(response.body).not_to include('Head parent value')
      expect(response.body).not_to include('Head child value')
    end
  end
end
