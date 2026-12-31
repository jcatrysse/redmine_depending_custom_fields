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

  # The parent entries of the menu and the fields their panels offer.
  def wizard(issues = [issue])
    get '/issues/context_menu', params: { ids: issues.map(&:id) }
    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    [html.css('li.cf-parent').map { |entry| entry.text.strip },
     html.css('form.cf-wizard-form span.field-description').map(&:text)]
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

  # A field with a default value opens on '(no change)' too, so a save without
  # a choice writes nothing.
  describe 'a save without a choice, on a field with a default value' do
    # The value every select of the wizard opens on, as a browser posts it.
    def opened(issues)
      get '/issues/context_menu', params: { ids: issues.map(&:id) }
      Nokogiri::HTML(response.body).css('form.cf-wizard-form select').to_h do |select|
        chosen = select.css('option[selected]').map { |option| option['value'].to_s }
        chosen = chosen.first || select.at_css('option')['value'].to_s unless select['multiple']
        [select['data-field-id'].to_i, chosen]
      end
    end

    def save(values, issues)
      post '/depending_custom_fields/save',
           params: { issue_ids: issues.map(&:id).join(','), issue: { custom_field_values: values.transform_keys(&:to_s) } }
      expect(response).to have_http_status(:ok)
    end

    def stored(target, fields = [parent, child])
      fields.map { |field| Issue.find(target.id).custom_field_value(field) }
    end

    before { parent.update!(default_value: 'B') }

    it 'keeps the value of one issue' do
      target = dcf_real_issue(project, parent => 'A', child => '')
      save(opened([target]), [target])

      expect(stored(target)).to eq(['A', ''])
      expect(target.journals.count).to eq(0)
    end

    it 'keeps the value of a dependent field, also one with multiple values' do
      multiple = dcf_list_field(format: 'depending_list', name: 'Wizard multiple', values: %w[m1 m2 m3], parent: parent, multiple: true)
      dcf_set_dependencies(multiple, value_dependencies: { 'A' => %w[m1 m2], 'B' => %w[m3] })
      target = dcf_real_issue(project.reload, parent => 'A', child => 'a1', multiple => %w[m1 m2])
      values = opened([target])
      expect(values).to eq(parent.id => '', child.id => '', multiple.id => [])

      save(values, [target])
      expect(stored(target, [parent, child, multiple])).to match(['A', 'a1', match_array(%w[m1 m2])])
    end

    it 'keeps the values of several issues, an empty one included' do
      issues = [%w[A a1], %w[B b1], ['', '']].map { |one, two| dcf_real_issue(project, parent => one, child => two) }
      save(opened(issues), issues)

      expect(issues.map { |target| stored(target) }).to eq([%w[A a1], %w[B b1], ['', '']])
    end
  end
end
