# frozen_string_literal: true

require_relative '../rails_helper'

# The project configuration shows the fields that the roles of the user show.
RSpec.describe 'Project custom field configuration of role-restricted fields', type: :request do
  fixtures :users

  let(:project) { dcf_create_project }
  let(:manager) { dcf_manager(project) }
  let(:parent) { dcf_list_field(name: 'Open parent', values: %w[A B]) }
  let(:child) { depending_on(parent, 'Restricted child') }
  let(:tab) { settings_project_path(project, tab: 'custom_field_configuration') }

  before { allow(User).to receive(:current).and_return(manager) }

  def depending_on(field, name)
    child = dcf_list_field(format: 'depending_list', name: name, values: %w[a1 b1], parent: field)
    dcf_set_dependencies(child, value_dependencies: { 'A' => %w[a1], 'B' => %w[b1] })
  end

  def restrict(field, roles: [dcf_create_role])
    field.update!(visible: false, role_ids: roles.map(&:id))
  end

  def audit(field)
    RedmineDependingCustomFields::AuditRecorder.new(project: project, field: field, user: dcf_admin)
                                               .record_success!(action: 'add_value', summary: 'Added')
  end

  it 'leaves a restricted field out of the tab' do
    parent
    restrict(child)
    get tab
    expect(response.body).to include('Open parent')
    expect(response.body).not_to include('Restricted child')
  end

  it 'answers not found on every page and change of a restricted field' do
    restrict(child)
    get custom_field_configuration_field_path(project, child)
    expect(response).to have_http_status(:not_found)
    get custom_field_configuration_field_dependencies_path(project, child)
    expect(response).to have_http_status(:not_found)
    post custom_field_configuration_add_value_path(project, child), params: { value: 'c1' }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include('Restricted child')
    expect(child.reload.possible_values).to eq(%w[a1 b1])
  end

  it 'offers no dependencies of a field whose parent is restricted' do
    child
    restrict(parent)
    path = custom_field_configuration_field_dependencies_path(project, child)
    [tab, custom_field_configuration_field_path(project, child)].each do |page|
      get page
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Restricted child')
      expect(response.body).not_to include(path)
    end
    get path
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).not_to include('Open parent')
  end

  it 'does not name a restricted dependent field in the confirmation of a change' do
    restrict(child)
    patch custom_field_configuration_rename_value_path(project, parent),
          params: { old_value: 'A', new_value: 'A2',
                    state_hash: RedmineDependingCustomFields::BaseService.state_hash(parent) }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include('dcf-confirm-panel')
    expect(response.body).not_to include('Restricted child')
  end

  it 'leaves a restricted field out of the audit log and keeps the rows without a field' do
    restrict(child)
    [parent, child].each { |field| audit(field) }
    RedmineDependingCustomFields::ConfigAuditEvent.create!(project_id: project.id, action: 'other',
                                                           status: 'success', custom_field_name: 'No field')
    get custom_field_configuration_audit_path(project)
    expect(response.body).to include('Open parent', 'No field')
    expect(response.body).not_to include('Restricted child')
  end

  it 'shows a restricted field to a role that sees it and to an administrator' do
    restrict(child, roles: manager.roles_for_project(project))
    [manager, dcf_admin].each do |user|
      allow(User).to receive(:current).and_return(user)
      get tab
      expect(response.body).to include('Restricted child')
      get custom_field_configuration_field_dependencies_path(project, child)
      expect(response).to have_http_status(:ok)
    end
  end
end
