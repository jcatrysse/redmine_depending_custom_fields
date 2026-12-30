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

  describe 'the values the panel opens on' do
    before { CustomField.find(parent.id).update!(default_value: 'B') }

    def panel(issues, entry = parent)
      get '/issues/context_menu', params: { ids: issues.map(&:id) }
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML(response.body).at_css(%(form.cf-wizard-form[data-parent-id="#{entry.id}"]))
    end

    def selected(form)
      form.css('select').map { |select| select.css('option[selected]').pluck('value') }
    end

    # What a browser submits: a single select without a selected option sends its first.
    def save(form)
      entries = form.css('input[type=hidden]').map { |input| [input['name'], input['value'].to_s] }
      form.css('select').each do |select|
        chosen = select.css('option[selected]')
        chosen = [select.at_css('option')] if chosen.empty? && !select['multiple']
        chosen.each { |option| entries << [select['name'], option['value'].to_s] }
      end
      post '/depending_custom_fields/save', params: URI.encode_www_form(entries)
      expect(response).to have_http_status(:ok)
    end

    def stored(target)
      target.reload
      [parent, child].map { |field| target.custom_field_value(field).to_s }
    end

    it 'are those of the one issue, for the dependent field as well, and a save changes nothing' do
      form = panel([issue])
      expect(selected(form)).to eq([%w[A], %w[a1]])

      expect { save(form) }.not_to change(Journal, :count)
      expect(stored(issue)).to eq(%w[A a1])
    end

    it 'are (No change) for an empty field of one issue, whatever its default' do
      empty = dcf_real_issue(project.reload, parent => '', child => '')
      form = panel([empty])
      expect(selected(form)).to eq([[''], ['']])

      expect { save(form) }.not_to change(Journal, :count)
      expect(stored(empty)).to eq(['', ''])
    end

    it 'are (No change) for issues with different values, and a save changes nothing' do
      issues = [issue, dcf_real_issue(project.reload, parent => 'B', child => 'b1')]
      form = panel(issues)
      expect(selected(form)).to eq([[], []])

      expect { save(form) }.not_to change(Journal, :count)
      expect(issues.map { |target| stored(target) }).to eq([%w[A a1], %w[B b1]])
    end

    it 'are all the values of a multiple field, and the stored value of an enumeration' do
      many = dcf_list_field(format: 'depending_list', name: 'Wizard many', values: %w[m1 m2 m3], parent: parent, multiple: true)
      dcf_set_dependencies(many, value_dependencies: { 'A' => %w[m1 m2 m3] })
      enum = dcf_enum_field(names: %w[Low High])
      enum_child = dcf_enum_field(format: 'depending_enumeration', names: %w[Minor Blocker], parent: enum)
      high = enum.enumerations.detect { |e| e.name == 'High' }.id.to_s
      blocker = enum_child.enumerations.detect { |e| e.name == 'Blocker' }.id.to_s
      dcf_set_dependencies(enum_child, value_dependencies: { high => [blocker] })
      target = dcf_real_issue(project.reload, parent => 'A', child => 'a1', many => %w[m1 m3],
                                              enum => high, enum_child => blocker)

      expect(selected(panel([target]))).to eq([%w[A], %w[a1], %w[m1 m3]])
      expect(selected(panel([target], enum))).to eq([[high], [blocker]])
    end
  end
end
