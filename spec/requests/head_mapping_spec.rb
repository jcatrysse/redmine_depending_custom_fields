# frozen_string_literal: true

require_relative '../rails_helper'

# The mapping of the depending fields in the page head.
RSpec.describe 'Mapping in the page head', type: :request do
  fixtures :users

  let!(:issue_field) { depending_field(IssueCustomField) }
  let!(:user_field) { depending_field(UserCustomField) }

  def depending_field(type)
    parent = dcf_list_field(type: type, values: %w[A B])
    child = dcf_list_field(type: type, format: 'depending_list', values: %w[a1 b1], parent: parent)
    dcf_set_dependencies(child, value_dependencies: { 'A' => %w[a1] })
  end

  def field_ids(path)
    get path
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body[/window\.DependingCustomFieldData = (.*);$/, 1]).keys.map(&:to_i)
  end

  def with_settings(settings)
    before = settings.keys.index_with { |name| Setting[name] }
    settings.each { |name, value| Setting[name] = value }
    yield
  ensure
    before.each { |name, value| Setting[name] = value }
  end

  def parent_of(field)
    CustomField.find(field.parent_custom_field_id)
  end

  def restrict(field, role = dcf_create_role)
    field.update!(visible: false, role_ids: [role.id])
  end

  describe 'before a required login' do
    let(:open_registration) { { login_required: '1', self_registration: '2', show_custom_fields_on_registration: '1' } }

    it 'holds the fields of the registration form' do
      with_settings(open_registration) { expect(field_ids('/login')).to eq([user_field.id]) }
    end

    it 'leaves out a user field that the registration form does not show' do
      user_field.update!(editable: false)
      with_settings(open_registration) { expect(field_ids('/login')).to be_empty }
      with_settings(open_registration.merge(show_custom_fields_on_registration: '0')) do
        user_field.update!(editable: true)
        expect(field_ids('/login')).to be_empty
        user_field.update!(is_required: true)
        expect(field_ids('/login')).to be_empty
        parent_of(user_field).update!(is_required: true)
        expect(field_ids('/login')).to eq([user_field.id])
      end
    end

    it 'holds nothing without a registration' do
      with_settings(open_registration.merge(self_registration: '0')) { expect(field_ids('/login')).to be_empty }
    end
  end

  it 'holds the visible fields for a visitor of a site without a required login' do
    with_settings(login_required: '0') do
      expect(field_ids('/login')).to contain_exactly(issue_field.id, user_field.id)
      restrict(issue_field)
      expect(field_ids('/login')).to eq([user_field.id])
    end
  end

  it 'holds a user field that is not visible only for a visitor who can register with it' do
    user_field.update!(visible: false)
    { '0' => [issue_field.id], '2' => [issue_field.id, user_field.id] }.each do |registration, ids|
      with_settings(login_required: '0', self_registration: registration, show_custom_fields_on_registration: '1') do
        expect(field_ids('/login')).to match_array(ids)
      end
    end
  end

  it 'leaves out a field whose parent no role of the user shows' do
    restrict(parent_of(issue_field))
    with_settings(login_required: '0') { expect(field_ids('/login')).to eq([user_field.id]) }
  end

  it 'holds the fields that a role of the user shows, and every field for an administrator' do
    role = dcf_create_role
    user = dcf_create_user('head-reader')
    dcf_add_member(user, dcf_create_project, role)
    user_field.update!(visible: false)

    { dcf_create_role => [user_field.id], role => [issue_field.id, user_field.id] }.each do |shown_to, ids|
      restrict(issue_field, shown_to)
      allow(User).to receive(:current).and_return(User.find(user.id))
      expect(field_ids('/projects')).to match_array(ids)
      allow(User).to receive(:current).and_return(dcf_admin)
      expect(field_ids('/projects')).to contain_exactly(issue_field.id, user_field.id)
    end

    user_field.update!(editable: false)
    allow(User).to receive(:current).and_return(User.find(user.id))
    expect(field_ids('/projects')).to eq([issue_field.id])
  end
end
