# frozen_string_literal: true

require_relative '../rails_helper'

# The wizard entries of the issue context menu name the fields the save writes.
RSpec.describe 'Context menu wizard fields', type: :request do
  fixtures :users

  let(:project) do
    project = dcf_create_project
    project.enabled_module_names = %w[issue_tracking]
    project
  end
  let(:role) { dcf_create_role(permissions: [:view_issues, :edit_issues]) }
  let(:user) do
    member = dcf_create_user("wizard-#{SecureRandom.hex(3)}")
    dcf_add_member(member, project, role)
    member
  end
  let(:parent) { dcf_list_field(name: 'Wizard parent', values: %w[A B]) }
  let(:child) do
    field = dcf_list_field(format: 'depending_list', name: 'Wizard child', values: %w[a1 b1], parent: parent)
    dcf_set_dependencies(field, value_dependencies: { 'A' => %w[a1], 'B' => %w[b1] })
  end
  let!(:issue) { dcf_real_issue(project, parent => 'A', child => 'a1') }

  before { allow(User).to receive(:current).and_return(user) }

  def read_only_rule(field, status_id: issue.status_id)
    WorkflowPermission.create!(tracker_id: issue.tracker_id, old_status_id: status_id,
                               role_id: role.id, field_name: field.id.to_s, rule: 'readonly')
  end

  # The parent entries of the menu and the fields the wizard they open offers.
  def wizard(issues = [issue])
    get '/issues/context_menu', params: { ids: issues.map(&:id) }
    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    entries = html.css('li.cf-parent')
    names = entries.flat_map do |entry|
      get entry['data-wizard-url'], params: { parent_id: entry['data-parent-id'], ids: entry['data-issue-ids'].split(',') }
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML(response.body).css('form.cf-wizard-form .field-description').map { |name| name.text.strip }
    end
    [entries.map { |entry| entry.text.strip }, names]
  end

  it 'offers a parent field with its dependent fields' do
    expect(wizard).to eq([['Wizard parent'], ['Wizard parent', 'Wizard child']])
  end

  it 'leaves out a dependent field that is read-only for the user' do
    read_only_rule(child)
    expect(wizard).to eq([['Wizard parent'], ['Wizard parent']])
  end

  it 'has no entry for a parent field that is read-only for the user' do
    read_only_rule(parent)
    expect(wizard).to eq([[], []])
  end

  it 'leaves out a field that is read-only on one of the selected issues' do
    other = dcf_real_issue(project, parent => 'A', child => 'a1')
    status = IssueStatus.create!(name: "Other-#{SecureRandom.hex(3)}", is_closed: false)
    Issue.where(id: other.id).update_all(status_id: status.id)
    read_only_rule(child, status_id: status.id)

    expect(wizard).to eq([['Wizard parent'], ['Wizard parent', 'Wizard child']])
    expect(wizard([issue, other])).to eq([['Wizard parent'], ['Wizard parent']])
  end
end
